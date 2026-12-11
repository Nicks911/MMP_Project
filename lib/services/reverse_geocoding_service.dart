import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/env_config.dart';

/// Resolves GPS coordinates (`latitude`, `longitude`) into a concise,
/// human-readable Indonesian street/landmark address via OpenStreetMap
/// Nominatim (`EnvConfig.nominatimBaseUrl`).
class ReverseGeocodingService {
  ReverseGeocodingService({
    http.Client? client,
    String? baseUrl,
    this.maxCacheEntries = 64,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _baseUrl = (baseUrl ?? EnvConfig.nominatimBaseUrl).trim();

  final http.Client _client;
  final bool _ownsClient;
  final String _baseUrl;
  final int maxCacheEntries;

  /// LRU cache keyed by rounded 4-decimal coordinates (~11 m resolution).
  final LinkedHashMap<String, String> _cache = LinkedHashMap<String, String>();

  /// LRU cache for forward address searches (`query.toLowerCase()`).
  final LinkedHashMap<String, List<GeocodedPlace>> _searchCache =
      LinkedHashMap<String, List<GeocodedPlace>>();

  /// Maximum address length accepted by the report form & Firestore rules.
  static const int maxAddressLength = 300;

  /// Searches OpenStreetMap Nominatim for a street/landmark query and caches
  /// results locally. Returns an empty list on error or offline state.
  Future<List<GeocodedPlace>> searchAddress(
    String query, {
    int limit = 5,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final cleaned = _clean(query);
    if (cleaned == null || cleaned.length < 2) return const [];

    final cacheKey = cleaned.toLowerCase();
    final cached = _searchCache.remove(cacheKey);
    if (cached != null) {
      _searchCache[cacheKey] = cached;
      return cached;
    }

    final normalizedBase = _baseUrl.endsWith('/')
        ? _baseUrl.substring(0, _baseUrl.length - 1)
        : _baseUrl;
    final uri = Uri.parse('$normalizedBase/search').replace(
      queryParameters: <String, String>{
        'format': 'jsonv2',
        'q': cleaned,
        'limit': '$limit',
        'addressdetails': '1',
        'accept-language': 'id',
      },
    );

    final headers = <String, String>{
      'Accept': 'application/json',
      if (!kIsWeb) 'User-Agent': 'KotaKuLapor/1.0 (com.example.mmp_project)',
    };

    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          'ReverseGeocodingService.searchAddress: HTTP ${response.statusCode}',
        );
        return const [];
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List) return const [];

      final results = <GeocodedPlace>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final lat = double.tryParse('${map['lat']}');
        final lon = double.tryParse('${map['lon']}');
        if (lat == null || lon == null) continue;
        final label =
            formatNominatimResponse(map) ??
            _clean(map['display_name']?.toString()) ??
            cleaned;
        results.add(
          GeocodedPlace(
            displayName: label,
            latitude: lat,
            longitude: lon,
          ),
        );
      }

      if (results.isNotEmpty) {
        _putSearchCache(cacheKey, results);
      }
      return results;
    } on TimeoutException {
      debugPrint('ReverseGeocodingService.searchAddress: timeout');
      return const [];
    } catch (error) {
      debugPrint('ReverseGeocodingService.searchAddress error: $error');
      return const [];
    }
  }

  /// Fetches a human-readable address for [latitude], [longitude].
  /// Returns `null` if the network is unavailable, the server rejects the
  /// request, or no address could be derived.
  Future<String?> reverseGeocode(
    double latitude,
    double longitude, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final cacheKey = _cacheKey(latitude, longitude);
    final cached = _cache.remove(cacheKey);
    if (cached != null) {
      _cache[cacheKey] = cached;
      return cached;
    }

    final normalizedBase = _baseUrl.endsWith('/')
        ? _baseUrl.substring(0, _baseUrl.length - 1)
        : _baseUrl;
    final uri = Uri.parse('$normalizedBase/reverse').replace(
      queryParameters: <String, String>{
        'format': 'jsonv2',
        'lat': latitude.toStringAsFixed(6),
        'lon': longitude.toStringAsFixed(6),
        'zoom': '18',
        'addressdetails': '1',
        'accept-language': 'id',
      },
    );

    final headers = <String, String>{
      'Accept': 'application/json',
      // Browsers forbid setting custom `User-Agent` headers in XHR/fetch.
      if (!kIsWeb) 'User-Agent': 'KotaKuLapor/1.0 (com.example.mmp_project)',
    };

    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          'ReverseGeocodingService: HTTP ${response.statusCode} for $cacheKey',
        );
        return null;
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      final formatted = formatNominatimResponse(decoded);
      if (formatted != null && formatted.isNotEmpty) {
        _putCache(cacheKey, formatted);
      }
      return formatted;
    } on TimeoutException {
      debugPrint('ReverseGeocodingService: timeout for $cacheKey');
      return null;
    } catch (error) {
      debugPrint('ReverseGeocodingService error: $error');
      return null;
    }
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  /// Formats a Nominatim `jsonv2` reverse-geocoding response into a clean,
  /// concise Indonesian address suitable for the report address field.
  static String? formatNominatimResponse(Map<String, dynamic> payload) {
    final addressRaw = payload['address'];
    final parts = <String>[];

    void addPart(String? value) {
      final cleaned = _clean(value);
      if (cleaned == null) return;
      final lower = cleaned.toLowerCase();
      final alreadyIncluded = parts.any(
        (existing) => existing.toLowerCase() == lower,
      );
      if (!alreadyIncluded) {
        parts.add(cleaned);
      }
    }

    if (addressRaw is Map) {
      final address = Map<String, dynamic>.from(addressRaw);

      final poi = _firstNonEmpty(address, const [
        'amenity',
        'building',
        'public_building',
        'leisure',
        'tourism',
        'shop',
        'office',
        'healthcare',
      ]) ?? _clean(payload['name']?.toString());

      final road = _firstNonEmpty(address, const [
        'road',
        'pedestrian',
        'footway',
        'residential',
        'path',
        'cycleway',
        'highway',
      ]);
      final houseNumber = _clean(address['house_number']?.toString());

      if (poi != null &&
          (road == null || poi.toLowerCase() != road.toLowerCase())) {
        addPart(poi);
      }

      if (road != null) {
        final roadWithNumber =
            houseNumber != null ? '$road No. $houseNumber' : road;
        addPart(roadWithNumber);
      }

      // Kelurahan / Desa / Lingkungan
      addPart(
        _firstNonEmpty(address, const [
          'village',
          'suburb',
          'neighbourhood',
          'quarter',
          'hamlet',
        ]),
      );

      // Kecamatan
      addPart(
        _firstNonEmpty(address, const [
          'city_district',
          'district',
          'municipality',
          'subdistrict',
        ]),
      );

      // Kota / Kabupaten
      addPart(
        _firstNonEmpty(address, const [
          'city',
          'town',
          'county',
          'regency',
        ]),
      );
    }

    if (parts.isEmpty) {
      final displayName = _clean(payload['display_name']?.toString());
      if (displayName == null) return null;
      return _clamp(displayName);
    }

    return _clamp(parts.join(', '));
  }

  static String _cacheKey(double latitude, double longitude) =>
      '${latitude.toStringAsFixed(4)},${longitude.toStringAsFixed(4)}';

  void _putCache(String key, String value) {
    _cache.remove(key);
    _cache[key] = value;
    while (_cache.length > maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
  }

  void _putSearchCache(String key, List<GeocodedPlace> value) {
    _searchCache.remove(key);
    _searchCache[key] = List.unmodifiable(value);
    while (_searchCache.length > maxCacheEntries) {
      _searchCache.remove(_searchCache.keys.first);
    }
  }

  static String? _firstNonEmpty(
    Map<String, dynamic> map,
    List<String> keys,
  ) {
    for (final key in keys) {
      final cleaned = _clean(map[key]?.toString());
      if (cleaned != null) return cleaned;
    }
    return null;
  }

  static String? _clean(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String _clamp(String value) {
    if (value.length <= maxAddressLength) return value;
    return value.substring(0, maxAddressLength).trimRight();
  }
}

/// Forward-geocoded address candidate returned by [ReverseGeocodingService.searchAddress].
class GeocodedPlace {
  const GeocodedPlace({
    required this.displayName,
    required this.latitude,
    required this.longitude,
  });

  final String displayName;
  final double latitude;
  final double longitude;
}

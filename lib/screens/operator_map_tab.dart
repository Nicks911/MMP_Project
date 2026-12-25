import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../app/design_tokens.dart';
import '../config/env_config.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../services/reverse_geocoding_service.dart';
import '../state/auth_store.dart';
import '../state/citizen_store.dart';
import '../widgets/report_status_style.dart';
import 'report_detail_page.dart';

/// Peta Situasi for Operator (Spec Section 5.4):
/// - OpenStreetMap tiles (zoom 5–19) with official attribution
/// - Status-colored markers with category icons + zoom-aware marker clustering
/// - Status & category filters
/// - Monitoring radius circles (500 m, 1 km, 2 km, 5 km)
/// - Nominatim address search (800 ms debounce + LRU cache + local fallback)
/// - "Cari di area ini" viewport filter when panning/zooming
/// - Marker summary bottom sheet -> [ReportDetailPage] with Operator context
class OperatorMapTab extends StatefulWidget {
  const OperatorMapTab({
    super.key,
    required this.store,
    this.currentUser,
    this.authStore,
    this.geocodingService,
  });

  final CitizenStore store;
  final AppUser? currentUser;
  final AuthStore? authStore;
  final ReverseGeocodingService? geocodingService;

  @override
  State<OperatorMapTab> createState() => _OperatorMapTabState();
}

class _OperatorMapTabState extends State<OperatorMapTab> {
  static const _defaultCenter = LatLng(-6.9147, 107.6098);
  static const _defaultZoom = 13.5;
  static const _distance = Distance();

  static const _categories = <String>[
    'Semua',
    'Jalan',
    'Sampah',
    'Banjir & Drainase',
    'Lampu Jalan',
    'Fasilitas Umum',
    'Pohon Tumbang',
  ];

  static const _radiusOptions = <double?>[
    null,
    500,
    1000,
    2000,
    5000,
  ];

  final _mapController = MapController();
  final _searchController = TextEditingController();
  late final ReverseGeocodingService _geocoding;
  late final bool _ownsGeocoding;

  Timer? _searchDebounce;
  bool _searchingAddress = false;
  List<GeocodedPlace> _searchSuggestions = const [];

  ReportStatus? _statusFilter;
  String _categoryFilter = 'Semua';
  double? _radiusMeters;
  LatLng? _userLocation;
  LatLng _cameraCenter = _defaultCenter;
  double _currentZoom = _defaultZoom;
  LatLngBounds? _latestVisibleBounds;
  LatLngBounds? _areaFilterBounds;
  bool _mapMovedSinceSearch = false;
  bool _locating = false;
  bool _filtersExpanded = false;

  @override
  void initState() {
    super.initState();
    _ownsGeocoding = widget.geocodingService == null;
    _geocoding = widget.geocodingService ?? ReverseGeocodingService();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _mapController.dispose();
    if (_ownsGeocoding) {
      _geocoding.dispose();
    }
    super.dispose();
  }

  LatLng get _radiusCenter => _userLocation ?? _cameraCenter;

  List<CityReport> _visibleReports() {
    final radiusCenter = _radiusCenter;
    final reports = widget.store.reports.where((report) {
      if (report.isDeleted) return false;
      if (_statusFilter != null && report.status != _statusFilter) {
        return false;
      }
      if (_categoryFilter != 'Semua' && report.category != _categoryFilter) {
        return false;
      }
      final point = LatLng(report.latitude, report.longitude);
      if (_radiusMeters != null) {
        final dist = _distance.as(LengthUnit.Meter, radiusCenter, point);
        if (dist > _radiusMeters!) return false;
      }
      if (_areaFilterBounds != null && !_areaFilterBounds!.contains(point)) {
        return false;
      }
      return true;
    }).toList();

    // Pinned reports are drawn last so they stay on top of overlapping markers.
    reports.sort((a, b) => (a.isPinned ? 1 : 0).compareTo(b.isPinned ? 1 : 0));
    return reports;
  }

  /// Zoom-aware spatial marker clustering (no external plugin needed).
  List<_MarkerCluster> _clusterReports(List<CityReport> reports) {
    if (reports.isEmpty) return const [];
    // At zoom >= 16.5 show individual pins; otherwise group nearby markers.
    final clusterRadiusMeters = _currentZoom >= 16.5
        ? 0.0
        : _currentZoom >= 15.0
            ? 140.0
            : _currentZoom >= 13.5
                ? 360.0
                : _currentZoom >= 12.0
                    ? 850.0
                    : 1800.0;

    if (clusterRadiusMeters <= 0) {
      return reports
          .map(
            (r) => _MarkerCluster(
              center: LatLng(r.latitude, r.longitude),
              reports: [r],
            ),
          )
          .toList();
    }

    final clusters = <_MarkerCluster>[];
    final visited = <int>{};

    for (var i = 0; i < reports.length; i++) {
      if (visited.contains(i)) continue;
      visited.add(i);
      final seed = reports[i];
      final seedPoint = LatLng(seed.latitude, seed.longitude);
      final group = <CityReport>[seed];

      for (var j = i + 1; j < reports.length; j++) {
        if (visited.contains(j)) continue;
        final candidate = reports[j];
        final dist = _distance.as(
          LengthUnit.Meter,
          seedPoint,
          LatLng(candidate.latitude, candidate.longitude),
        );
        if (dist <= clusterRadiusMeters) {
          visited.add(j);
          group.add(candidate);
        }
      }

      final avgLat =
          group.fold<double>(0, (sum, r) => sum + r.latitude) / group.length;
      final avgLng =
          group.fold<double>(0, (sum, r) => sum + r.longitude) / group.length;
      clusters.add(
        _MarkerCluster(center: LatLng(avgLat, avgLng), reports: group),
      );
    }

    return clusters;
  }

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    final query = raw.trim();
    if (query.length < 2) {
      setState(() {
        _searchingAddress = false;
        _searchSuggestions = const [];
      });
      return;
    }

    // Immediate local fallback matches against existing report addresses
    final localMatches = _localAddressMatches(query);
    setState(() {
      _searchingAddress = true;
      _searchSuggestions = localMatches;
    });

    // 800 ms Nominatim debounce per spec Section 5.4
    _searchDebounce = Timer(const Duration(milliseconds: 800), () async {
      final remote = await _geocoding.searchAddress(query);
      if (!mounted || _searchController.text.trim() != query) return;
      final combined = <GeocodedPlace>[
        ...remote,
        for (final local in localMatches)
          if (!remote.any(
            (r) =>
                r.displayName.toLowerCase() == local.displayName.toLowerCase(),
          ))
            local,
      ];
      setState(() {
        _searchingAddress = false;
        _searchSuggestions = combined.take(5).toList();
      });
    });
  }

  List<GeocodedPlace> _localAddressMatches(String query) {
    final lower = query.toLowerCase();
    final seen = <String>{};
    final matches = <GeocodedPlace>[];
    for (final report in widget.store.reports) {
      if (report.isDeleted) continue;
      final hay = '${report.address} ${report.title}'.toLowerCase();
      if (!hay.contains(lower)) continue;
      if (seen.add(report.address.toLowerCase())) {
        matches.add(
          GeocodedPlace(
            displayName: report.address,
            latitude: report.latitude,
            longitude: report.longitude,
          ),
        );
      }
    }
    return matches;
  }

  void _selectPlace(GeocodedPlace place) {
    final target = LatLng(place.latitude, place.longitude);
    FocusScope.of(context).unfocus();
    setState(() {
      _searchController.text = place.displayName;
      _searchSuggestions = const [];
      _searchingAddress = false;
      _cameraCenter = target;
      _currentZoom = 16;
      _mapMovedSinceSearch = true;
    });
    _mapController.move(target, 16);
  }

  void _searchInThisArea() {
    if (_latestVisibleBounds == null) {
      _showMessage('Geser atau perbesar peta terlebih dahulu.');
      return;
    }
    setState(() {
      _areaFilterBounds = _latestVisibleBounds;
      _mapMovedSinceSearch = false;
    });
  }

  void _fitToReports(List<CityReport> reports) {
    final points = [
      for (final report in reports) LatLng(report.latitude, report.longitude),
    ];
    if (points.isEmpty) {
      _mapController.move(_defaultCenter, _defaultZoom);
      return;
    }
    if (points.length == 1) {
      _mapController.move(points.first, 16);
      return;
    }
    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding: const EdgeInsets.fromLTRB(48, 150, 48, 140),
        maxZoom: 16,
      ),
    );
  }

  Future<void> _goToMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showMessage('Aktifkan layanan lokasi untuk melihat posisi Anda.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showMessage('Izin lokasi ditolak.');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      final location = LatLng(position.latitude, position.longitude);
      setState(() {
        _userLocation = location;
        _cameraCenter = location;
      });
      _mapController.move(location, 15.5);
    } catch (error) {
      debugPrint('OperatorMapTab._goToMyLocation error: $error');
      _showMessage(
        'Lokasi tidak dapat diambil saat ini. Pastikan GPS aktif dan coba lagi.',
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _openDetail(CityReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportDetailPage(
          store: widget.store,
          reportId: report.id,
          currentUser: widget.currentUser,
          availableOfficers: widget.authStore?.activeOfficers ?? const [],
        ),
      ),
    );
  }

  void _showReportSheet(CityReport report) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (sheetContext) => _ReportSummarySheet(
        report: report,
        onOpenDetail: () {
          Navigator.pop(sheetContext);
          _openDetail(report);
        },
      ),
    );
  }

  void _onClusterTap(_MarkerCluster cluster) {
    if (cluster.reports.length == 1) {
      _showReportSheet(cluster.reports.first);
      return;
    }
    if (_currentZoom < 16.5) {
      final points = cluster.reports
          .map((r) => LatLng(r.latitude, r.longitude))
          .toList();
      _mapController.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.all(72),
          maxZoom: 17.5,
        ),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (sheetContext) => SafeArea(
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          itemCount: cluster.reports.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final report = cluster.reports[index];
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                reportCategoryIcon(report.category),
                color: report.status.color,
              ),
              title: Text(
                report.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text('${report.status.label} · ${report.address}'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(sheetContext);
                _openDetail(report);
              },
            );
          },
        ),
      ),
    );
  }

  String _radiusLabel(double? meters) {
    if (meters == null) return 'Semua radius';
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(0)} km';
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final reports = _visibleReports();
        final clusters = _clusterReports(reports);
        final counts = <ReportStatus, int>{};
        for (final report in widget.store.reports) {
          if (report.isDeleted) continue;
          counts[report.status] = (counts[report.status] ?? 0) + 1;
        }
        final hasExtraFilters =
            _categoryFilter != 'Semua' ||
            _radiusMeters != null ||
            _areaFilterBounds != null;

        return Stack(
          children: [
            RepaintBoundary(
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _defaultCenter,
                  initialZoom: _defaultZoom,
                  minZoom: 5,
                  maxZoom: 19,
                  onPositionChanged: (camera, hasGesture) {
                    _latestVisibleBounds = camera.visibleBounds;
                    final zoomChanged =
                        (camera.zoom - _currentZoom).abs() >= 0.4;
                    if (hasGesture || zoomChanged) {
                      setState(() {
                        _cameraCenter = camera.center;
                        _currentZoom = camera.zoom;
                        if (hasGesture) _mapMovedSinceSearch = true;
                      });
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: EnvConfig.osmTileUrl,
                    userAgentPackageName: 'com.example.mmp_project',
                    maxZoom: 19,
                    maxNativeZoom: 19,
                    panBuffer: 0,
                    keepBuffer: 2,
                  ),
                  if (_radiusMeters != null)
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: _radiusCenter,
                          radius: _radiusMeters!,
                          useRadiusInMeter: true,
                          color: c.primary.withValues(alpha: 0.12),
                          borderColor: c.primary.withValues(alpha: 0.7),
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                  if (_userLocation != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _userLocation!,
                          width: 22,
                          height: 22,
                          child: const _UserLocationDot(),
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      for (final cluster in clusters)
                        if (cluster.reports.length == 1)
                          Marker(
                            key: ValueKey(
                              'operator-map-marker-${cluster.reports.first.id}',
                            ),
                            point: cluster.center,
                            width: 48,
                            height: 52,
                            alignment: Alignment.topCenter,
                            child: _StatusMarker(
                              report: cluster.reports.first,
                              onTap: () =>
                                  _showReportSheet(cluster.reports.first),
                            ),
                          )
                        else
                          Marker(
                            key: ValueKey(
                              'operator-map-cluster-${cluster.reports.first.id}',
                            ),
                            point: cluster.center,
                            width: 48,
                            height: 48,
                            child: _ClusterMarker(
                              count: cluster.reports.length,
                              onTap: () => _onClusterTap(cluster),
                            ),
                          ),
                    ],
                  ),
                  RichAttributionWidget(
                    alignment: AttributionAlignment.bottomLeft,
                    attributions: [
                      TextSourceAttribution(
                        '© OpenStreetMap contributors',
                        onTap: () {},
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              top: 10,
              left: 12,
              right: 12,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                  Row(
                    children: [
                      Expanded(
                        child: Material(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(
                            KotaKuLayout.radiusCard,
                          ),
                          child: TextField(
                            key: const ValueKey('operator-map-address-search'),
                            controller: _searchController,
                            onChanged: _onSearchChanged,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Cari alamat atau nama jalan...',
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 20,
                              ),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              suffixIcon: _searchingAddress
                                  ? const Padding(
                                      padding: EdgeInsets.all(10),
                                      child: SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    )
                                  : _searchController.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Hapus pencarian alamat',
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {
                                          _searchSuggestions = const [];
                                          _searchingAddress = false;
                                        });
                                      },
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: hasExtraFilters || _filtersExpanded
                            ? c.primarySoft
                            : c.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            KotaKuLayout.radiusCard,
                          ),
                          side: BorderSide(
                            color: hasExtraFilters || _filtersExpanded
                                ? c.primary
                                : c.border,
                          ),
                        ),
                        child: IconButton(
                          key: const ValueKey('operator-map-toggle-filters'),
                          tooltip: 'Filter kategori & radius',
                          onPressed: () => setState(
                            () => _filtersExpanded = !_filtersExpanded,
                          ),
                          icon: Icon(
                            Icons.tune_rounded,
                            color: hasExtraFilters || _filtersExpanded
                                ? c.primary
                                : c.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_searchSuggestions.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Material(
                        color: c.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            KotaKuLayout.radiusCard,
                          ),
                          side: BorderSide(color: c.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 190),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: _searchSuggestions.length,
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: c.border),
                            itemBuilder: (context, index) {
                              final place = _searchSuggestions[index];
                              return ListTile(
                                key: ValueKey('map-search-suggestion-$index'),
                                dense: true,
                                leading: Icon(
                                  Icons.place_outlined,
                                  size: 18,
                                  color: c.primary,
                                ),
                                title: Text(
                                  place.displayName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                                onTap: () => _selectPlace(place),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  _StatusFilterBar(
                    selected: _statusFilter,
                    counts: counts,
                    total: widget.store.reports
                        .where((r) => !r.isDeleted)
                        .length,
                    onSelected: (status) =>
                        setState(() => _statusFilter = status),
                  ),
                  if (_filtersExpanded) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(
                          KotaKuLayout.radiusCard,
                        ),
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kategori',
                            style: TextStyle(
                              color: c.textMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _categories.map((cat) {
                                final selected = _categoryFilter == cat;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    key: ValueKey('map-cat-$cat'),
                                    label: Text(cat),
                                    selected: selected,
                                    onSelected: (_) =>
                                        setState(() => _categoryFilter = cat),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Radius Pantauan',
                            style: TextStyle(
                              color: c.textMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _radiusOptions.map((meters) {
                                final selected = _radiusMeters == meters;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    key: ValueKey(
                                      'map-radius-${meters?.round() ?? 'all'}',
                                    ),
                                    label: Text(_radiusLabel(meters)),
                                    selected: selected,
                                    onSelected: (_) =>
                                        setState(() => _radiusMeters = meters),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_mapMovedSinceSearch || _areaFilterBounds != null) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          if (_mapMovedSinceSearch)
                            FilledButton.tonalIcon(
                              key: const ValueKey(
                                'operator-map-search-area-button',
                              ),
                              onPressed: _searchInThisArea,
                              icon: const Icon(Icons.radar_rounded, size: 16),
                              label: const Text('Cari di area ini'),
                            ),
                          if (_areaFilterBounds != null)
                            InputChip(
                              key: const ValueKey('operator-map-clear-area'),
                              label: const Text('Filter area aktif'),
                              onDeleted: () => setState(() {
                                _areaFilterBounds = null;
                                _mapMovedSinceSearch = false;
                              }),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
                ),
              ),
            ),
            Positioned(
              right: 12,
              bottom: 24,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MapActionButton(
                    tooltip: 'Tampilkan semua laporan',
                    icon: Icons.fit_screen_rounded,
                    onPressed: () {
                      setState(() {
                        _areaFilterBounds = null;
                        _mapMovedSinceSearch = false;
                      });
                      _fitToReports(_visibleReports());
                    },
                  ),
                  const SizedBox(height: 10),
                  _MapActionButton(
                    tooltip: 'Lokasi saya',
                    icon: Icons.my_location_rounded,
                    loading: _locating,
                    onPressed: _goToMyLocation,
                  ),
                ],
              ),
            ),
            Positioned(
              left: 12,
              bottom: 40,
              child: _MapCountBadge(
                count: reports.length,
                radiusText: _radiusMeters != null
                    ? _radiusLabel(_radiusMeters)
                    : null,
              ),
            ),
            if (reports.isEmpty)
              const Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Tidak ada laporan pada filter ini.'),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MarkerCluster {
  const _MarkerCluster({required this.center, required this.reports});

  final LatLng center;
  final List<CityReport> reports;
}

class _ClusterMarker extends StatelessWidget {
  const _ClusterMarker({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Semantics(
      button: true,
      label: 'Kelompok $count laporan',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: c.primary,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            '$count',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({
    required this.selected,
    required this.counts,
    required this.total,
    required this.onSelected,
  });

  final ReportStatus? selected;
  final Map<ReportStatus, int> counts;
  final int total;
  final ValueChanged<ReportStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final brightness = Theme.of(context).brightness;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
        border: Border.all(color: c.border, width: 1),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            _FilterChip(
              label: 'Semua ($total)',
              fg: c.primary,
              bg: c.primarySoft,
              icon: Icons.layers_outlined,
              selected: selected == null,
              onTap: () => onSelected(null),
            ),
            for (final status in ReportStatus.values) ...[
              const SizedBox(width: 6),
              _FilterChip(
                label: '${status.label} (${counts[status] ?? 0})',
                fg: status.foregroundColor(brightness),
                bg: status.backgroundColor(brightness),
                icon: status.icon,
                selected: selected == status,
                onTap: () => onSelected(status),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.fg,
    required this.bg,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color fg;
  final Color bg;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? bg : c.surfaceSubtle,
            borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
            border: Border.all(
              color: selected ? fg.withValues(alpha: 0.6) : c.border,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: selected ? fg : c.textMuted),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: selected ? fg : c.textPrimary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusMarker extends StatelessWidget {
  const _StatusMarker({required this.report, required this.onTap});

  final CityReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final color = report.status.color;
    return Semantics(
      button: true,
      label: 'Laporan ${report.title}, status ${report.status.label}',
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Icon(Icons.location_on_rounded, color: color, size: 46),
            Positioned(
              top: 8,
              child: Container(
                width: 20,
                height: 20,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  reportCategoryIcon(report.category),
                  size: 13,
                  color: color,
                ),
              ),
            ),
            if (report.isPinned)
              Positioned(
                top: -2,
                right: 2,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: c.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.push_pin_rounded,
                    size: 10,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _UserLocationDot extends StatelessWidget {
  const _UserLocationDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF075985),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
      ),
    );
  }
}

class _MapActionButton extends StatelessWidget {
  const _MapActionButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.loading = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: c.surface,
        shape: BoxShape.circle,
        border: Border.all(color: c.border, width: 1),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: loading ? null : onPressed,
        icon: loading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: c.primary,
                ),
              )
            : Icon(icon, color: c.textPrimary),
      ),
    );
  }
}

class _MapCountBadge extends StatelessWidget {
  const _MapCountBadge({required this.count, this.radiusText});

  final int count;
  final String? radiusText;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final label = radiusText == null
        ? '$count laporan di peta'
        : '$count laporan · ≤ $radiusText';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        border: Border.all(color: c.border, width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: c.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _ReportSummarySheet extends StatelessWidget {
  const _ReportSummarySheet({required this.report, required this.onOpenDetail});

  final CityReport report;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return SafeArea(
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                StatusBadge(status: report.status),
                CategoryBadge(category: report.category),
                if (report.isPinned) const PinnedBadge(),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              report.title,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.place_outlined, size: 16, color: c.textMuted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    report.address,
                    style: TextStyle(color: c.textSecondary, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              report.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _SheetMeta(
                  icon: Icons.priority_high_rounded,
                  label: 'Keparahan ${report.severity}/5',
                ),
                _SheetMeta(
                  icon: Icons.thumb_up_alt_outlined,
                  label: '${report.votes} dukungan',
                ),
                _SheetMeta(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: '${report.effectiveCommentsCount} komentar',
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('operator-map-open-detail'),
                onPressed: onOpenDetail,
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Lihat Detail'),
              ),
            ),
          ],
        ),
      ),
        ),
      ),
    );
  }
}

class _SheetMeta extends StatelessWidget {
  const _SheetMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: c.textMuted),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: c.textMuted, fontSize: 12)),
      ],
    );
  }
}

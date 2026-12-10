import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:mmp_project/app/design_tokens.dart';
import 'package:mmp_project/screens/create_report_page.dart';
import 'package:mmp_project/services/reverse_geocoding_service.dart';
import 'package:mmp_project/state/citizen_store.dart';

void main() {
  group('ReverseGeocodingService', () {
    test('formats structured Nominatim address concisely in Indonesian', () {
      final formatted = ReverseGeocodingService.formatNominatimResponse({
        'name': 'Alun-Alun Bandung',
        'address': {
          'leisure': 'Alun-Alun Bandung',
          'road': 'Jl. Asia Afrika',
          'house_number': '12',
          'village': 'Balonggede',
          'city_district': 'Regol',
          'city': 'Bandung',
          'state': 'Jawa Barat',
          'country': 'Indonesia',
        },
        'display_name':
            'Alun-Alun Bandung, Jl. Asia Afrika, Balonggede, Regol, Bandung, Jawa Barat, 40251, Indonesia',
      });

      expect(
        formatted,
        'Alun-Alun Bandung, Jl. Asia Afrika No. 12, Balonggede, Regol, Bandung',
      );
    });

    test('deduplicates repeated place names and falls back to display_name', () {
      final deduped = ReverseGeocodingService.formatNominatimResponse({
        'name': 'Jl. Braga',
        'address': {
          'road': 'Jl. Braga',
          'village': 'Braga',
          'city_district': 'Sumur Bandung',
          'city': 'Bandung',
        },
      });
      expect(deduped, 'Jl. Braga, Braga, Sumur Bandung, Bandung');

      final fallback = ReverseGeocodingService.formatNominatimResponse({
        'display_name': 'Kawasan Monas, Jakarta Pusat',
      });
      expect(fallback, 'Kawasan Monas, Jakarta Pusat');
    });

    test('clamps formatted address to 300 characters', () {
      final longDisplay = 'Jl. ${'Panjang ' * 60}';
      final formatted = ReverseGeocodingService.formatNominatimResponse({
        'display_name': longDisplay,
      });
      expect(formatted, isNotNull);
      expect(formatted!.length, lessThanOrEqualTo(300));
    });

    test('calls Nominatim reverse endpoint, parses response, and caches by grid', () async {
      var requestCount = 0;
      Uri? capturedUri;

      final mockClient = MockClient((request) async {
        requestCount++;
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'address': {
              'road': 'Jl. Diponegoro',
              'suburb': 'Citarum',
              'city_district': 'Bandung Wetan',
              'city': 'Bandung',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = ReverseGeocodingService(
        client: mockClient,
        baseUrl: 'https://nominatim.example.test',
      );

      final first = await service.reverseGeocode(-6.90248, 107.61878);
      final second = await service.reverseGeocode(-6.90249, 107.61879);

      expect(first, 'Jl. Diponegoro, Citarum, Bandung Wetan, Bandung');
      expect(second, first);
      expect(requestCount, 1);
      expect(capturedUri?.path, '/reverse');
      expect(capturedUri?.queryParameters['format'], 'jsonv2');
      expect(capturedUri?.queryParameters['accept-language'], 'id');
    });

    test('returns null gracefully on HTTP failure or network exception', () async {
      final failingService = ReverseGeocodingService(
        client: MockClient((_) async => http.Response('rate limited', 429)),
      );
      expect(await failingService.reverseGeocode(-6.9, 107.6), isNull);

      final throwingService = ReverseGeocodingService(
        client: MockClient((_) async => throw Exception('offline')),
      );
      expect(await throwingService.reverseGeocode(-6.9, 107.6), isNull);
    });
  });

  group('CreateReportPage address autofill', () {
    testWidgets('autofills address when tapping Lokasi Saya and allows manual edit + re-autofill', (
      tester,
    ) async {
      final store = CitizenStore();
      addTearDown(store.dispose);

      LatLng? requestedPoint;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildKotaKuTheme(Brightness.light),
          home: CreateReportPage(
            store: store,
            currentLocationOverride: () async =>
                const LatLng(-6.9025, 107.6188),
            reverseGeocodeOverride: (lat, lon) async {
              requestedPoint = LatLng(lat, lon);
              return 'Jl. Diponegoro No. 22, Citarum, Bandung';
            },
          ),
        ),
      );

      final scrollable = find.byType(Scrollable).first;
      final currentLocButton = find.byKey(
        const ValueKey('create-report-current-location-button'),
      );
      await tester.scrollUntilVisible(
        currentLocButton,
        200,
        scrollable: scrollable,
      );
      await tester.tap(currentLocButton);
      await tester.pumpAndSettle();

      expect(requestedPoint, const LatLng(-6.9025, 107.6188));

      final addressFinder = find.byKey(
        const ValueKey('create-report-address-input'),
      );
      await tester.scrollUntilVisible(
        addressFinder,
        200,
        scrollable: scrollable,
      );
      expect(find.text('GPS: -6.90250, 107.61880'), findsOneWidget);

      final addressField = tester.widget<TextFormField>(addressFinder);
      expect(
        addressField.controller!.text,
        'Jl. Diponegoro No. 22, Citarum, Bandung',
      );
      expect(
        find.text('Alamat terisi otomatis dari lokasi (dapat diubah).'),
        findsOneWidget,
      );

      // User can still refine the autofilled address manually
      await tester.enterText(
        addressFinder,
        'Jl. Diponegoro depan Gedung Sate',
      );
      await tester.pump();
      expect(
        addressField.controller!.text,
        'Jl. Diponegoro depan Gedung Sate',
      );

      // Tapping the autofill refresh icon restores the geocoded address
      final autofillBtn = find.byKey(
        const ValueKey('create-report-autofill-address-button'),
      );
      await tester.ensureVisible(autofillBtn);
      await tester.tap(autofillBtn);
      await tester.pumpAndSettle();

      expect(
        addressField.controller!.text,
        'Jl. Diponegoro No. 22, Citarum, Bandung',
      );
    });

    testWidgets('autofills address when tapping a point on the mini map', (
      tester,
    ) async {
      final store = CitizenStore();
      addTearDown(store.dispose);

      var geocodeCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildKotaKuTheme(Brightness.light),
          home: CreateReportPage(
            store: store,
            reverseGeocodeOverride: (lat, lon) async {
              geocodeCalls++;
              return 'Jl. Braga, Sumur Bandung, Bandung';
            },
          ),
        ),
      );

      final scrollable = find.byType(Scrollable).first;
      final miniMap = find.byKey(const ValueKey('create-report-mini-map'));
      await tester.scrollUntilVisible(miniMap, 200, scrollable: scrollable);
      await tester.tap(miniMap);
      // Wait for 250ms map-tap debounce + async lookup
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(geocodeCalls, 1);
      final addressFinder = find.byKey(
        const ValueKey('create-report-address-input'),
      );
      await tester.scrollUntilVisible(
        addressFinder,
        200,
        scrollable: scrollable,
      );
      final addressField = tester.widget<TextFormField>(addressFinder);
      expect(
        addressField.controller!.text,
        'Jl. Braga, Sumur Bandung, Bandung',
      );
    });

    testWidgets('preserves manual address when reverse geocoding is unavailable', (
      tester,
    ) async {
      final store = CitizenStore();
      addTearDown(store.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKotaKuTheme(Brightness.light),
          home: CreateReportPage(
            store: store,
            currentLocationOverride: () async =>
                const LatLng(-6.9147, 107.6098),
            reverseGeocodeOverride: (_, _) async => null,
          ),
        ),
      );

      final scrollable = find.byType(Scrollable).first;
      final addressFinder = find.byKey(
        const ValueKey('create-report-address-input'),
      );
      await tester.scrollUntilVisible(
        addressFinder,
        200,
        scrollable: scrollable,
      );
      await tester.enterText(addressFinder, 'Jl. Merdeka dekat taman');
      await tester.pump();

      final currentLocButton = find.byKey(
        const ValueKey('create-report-current-location-button'),
      );
      await tester.scrollUntilVisible(
        currentLocButton,
        -200,
        scrollable: scrollable,
      );
      await tester.tap(currentLocButton);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        addressFinder,
        200,
        scrollable: scrollable,
      );
      final addressField = tester.widget<TextFormField>(addressFinder);
      expect(addressField.controller!.text, 'Jl. Merdeka dekat taman');
      expect(
        find.text(
          'Alamat otomatis tidak tersedia. Silakan ketik alamat secara manual.',
        ),
        findsOneWidget,
      );
    });
  });
}

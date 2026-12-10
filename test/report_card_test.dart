import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/app/design_tokens.dart';
import 'package:mmp_project/models/city_report.dart';
import 'package:mmp_project/widgets/report_card.dart';

void main() {
  group('ReportCard forum details', () {
    testWidgets(
      'displays uploader name, username handle, initials avatar, exact date/time, severity, officer progress, distance, and reference code',
      (tester) async {
        final createdAt = DateTime(2026, 12, 10, 10, 53);
        final report = CityReport(
          id: 'report-1',
          authorId: 'user-warga-1',
          authorName: 'Rina Pratama',
          title: 'Jalan berlubang di dekat taman',
          description: 'Lubang cukup dalam di sisi jalan utama.',
          category: 'Jalan',
          address: 'Jl. Merdeka, Bandung',
          latitude: -6.9148,
          longitude: 107.6098,
          createdAt: createdAt,
          votes: 24,
          comments: const [],
          commentsCount: 3,
          status: ReportStatus.inProgress,
          isMine: true,
          isPinned: true,
          severity: 4,
          photoPath: '/mock/report.jpg',
          assignment: OfficerAssignment(
            officerId: 'user-petugas-1',
            officerName: 'Dimas Wijaya',
            assignedByName: 'Budi Santoso',
            assignedAt: createdAt,
            priority: AssignmentPriority.high,
            status: AssignmentStatus.inProgress,
            evidencePhotoPaths: const ['/mock/ev1.jpg', '/mock/ev2.jpg'],
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: buildKotaKuTheme(Brightness.light),
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ReportCard(
                    report: report,
                    distanceMeters: 420,
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Rina Pratama'), findsOneWidget);
        expect(find.text('@rina.pratama'), findsOneWidget);
        expect(find.text('RP'), findsOneWidget);
        expect(find.text('Anda'), findsOneWidget);
        expect(find.textContaining('10 Des 2026, 10:53'), findsOneWidget);
        expect(find.text('Tinggi 4/5'), findsOneWidget);
        expect(find.text('Disematkan'), findsOneWidget);
        expect(find.text('Jl. Merdeka, Bandung · 420 m'), findsOneWidget);
        expect(
          find.text('Petugas: Dimas Wijaya · Dalam Pengerjaan · 2 bukti'),
          findsOneWidget,
        );
        expect(find.text('#LPR-001'), findsOneWidget);
        expect(find.text('24'), findsOneWidget);
        // Comment count (3) and photo count badge (1 main + 2 evidence = 3).
        expect(find.text('3'), findsNWidgets(2));
      },
    );

    testWidgets(
      'masks uploader identity and shows incognito avatar for anonymous reports',
      (tester) async {
        final report = CityReport(
          id: 'report-5',
          authorId: 'user-warga-6',
          authorName: 'Nama Rahasia',
          isAnonymous: true,
          isMine: true,
          title: 'Trotoar rusak dan sulit dilewati',
          description: 'Permukaan trotoar terangkat di beberapa bagian.',
          category: 'Fasilitas Umum',
          address: 'Jl. Asia Afrika, Bandung',
          latitude: -6.9215,
          longitude: 107.6071,
          createdAt: DateTime(2026, 12, 9, 8, 5),
          votes: 9,
          comments: const [],
          status: ReportStatus.reported,
          severity: 5,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: buildKotaKuTheme(Brightness.dark),
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ReportCard(
                    report: report,
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Warga Anonim'), findsOneWidget);
        expect(find.text('@anonim'), findsOneWidget);
        expect(find.text('Nama Rahasia'), findsNothing);
        expect(find.text('Anda'), findsNothing);
        expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
        expect(find.text('Darurat 5/5'), findsOneWidget);
        expect(find.textContaining('09 Des 2026, 08:05'), findsOneWidget);
        expect(find.text('#LPR-005'), findsOneWidget);
      },
    );

    testWidgets(
      'renders without overflow on 320dp screen at 2.0x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final report = CityReport(
          id: 'report-99',
          authorName: 'Hendra Kusuma Wijaya Santoso',
          title: 'Genangan air tinggi menutup seluruh ruas jalan utama',
          description:
              'Air menggenang sangat dalam setelah hujan deras sore tadi.',
          category: 'Banjir & Drainase',
          address: 'Jl. Anggrek Raya No. 123, Kecamatan Bandung Wetan',
          latitude: -6.9181,
          longitude: 107.6068,
          createdAt: DateTime(2026, 12, 10, 11, 30),
          votes: 128,
          comments: const [],
          commentsCount: 42,
          status: ReportStatus.cannotResolve,
          isPinned: true,
          isMine: true,
          severity: 5,
          assignment: OfficerAssignment(
            officerId: 'user-petugas-1',
            officerName: 'Dimas Wijaya',
            assignedByName: 'Budi Santoso',
            assignedAt: DateTime(2026, 12, 10, 11, 45),
            priority: AssignmentPriority.high,
            status: AssignmentStatus.awaitingVerification,
            evidencePhotoPaths: const ['/mock/a.jpg'],
          ),
        );

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 720),
              textScaler: TextScaler.linear(2.0),
            ),
            child: MaterialApp(
              theme: buildKotaKuTheme(Brightness.light),
              home: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ReportCard(
                      report: report,
                      distanceMeters: 1450,
                      onTap: () {},
                      onVote: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}

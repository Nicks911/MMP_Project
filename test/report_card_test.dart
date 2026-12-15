import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/app/design_tokens.dart';
import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/models/city_report.dart';
import 'package:mmp_project/screens/citizen_shell.dart';
import 'package:mmp_project/screens/create_report_page.dart';
import 'package:mmp_project/state/citizen_store.dart';
import 'package:mmp_project/widgets/report_card.dart';
import 'package:mmp_project/widgets/report_card_skeleton.dart';

void main() {
  group('ReportCard forum layout', () {
    testWidgets(
      'displays pinned ribbon, author header, top-right status, media frame, severity, officer progress, inline top comment, and pill footer',
      (tester) async {
        final createdAt = DateTime.now().subtract(const Duration(hours: 2));
        var shared = false;
        var voted = false;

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
          comments: [
            ReportComment(
              author: 'Dewi Lestari',
              message: 'Saya juga melihat ini tadi pagi.',
              createdAt: createdAt.add(const Duration(minutes: 20)),
            ),
            ReportComment(
              author: 'Rizky Ramadhan',
              message: 'Sudah diteruskan ke tim penambalan jalan.',
              createdAt: createdAt.add(const Duration(minutes: 40)),
            ),
          ],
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
                    onVote: () => voted = true,
                    onShare: () => shared = true,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text('Disematkan oleh Admin'), findsOneWidget);
        expect(find.text('#LPR-001'), findsOneWidget);
        expect(find.text('Rina Pratama'), findsOneWidget);
        expect(find.text('RP'), findsOneWidget);
        expect(find.text('Anda'), findsOneWidget);
        expect(find.text('Diproses'), findsOneWidget);
        expect(find.text('Tinggi 4/5'), findsOneWidget);
        expect(find.text('Jl. Merdeka, Bandung · 420 m'), findsOneWidget);
        expect(
          find.text('Petugas: Dimas Wijaya · Dalam Pengerjaan · 2 bukti'),
          findsOneWidget,
        );
        expect(find.text('3 foto'), findsOneWidget);
        expect(find.byType(AspectRatio), findsOneWidget);
        // Inline latest comment preview + extra count badge
        expect(find.text('+1'), findsOneWidget);
        expect(
          find.textContaining('Sudah diteruskan ke tim penambalan jalan.'),
          findsOneWidget,
        );
        // Tactile pill actions
        expect(find.text('Dukung · 24'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);

        await tester.ensureVisible(find.text('Dukung · 24'));
        await tester.tap(find.text('Dukung · 24'));
        await tester.pumpAndSettle();
        expect(voted, isTrue);

        await tester.ensureVisible(find.byTooltip('Bagikan laporan'));
        await tester.tap(find.byTooltip('Bagikan laporan'));
        await tester.pump();
        expect(shared, isTrue);
      },
    );

    testWidgets(
      'omits media placeholder on text-only posts and masks anonymous authors',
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
        expect(find.text('Nama Rahasia'), findsNothing);
        expect(find.text('Anda'), findsNothing);
        expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
        expect(find.text('Darurat 5/5'), findsOneWidget);
        // Text-only post must not render a 16:9 media frame
        expect(find.byType(AspectRatio), findsNothing);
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
          comments: [
            ReportComment(
              author: 'Budi Santoso',
              message: 'Tim drainase sedang meluncur ke lokasi sekarang.',
              createdAt: DateTime(2026, 12, 10, 11, 40),
            ),
          ],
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
                      onShare: () {},
                    ),
                    const ReportCardSkeleton(showMedia: true),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Warga forum feed interactions', () {
    testWidgets(
      'supports quick composer, inline sort tabs, and status filter bottom sheet',
      (tester) async {
        final store = CitizenStore();
        addTearDown(store.dispose);

        const user = AppUser(
          id: 'user-warga-1',
          name: 'Rina Pratama',
          email: 'warga@kotaku.id',
          role: UserRole.warga,
          points: 120,
          badgesCount: 2,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: buildKotaKuTheme(Brightness.light),
            home: CitizenShell(
              store: store,
              user: user,
              onLogout: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Branded forum header, quick composer, and inline sort tabs exist
        expect(find.text('KotaKu Lapor'), findsOneWidget);
        expect(find.textContaining('Forum Warga'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('forum-quick-composer')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('forum-sort-terbaru')), findsOneWidget);
        expect(find.byKey(const ValueKey('forum-sort-populer')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('forum-sort-terdekat')),
          findsOneWidget,
        );

        // Switch sort to Populer
        await tester.tap(find.byKey(const ValueKey('forum-sort-populer')));
        await tester.pumpAndSettle();

        // Open status filter bottom sheet and filter by Selesai
        await tester.tap(
          find.byKey(const ValueKey('forum-status-filter-button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Filter Status Laporan'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('status-sheet-option-Selesai')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Status: Selesai'), findsOneWidget);

        // Tap quick composer to open CreateReportPage
        await tester.tap(find.byKey(const ValueKey('forum-quick-composer')));
        await tester.pumpAndSettle();
        expect(find.byType(CreateReportPage), findsOneWidget);
      },
    );
  });
}

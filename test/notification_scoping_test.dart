import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/models/city_report.dart';
import 'package:mmp_project/screens/notification_page.dart';
import 'package:mmp_project/screens/officer_task_detail_page.dart';
import 'package:mmp_project/screens/operator_moderation_page.dart';
import 'package:mmp_project/screens/report_detail_page.dart';
import 'package:mmp_project/services/firestore_repository.dart';
import 'package:mmp_project/state/citizen_store.dart';

class _StubFirestoreRepository implements FirestoreRepository {
  final StreamController<List<CityReport>> _reportsController =
      StreamController<List<CityReport>>.broadcast();
  int _nextId = 1;

  @override
  String newReportId() => 'live-report-${_nextId++}';

  @override
  Future<String> createReport(CityReport report) async => report.id;

  @override
  Stream<List<CityReport>> watchReports({String? currentUserId}) =>
      _reportsController.stream;

  @override
  Future<Set<String>> fetchUpvotedReportIds({
    required List<String> reportIds,
    required String userId,
  }) async =>
      const {};

  @override
  Future<({int reports, int users})> seedDemoDataToFirestore({
    required List<AppUser> users,
    required List<CityReport> reports,
    String? currentUserId,
    bool isAdmin = false,
  }) async =>
      (users: 0, reports: 0);

  Future<void> dispose() => _reportsController.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _warga1 = AppUser(
  id: 'user-warga-1',
  name: 'Rina Pratama',
  email: 'warga@kotaku.id',
  role: UserRole.warga,
);

const _warga7 = AppUser(
  id: 'user-warga-7',
  name: 'Bambang Hermawan',
  email: 'bambang@kotaku.id',
  role: UserRole.warga,
);

const _newWarga = AppUser(
  id: 'uid-google-new',
  name: 'Pengguna Baru',
  email: 'baru@kotaku.id',
  role: UserRole.warga,
);

const _operator1 = AppUser(
  id: 'user-operator-1',
  name: 'Budi Santoso',
  email: 'operator@kotaku.id',
  role: UserRole.operator,
);

const _petugas1 = AppUser(
  id: 'user-petugas-1',
  name: 'Dimas Wijaya',
  email: 'petugas@kotaku.id',
  role: UserRole.petugas,
);

const _petugas2 = AppUser(
  id: 'user-petugas-2',
  name: 'Fajar Nugroho',
  email: 'petugas2@kotaku.id',
  role: UserRole.petugas,
);

const _petugas3 = AppUser(
  id: 'user-petugas-3',
  name: 'Sari Wulandari',
  email: 'petugas3@kotaku.id',
  role: UserRole.petugas,
);

const _admin1 = AppUser(
  id: 'user-admin-1',
  name: 'Andi Kusuma',
  email: 'admin@kotaku.id',
  role: UserRole.admin,
);

const _admin2 = AppUser(
  id: 'user-admin-2',
  name: 'Tri Handoko',
  email: 'admin2@kotaku.id',
  role: UserRole.admin,
);

void main() {
  group('Per-user notification scoping', () {
    test('Warga users only receive notifications for their own reports and activity', () async {
      final store = CitizenStore();
      addTearDown(store.dispose);

      expect(
        store.notificationsForRole(UserRole.warga, userId: _warga1.id).length,
        2,
      );
      expect(
        store.unreadNotificationCountForRole(UserRole.warga, userId: _warga1.id),
        2,
      );
      expect(
        store.notificationsForRole(UserRole.warga, userId: _warga7.id),
        isEmpty,
      );
      expect(
        store.notificationsForRole(UserRole.warga, userId: _newWarga.id),
        isEmpty,
      );

      final beforeOpUnread = store.unreadNotificationCountForRole(
        UserRole.operator,
        userId: _operator1.id,
      );

      // Brand-new Warga submits a report -> notifies only that author & Operators.
      store.syncSession(
        userId: _newWarga.id,
        userName: _newWarga.name,
        firebaseSession: false,
      );
      final submitResult = await store.submitReportAsync(
        title: 'Lampu taman padam total',
        description: 'Area bermain gelap sejak kemarin malam.',
        category: 'Lampu Jalan',
        address: 'Jl. Riau, Bandung',
        latitude: -6.91,
        longitude: 107.61,
        photoPath: '',
        isAnonymous: false,
        severity: 3,
      );
      expect(submitResult.success, isTrue);

      final newWargaNotifs = store.notificationsForRole(
        UserRole.warga,
        userId: _newWarga.id,
      );
      expect(newWargaNotifs.length, 1);
      expect(newWargaNotifs.first.title, 'Laporan Terkirim');
      expect(
        store.notificationsForRole(UserRole.warga, userId: _warga7.id),
        isEmpty,
      );
      expect(
        store.unreadNotificationCountForRole(
          UserRole.operator,
          userId: _operator1.id,
        ),
        beforeOpUnread + 1,
      );

      // Self-comment on report-1 does NOT notify the author (_warga1).
      final warga1BeforeComment = store
          .notificationsForRole(UserRole.warga, userId: _warga1.id)
          .length;
      store.syncSession(
        userId: _warga1.id,
        userName: _warga1.name,
        firebaseSession: false,
      );
      store.addComment('report-1', 'Masih berlubang pagi ini.');
      expect(
        store.notificationsForRole(UserRole.warga, userId: _warga1.id).length,
        warga1BeforeComment,
      );

      // Comment by another Warga notifies _warga1 (author of report-1) only.
      store.syncSession(
        userId: _warga7.id,
        userName: _warga7.name,
        firebaseSession: false,
      );
      store.addComment('report-1', 'Hati-hati kalau lewat sini malam.');
      final warga1Notifs = store.notificationsForRole(
        UserRole.warga,
        userId: _warga1.id,
      );
      expect(warga1Notifs.length, warga1BeforeComment + 1);
      expect(warga1Notifs.first.title, 'Komentar Baru');
      expect(
        store.notificationsForRole(UserRole.warga, userId: _newWarga.id).length,
        1,
      );
    });

    test('Petugas users only receive assignments, revisions, and verifications for themselves', () {
      final store = CitizenStore();
      addTearDown(store.dispose);

      final ptg1Initial = store
          .notificationsForRole(UserRole.petugas, userId: _petugas1.id)
          .length;
      final ptg2Initial = store
          .notificationsForRole(UserRole.petugas, userId: _petugas2.id)
          .length;
      final ptg3Initial = store
          .notificationsForRole(UserRole.petugas, userId: _petugas3.id)
          .length;

      expect(ptg1Initial, 2);
      expect(ptg2Initial, 1);
      expect(ptg3Initial, 1);

      // Assign report-2 (authored by user-warga-3) to petugas-3.
      expect(
        store.assignReportToOfficer(
          reportId: 'report-2',
          operatorUser: _operator1,
          officer: _petugas3,
          priority: AssignmentPriority.high,
          instruction: 'Bersihkan sampah taman sore ini.',
        ),
        isTrue,
      );

      expect(
        store.notificationsForRole(UserRole.petugas, userId: _petugas3.id).length,
        ptg3Initial + 1,
      );
      expect(
        store.notificationsForRole(UserRole.petugas, userId: _petugas1.id).length,
        ptg1Initial,
      );
      expect(
        store.notificationsForRole(UserRole.petugas, userId: _petugas2.id).length,
        ptg2Initial,
      );
      // Uninvolved citizens do NOT receive officer dispatch notifications.
      expect(
        store.notificationsForRole(UserRole.warga, userId: _warga7.id),
        isEmpty,
      );
      // Author of report-2 (user-warga-3) DOES receive status progress notice.
      expect(
        store
            .notificationsForRole(UserRole.warga, userId: 'user-warga-3')
            .any((n) => n.reportId == 'report-2' && n.title == 'Laporan Sedang Diproses'),
        isTrue,
      );

      // Revision requested on report-7 (petugas-1) only notifies petugas-1.
      expect(
        store.requestAssignmentRevision(
          reportId: 'report-7',
          operatorUser: _operator1,
          revisionNote: 'Mohon tambah foto jarak dekat.',
        ),
        isTrue,
      );
      expect(
        store.notificationsForRole(UserRole.petugas, userId: _petugas1.id).length,
        ptg1Initial + 1,
      );
      expect(
        store.notificationsForRole(UserRole.petugas, userId: _petugas2.id).length,
        ptg2Initial,
      );

      // Verifying report-9 (petugas-2, author user-warga-3) notifies petugas-2, author, and Admin.
      final adminBefore = store
          .notificationsForRole(UserRole.admin, userId: _admin1.id)
          .length;
      expect(
        store.verifyAssignment(
          reportId: 'report-9',
          operatorUser: _operator1,
          finalStatus: ReportStatus.done,
        ),
        isTrue,
      );
      expect(
        store.notificationsForRole(UserRole.petugas, userId: _petugas2.id).length,
        ptg2Initial + 1,
      );
      expect(
        store.notificationsForRole(UserRole.admin, userId: _admin1.id).length,
        adminBefore + 1,
      );
      expect(
        store
            .notificationsForRole(UserRole.warga, userId: 'user-warga-3')
            .any((n) => n.reportId == 'report-9' && n.title == 'Laporan Selesai'),
        isTrue,
      );
    });

    test('Flagging notifies Operator only; escalation, soft-delete, and pin notify the right roles & users', () {
      final store = CitizenStore();
      addTearDown(store.dispose);

      final adminBefore = store.unreadNotificationCountForRole(
        UserRole.admin,
        userId: _admin1.id,
      );
      final opBefore = store.unreadNotificationCountForRole(
        UserRole.operator,
        userId: _operator1.id,
      );

      final flag = store.flagReport(
        reportId: 'report-11',
        reason: 'Hoaks',
        reporterId: _warga7.id,
        reporterName: _warga7.name,
      );
      expect(flag, isNotNull);
      expect(
        store.unreadNotificationCountForRole(
          UserRole.operator,
          userId: _operator1.id,
        ),
        opBefore + 1,
      );
      expect(
        store.unreadNotificationCountForRole(
          UserRole.admin,
          userId: _admin1.id,
        ),
        adminBefore,
      );

      expect(
        store.escalateFlagToAdmin(
          flagId: flag!.id,
          operatorUser: _operator1,
          classification: FlagClassification.hoax,
          operatorNote: 'Perlu evaluasi Admin.',
        ),
        isTrue,
      );
      expect(
        store.unreadNotificationCountForRole(
          UserRole.admin,
          userId: _admin1.id,
        ),
        adminBefore + 1,
      );

      // Soft-deleting report-11 (author user-warga-5) notifies both Operator and author.
      expect(
        store.softDeleteFlaggedReportByAdmin(
          flagId: flag.id,
          adminUser: _admin1,
        ),
        isTrue,
      );
      expect(
        store
            .notificationsForRole(UserRole.warga, userId: 'user-warga-5')
            .any(
              (n) =>
                  n.reportId == 'report-11' &&
                  n.title == 'Laporan Dihapus oleh Admin',
            ),
        isTrue,
      );

      // Pinning report-1 notifies its author (user-warga-1).
      expect(
        store.toggleReportPinByAdmin(
          reportId: 'report-1',
          adminUser: _admin1,
        ),
        isTrue,
      );
      expect(
        store
            .notificationsForRole(UserRole.warga, userId: _warga1.id)
            .any(
              (n) =>
                  n.reportId == 'report-1' &&
                  n.title == 'Laporan Anda Disematkan',
            ),
        isTrue,
      );
    });

    test('Read state is isolated per user even on shared role-broadcast notifications', () {
      final store = CitizenStore();
      addTearDown(store.dispose);

      expect(
        store.unreadNotificationCountForRole(UserRole.admin, userId: _admin1.id),
        1,
      );
      expect(
        store.unreadNotificationCountForRole(UserRole.admin, userId: _admin2.id),
        1,
      );

      store.markAllNotificationsAsRead(role: UserRole.admin, userId: _admin1.id);

      expect(
        store.unreadNotificationCountForRole(UserRole.admin, userId: _admin1.id),
        0,
      );
      expect(
        store.unreadNotificationCountForRole(UserRole.admin, userId: _admin2.id),
        1,
      );
      expect(
        store.unreadNotificationCountForRole(
          UserRole.operator,
          userId: _operator1.id,
        ),
        3,
      );
    });

    test('Live Firebase session starts without demo-seeded notifications', () async {
      final repo = _StubFirestoreRepository();
      final store = CitizenStore(useFirebase: true, repository: repo);
      addTearDown(() async {
        store.dispose();
        await repo.dispose();
      });

      expect(
        store.notificationsForRole(UserRole.warga, userId: _warga1.id),
        isEmpty,
      );
      expect(store.reports, isEmpty);

      store.syncSession(
        userId: 'firebase-uid-1',
        userName: 'Pengguna Live',
        firebaseSession: true,
      );

      expect(
        store.notificationsForRole(UserRole.warga, userId: 'firebase-uid-1'),
        isEmpty,
      );
      expect(
        store.notificationsForRole(UserRole.admin, userId: _admin1.id),
        isEmpty,
      );

      await store.submitReportAsync(
        title: 'Lampu jalur sepeda mati',
        description: 'Gelap sepanjang 100 meter.',
        category: 'Lampu Jalan',
        address: 'Jl. Dago',
        latitude: -6.9,
        longitude: 107.61,
        photoPath: '',
        isAnonymous: false,
        severity: 3,
      );

      expect(
        store
            .notificationsForRole(UserRole.warga, userId: 'firebase-uid-1')
            .length,
        1,
      );
      expect(
        store
            .notificationsForRole(UserRole.operator, userId: _operator1.id)
            .length,
        1,
      );
    });
  });

  group('NotificationPage role-aware navigation', () {
    testWidgets('Petugas tapping task notification opens OfficerTaskDetailPage', (
      tester,
    ) async {
      final store = CitizenStore();
      addTearDown(store.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationPage(store: store, currentUser: _petugas1),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Penugasan Baru dari Operator'));
      await tester.pumpAndSettle();

      expect(find.byType(OfficerTaskDetailPage), findsOneWidget);
    });

    testWidgets('Admin tapping moderation notification opens OperatorModerationPage', (
      tester,
    ) async {
      final store = CitizenStore();
      addTearDown(store.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: NotificationPage(store: store, currentUser: _admin1),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Eskalasi Moderasi dari Operator'));
      await tester.pumpAndSettle();

      expect(find.byType(OperatorModerationPage), findsOneWidget);
    });

    testWidgets('Missing or deleted report shows graceful SnackBar for Warga', (
      tester,
    ) async {
      final store = CitizenStore();
      addTearDown(store.dispose);

      store.syncSession(
        userId: 'user-warga-4',
        userName: 'Hendra Kusuma',
        firebaseSession: false,
      );
      expect(
        store.softDeleteFlaggedReportByAdmin(
          flagId: 'flag-3',
          adminUser: _admin1,
        ),
        isTrue,
      );

      const authorUser = AppUser(
        id: 'user-warga-4',
        name: 'Hendra Kusuma',
        email: 'hendra@kotaku.id',
        role: UserRole.warga,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: NotificationPage(store: store, currentUser: authorUser),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Laporan Dihapus oleh Admin'));
      await tester.pumpAndSettle();

      expect(find.byType(ReportDetailPage), findsNothing);
      expect(find.text('Laporan sudah tidak tersedia.'), findsOneWidget);
    });
  });
}

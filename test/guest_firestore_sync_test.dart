import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/app/design_tokens.dart';
import 'package:mmp_project/app/kotaku_app.dart';
import 'package:mmp_project/data/demo_reports.dart';
import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/models/city_report.dart';
import 'package:mmp_project/screens/citizen_shell.dart';
import 'package:mmp_project/screens/login_page.dart';
import 'package:mmp_project/screens/report_detail_page.dart';
import 'package:mmp_project/services/firestore_repository.dart';
import 'package:mmp_project/state/auth_store.dart';
import 'package:mmp_project/state/citizen_store.dart';
import 'package:mmp_project/widgets/report_card.dart';
import 'package:mmp_project/widgets/report_card_skeleton.dart';

class _FakeFirebaseUser implements User {
  _FakeFirebaseUser({
    required this.uid,
    this.email,
    this.displayName,
  });

  @override
  final String uid;
  @override
  final String? email;
  @override
  final String? displayName;
  @override
  String? get photoURL => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirebaseAuth implements FirebaseAuth {
  _FakeFirebaseAuth();

  User? fakeCurrentUser;
  final Map<String, _FakeFirebaseUser> usersByEmail = {};

  @override
  User? get currentUser => fakeCurrentUser;

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final user = usersByEmail[email] ??
        _FakeFirebaseUser(uid: 'uid-$email', email: email, displayName: 'Warga');
    fakeCurrentUser = user;
    return _FakeUserCredential(user);
  }

  @override
  Future<void> signOut() async {
    fakeCurrentUser = null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUserCredential implements UserCredential {
  _FakeUserCredential(this.user);

  @override
  final User user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SpyFirestoreRepository implements FirestoreRepository {
  final StreamController<List<CityReport>> reportsController =
      StreamController<List<CityReport>>.broadcast();
  final Map<String, StreamController<List<ReportComment>>> commentControllers =
      {};
  final Map<String, AppUser> usersById = {};
  final List<String?> watchReportsUserIds = [];
  final List<String?> fetchReportsUserIds = [];
  int fetchUpvotedCalls = 0;
  int seedDemoDataCalls = 0;
  int writeAttempts = 0;
  List<CityReport> nextFetchReportsResult = const [];
  Object? nextFetchReportsError;
  Set<String> upvotedIdsForAuth = const {};
  List<ReportComment> nextFetchCommentsResult = const [];

  StreamController<List<ReportComment>> controllerForComments(String reportId) =>
      commentControllers.putIfAbsent(
        reportId,
        () => StreamController<List<ReportComment>>.broadcast(),
      );

  @override
  Future<AppUser?> fetchUserProfile(String uid) async => usersById[uid];

  @override
  Stream<List<CityReport>> watchReports({String? currentUserId}) {
    watchReportsUserIds.add(currentUserId);
    return reportsController.stream;
  }

  @override
  Future<List<CityReport>> fetchReports({String? currentUserId}) async {
    fetchReportsUserIds.add(currentUserId);
    if (nextFetchReportsError != null) {
      throw nextFetchReportsError!;
    }
    return nextFetchReportsResult;
  }

  @override
  Future<Set<String>> fetchUpvotedReportIds({
    required List<String> reportIds,
    required String userId,
  }) async {
    fetchUpvotedCalls++;
    return upvotedIdsForAuth;
  }

  @override
  Future<({int reports, int users})> seedDemoDataToFirestore({
    required List<AppUser> users,
    required List<CityReport> reports,
    String? currentUserId,
    bool isAdmin = false,
  }) async {
    seedDemoDataCalls++;
    return (users: 0, reports: 0);
  }

  @override
  Stream<List<ReportComment>> watchComments(String reportId) =>
      controllerForComments(reportId).stream;

  @override
  Future<List<ReportComment>> fetchComments(String reportId) async =>
      nextFetchCommentsResult;

  @override
  String newReportId() => 'live-new-report';

  @override
  String newFlagId() => 'live-new-flag';

  @override
  Future<String> createReport(CityReport report) async {
    writeAttempts++;
    return report.id;
  }

  @override
  Future<void> toggleUpvote({
    required String reportId,
    required String userId,
    required bool currentlyUpvoted,
  }) async {
    writeAttempts++;
  }

  @override
  Future<void> addComment({
    required String reportId,
    required String authorId,
    required String authorName,
    required String message,
  }) async {
    writeAttempts++;
  }

  @override
  Future<void> deleteReport(String reportId) async {
    writeAttempts++;
  }

  @override
  Future<String> createFlag(ContentFlag flag) async {
    writeAttempts++;
    return flag.id;
  }

  Future<void> dispose() async {
    await reportsController.close();
    for (final c in commentControllers.values) {
      await c.close();
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CityReport _makeLiveReport({
  required String id,
  String authorId = 'uid-author-1',
  String title = 'Drainase Jalan Asia Afrika',
  bool isMine = false,
  bool isUpvoted = false,
  bool isDeleted = false,
  int votes = 7,
  int commentsCount = 1,
}) {
  return CityReport(
    id: id,
    authorId: authorId,
    authorName: 'Warga Live',
    title: title,
    description: 'Laporan nyata dari Cloud Firestore untuk pengujian.',
    category: 'Banjir & Drainase',
    address: 'Jl. Asia Afrika No. 10, Bandung',
    latitude: -6.9211,
    longitude: 107.6075,
    createdAt: DateTime(2026, 12, 20, 9, 0),
    votes: votes,
    comments: const [],
    commentsCount: commentsCount,
    status: ReportStatus.reported,
    isMine: isMine,
    isUpvoted: isUpvoted,
    isDeleted: isDeleted,
  );
}

Widget _wrapApp(Widget child) {
  return MaterialApp(
    theme: buildKotaKuTheme(Brightness.light),
    home: child,
  );
}

void main() {
  group('Guest Cloud Firestore sync', () {
    test('Guest with useFirebase: true starts empty without demoReports, streams live reports & comments, and never checks upvotes', () async {
      final repo = _SpyFirestoreRepository();
      final store = CitizenStore(useFirebase: true, repository: repo);
      addTearDown(() async {
        store.dispose();
        await repo.dispose();
      });

      // Before syncSession: zero demo leakage, loading true.
      expect(store.reports, isEmpty);
      expect(store.notifications, isEmpty);
      expect(store.flags, isEmpty);
      expect(store.assignmentLogs, isEmpty);
      expect(store.isLoadingReports, isTrue);
      expect(store.isWatchingLiveReports, isFalse);
      expect(store.reportsSyncError, isNull);

      // First syncSession as Guest triggers live public watchReports(currentUserId: '').
      store.syncSession(
        userId: '',
        userName: AppUser.guest.name,
        firebaseSession: false,
        isGuest: true,
      );

      expect(store.isGuest, isTrue);
      expect(store.isFirebaseSession, isFalse);
      expect(store.isWatchingLiveReports, isTrue);
      expect(store.isLoadingReports, isTrue);
      expect(repo.watchReportsUserIds, ['']);
      expect(repo.seedDemoDataCalls, 0);

      // Emit live reports including a deleted item and forged isMine/isUpvoted flags.
      repo.reportsController.add([
        _makeLiveReport(
          id: 'fs-live-1',
          title: 'Lampu Jalan Dago Padam',
          isMine: true,
          isUpvoted: true,
        ),
        _makeLiveReport(
          id: 'fs-deleted-1',
          title: 'Laporan Terhapus',
          isDeleted: true,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(store.isLoadingReports, isFalse);
      expect(store.reportsSyncError, isNull);
      expect(store.reports, hasLength(1));
      final live = store.reports.single;
      expect(live.id, 'fs-live-1');
      expect(live.title, 'Lampu Jalan Dago Padam');
      expect(live.isMine, isFalse);
      expect(live.isUpvoted, isFalse);
      expect(repo.fetchUpvotedCalls, 0);
      expect(repo.seedDemoDataCalls, 0);

      // Guest can stream real comments on live reports.
      store.startWatchingComments('fs-live-1');
      repo.controllerForComments('fs-live-1').add([
        ReportComment(
          id: 'c-1',
          authorId: 'uid-warga-2',
          author: 'Agus',
          message: 'Komentar nyata dari Firestore.',
          createdAt: DateTime(2026, 12, 20, 10, 0),
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(store.reportById('fs-live-1')?.comments, hasLength(1));
      expect(
        store.reportById('fs-live-1')?.comments.single.message,
        'Komentar nyata dari Firestore.',
      );

      // loadComments also works for Guest.
      repo.nextFetchCommentsResult = [
        ReportComment(
          id: 'c-2',
          authorId: 'uid-warga-3',
          author: 'Siti',
          message: 'Komentar hasil fetch one-shot.',
          createdAt: DateTime(2026, 12, 20, 11, 0),
        ),
      ];
      await store.loadComments('fs-live-1');
      expect(store.reportById('fs-live-1')?.comments, hasLength(1));
      expect(
        store.reportById('fs-live-1')?.comments.single.id,
        'c-2',
      );
      store.stopWatchingComments('fs-live-1');
    });

    test('Guest write operations stay strictly blocked even when watching live Firestore', () async {
      final repo = _SpyFirestoreRepository();
      final store = CitizenStore(useFirebase: true, repository: repo);
      addTearDown(() async {
        store.dispose();
        await repo.dispose();
      });

      store.syncSession(
        userId: '',
        userName: AppUser.guest.name,
        firebaseSession: false,
        isGuest: true,
      );
      repo.reportsController.add([
        _makeLiveReport(id: 'fs-live-2', authorId: 'uid-other', votes: 3),
      ]);
      await Future<void>.delayed(Duration.zero);

      store.addReport(
        title: 'Laporan Tamu Tidak Sah',
        description: 'Tidak boleh dibuat oleh tamu.',
        category: 'Jalan',
        address: 'Jl. Merdeka',
        latitude: -6.91,
        longitude: 107.61,
        photoPath: '',
        isAnonymous: false,
        severity: 3,
      );
      await Future<void>.delayed(Duration.zero);
      expect(store.reports, hasLength(1));

      final submitResult = await store.submitReportAsync(
        title: 'Laporan Tamu Async',
        description: 'Tetap diblokir pada mode tamu.',
        category: 'Jalan',
        address: 'Jl. Merdeka',
        latitude: -6.91,
        longitude: 107.61,
        photoPath: '',
        isAnonymous: false,
        severity: 3,
      );
      expect(submitResult.success, isFalse);

      store.toggleUpvote('fs-live-2');
      expect(store.reportById('fs-live-2')?.votes, 3);
      expect(store.reportById('fs-live-2')?.isUpvoted, isFalse);

      store.addComment('fs-live-2', 'Komentar tamu harus diblokir');
      expect(store.reportById('fs-live-2')?.comments, isEmpty);

      store.removeReport('fs-live-2');
      expect(store.reportById('fs-live-2'), isNotNull);

      final flag = store.flagReport(
        reportId: 'fs-live-2',
        reason: 'Spam',
      );
      expect(flag, isNull);
      expect(store.flags, isEmpty);

      expect(repo.writeAttempts, 0);
    });

    test('Authenticated Firebase user -> logout to Guest stays synced with live Firestore and never reverts to demoReports', () async {
      final repo = _SpyFirestoreRepository()
        ..upvotedIdsForAuth = {'fs-r2'};
      final store = CitizenStore(useFirebase: true, repository: repo);
      addTearDown(() async {
        store.dispose();
        await repo.dispose();
      });

      // Sign in as authenticated Warga.
      store.syncSession(
        userId: 'uid-rina',
        userName: 'Rina Pratama',
        userRole: UserRole.warga,
        firebaseSession: true,
        isGuest: false,
      );
      expect(store.isFirebaseSession, isTrue);
      expect(repo.seedDemoDataCalls, 0);

      repo.reportsController.add([
        _makeLiveReport(id: 'fs-r1', authorId: 'uid-rina', title: 'Milik Rina'),
        _makeLiveReport(id: 'fs-r2', authorId: 'uid-other', title: 'Milik Lain'),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(store.reportById('fs-r1')?.isMine, isTrue);
      expect(store.reportById('fs-r2')?.isUpvoted, isTrue);
      expect(repo.fetchUpvotedCalls, 1);

      // Submit a report while signed in to produce a user-private notification.
      await store.submitReportAsync(
        title: 'Lubang Jalan Baru',
        description: 'Dilaporkan saat masih login.',
        category: 'Jalan',
        address: 'Jl. Dago',
        latitude: -6.9,
        longitude: 107.61,
        photoPath: '',
        isAnonymous: false,
        severity: 4,
      );
      expect(store.notifications, isNotEmpty);

      // Logout back to Guest.
      store.syncSession(
        userId: '',
        userName: AppUser.guest.name,
        firebaseSession: false,
        isGuest: true,
      );

      expect(store.isGuest, isTrue);
      expect(store.isFirebaseSession, isFalse);
      expect(store.isWatchingLiveReports, isTrue);
      expect(store.notifications, isEmpty);
      expect(store.flags, isEmpty);
      expect(store.assignmentLogs, isEmpty);
      expect(repo.watchReportsUserIds.last, '');

      // Must NOT fall back to demoReports!
      for (final demo in demoReports) {
        expect(store.reportById(demo.id), isNull);
      }
      // Existing live reports immediately strip personal flags.
      expect(store.reportById('fs-r1')?.isMine, isFalse);
      expect(store.reportById('fs-r2')?.isUpvoted, isFalse);

      // Subsequent live Firestore snapshot updates Guest feed directly.
      repo.reportsController.add([
        _makeLiveReport(id: 'fs-r3', authorId: 'uid-other', title: 'Laporan Baru Live'),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(store.reports.map((r) => r.id), ['fs-r3']);
      expect(store.reportById('fs-r3')?.isMine, isFalse);
      expect(store.reportById('fs-r3')?.isUpvoted, isFalse);
      expect(repo.fetchUpvotedCalls, 1);
    });

    test('Public stream error sets jargon-free Indonesian message and refreshReports recovers', () async {
      final repo = _SpyFirestoreRepository();
      final store = CitizenStore(useFirebase: true, repository: repo);
      addTearDown(() async {
        store.dispose();
        await repo.dispose();
      });

      store.syncSession(
        userId: '',
        userName: AppUser.guest.name,
        firebaseSession: false,
        isGuest: true,
      );

      repo.reportsController.addError(
        FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
          message: 'Firestore backend unreachable',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(store.isLoadingReports, isFalse);
      expect(store.reportsSyncError, isNotNull);
      expect(store.reportsSyncError, isNot(contains('Firestore')));
      expect(store.reportsSyncError, isNot(contains('Firebase')));

      repo.nextFetchReportsResult = [
        _makeLiveReport(id: 'fs-recovered', title: 'Laporan Pulih'),
      ];
      await store.refreshReports();

      expect(store.reportsSyncError, isNull);
      expect(store.isLoadingReports, isFalse);
      expect(store.reports.map((r) => r.id), ['fs-recovered']);
      expect(repo.fetchReportsUserIds, ['']);
    });

    test('useFirebase: false preserves demoReports for offline/unit test mode', () {
      final store = CitizenStore();
      addTearDown(store.dispose);

      expect(store.isLoadingReports, isFalse);
      expect(store.isWatchingLiveReports, isFalse);
      expect(store.reportsSyncError, isNull);
      expect(store.reports.length, demoReports.length);
      expect(store.reports.first.id, demoReports.first.id);
    });
  });

  group('Guest UI & KotaKuApp live Firestore integration', () {
    testWidgets('CitizenShell shows skeleton while loading, error retry state, and live reports once emitted', (
      tester,
    ) async {
      final repo = _SpyFirestoreRepository();
      final store = CitizenStore(useFirebase: true, repository: repo);
      addTearDown(() async {
        store.dispose();
        await repo.dispose();
      });

      store.syncSession(
        userId: '',
        userName: AppUser.guest.name,
        firebaseSession: false,
        isGuest: true,
      );

      await tester.pumpWidget(
        _wrapApp(
          CitizenShell(
            store: store,
            user: AppUser.guest,
            onLogout: () {},
            onRequestLogin: () {},
          ),
        ),
      );
      await tester.pump();

      // Loading skeleton shown, zero dummy demoReports shown.
      expect(find.byType(ReportCardSkeleton), findsAtLeastNWidgets(1));
      expect(find.byType(ReportCard), findsNothing);
      expect(find.text(demoReports.first.title), findsNothing);

      // Stream error shows clean EmptyStateView with retry button.
      repo.reportsController.addError(
        FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('reports-sync-error-view')), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);
      expect(find.textContaining('Firestore'), findsNothing);
      expect(find.textContaining('Firebase'), findsNothing);

      // Tapping retry recovers with live report from refreshReports().
      repo.nextFetchReportsResult = [
        _makeLiveReport(id: 'fs-ui-1', title: 'Trotoar Rusak Real'),
      ];
      final retryButton = find.text('Coba Lagi');
      await tester.ensureVisible(retryButton);
      await tester.pumpAndSettle();
      await tester.tap(retryButton);
      await tester.pumpAndSettle();

      expect(find.byType(ReportCardSkeleton), findsNothing);
      expect(find.byType(ReportCard), findsOneWidget);
      expect(find.text('Trotoar Rusak Real'), findsOneWidget);
      expect(find.text(demoReports.first.title), findsNothing);

      // Guest tapping live report opens ReportDetailPage with streamed comments and read-only gate.
      await tester.tap(find.byType(ReportCard).first);
      await tester.pumpAndSettle();

      expect(find.byType(ReportDetailPage), findsOneWidget);
      repo.controllerForComments('fs-ui-1').add([
        ReportComment(
          id: 'c-ui-1',
          authorId: 'uid-w1',
          author: 'Budi',
          message: 'Komentar live terlihat oleh tamu.',
          createdAt: DateTime(2026, 12, 20, 12, 0),
        ),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('Komentar live terlihat oleh tamu.'), findsOneWidget);
      expect(find.byKey(const ValueKey('guest-comment-gate')), findsOneWidget);
      expect(find.byKey(const ValueKey('comment-input')), findsNothing);
    });

    testWidgets('KotaKuApp with useFirebase: true starts Guest on live Firestore and stays live after login -> logout -> Guest', (
      tester,
    ) async {
      final repo = _SpyFirestoreRepository();
      const wargaUser = AppUser(
        id: 'uid-warga-live',
        name: 'Rina Live',
        email: 'rina@live.id',
        role: UserRole.warga,
      );
      repo.usersById[wargaUser.id] = wargaUser;
      final fakeAuth = _FakeFirebaseAuth()
        ..usersByEmail[wargaUser.email] = _FakeFirebaseUser(
          uid: wargaUser.id,
          email: wargaUser.email,
          displayName: wargaUser.name,
        );

      final authStore = AuthStore(
        useFirebase: true,
        firebaseAuth: fakeAuth,
        repository: repo,
        hashIterations: 100,
      );
      final citizenStore = CitizenStore(useFirebase: true, repository: repo);
      addTearDown(() async {
        authStore.dispose();
        citizenStore.dispose();
        await repo.dispose();
      });

      await tester.pumpWidget(
        KotaKuApp(
          authStore: authStore,
          citizenStore: citizenStore,
          useFirebase: true,
        ),
      );
      await tester.pump();

      // Starts as Guest with live loading skeleton (no demoReports).
      expect(find.byKey(const ValueKey('citizen-shell-guest')), findsOneWidget);
      expect(find.byType(ReportCardSkeleton), findsAtLeastNWidgets(1));
      expect(citizenStore.isWatchingLiveReports, isTrue);

      repo.reportsController.add([
        _makeLiveReport(id: 'app-live-1', authorId: wargaUser.id, title: 'Pohon Miring Live'),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Pohon Miring Live'), findsOneWidget);

      // Login as Firebase user.
      await tester.tap(find.byKey(const ValueKey('guest-login-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('login-email-input')),
        wargaUser.email,
      );
      await tester.enterText(
        find.byKey(const ValueKey('login-password-input')),
        'Warga#2026',
      );
      final submitBtn = find.byKey(const ValueKey('login-submit-button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(ValueKey('citizen-shell-${wargaUser.id}')), findsOneWidget);
      expect(citizenStore.isFirebaseSession, isTrue);

      // Logout and continue as Guest -> still shows live Firestore report, NEVER demoReports.
      await tester.tap(find.byKey(const ValueKey('citizen-nav-profile')));
      await tester.pumpAndSettle();
      final logoutTile = find.byKey(const ValueKey('citizen-logout-button'));
      await tester.scrollUntilVisible(logoutTile, 200);
      await tester.tap(logoutTile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluar').last);
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      final continueGuest = find.byKey(
        const ValueKey('login-continue-guest-button'),
      );
      await tester.ensureVisible(continueGuest);
      await tester.tap(continueGuest);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('citizen-shell-guest')), findsOneWidget);
      expect(citizenStore.isGuest, isTrue);
      expect(citizenStore.isFirebaseSession, isFalse);
      expect(citizenStore.isWatchingLiveReports, isTrue);
      expect(find.text('Pohon Miring Live'), findsOneWidget);
      expect(find.text(demoReports.first.title), findsNothing);
    });
  });
}

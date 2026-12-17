import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mmp_project/app/design_tokens.dart';
import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/models/city_report.dart';
import 'package:mmp_project/screens/login_page.dart';
import 'package:mmp_project/screens/my_reports_page.dart';
import 'package:mmp_project/screens/report_detail_page.dart';
import 'package:mmp_project/services/firestore_repository.dart';
import 'package:mmp_project/services/local_preferences_service.dart';
import 'package:mmp_project/state/auth_store.dart';
import 'package:mmp_project/state/citizen_store.dart';
import 'package:mmp_project/widgets/soft_deleted_block.dart';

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
  _FakeFirebaseAuth({this.fakeCurrentUser});

  User? fakeCurrentUser;
  FirebaseAuthException? resetException;
  String? lastResetEmail;

  @override
  User? get currentUser => fakeCurrentUser;

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    lastResetEmail = email;
    if (resetException != null) {
      throw resetException!;
    }
  }

  @override
  Future<void> signOut() async {
    fakeCurrentUser = null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuditRepository implements FirestoreRepository {
  final Map<String, AppUser> usersById = {};
  final StreamController<List<AppUser>> usersController =
      StreamController<List<AppUser>>.broadcast();
  final StreamController<List<CityReport>> reportsController =
      StreamController<List<CityReport>>.broadcast();
  final StreamController<List<ContentFlag>> flagsController =
      StreamController<List<ContentFlag>>.broadcast();
  final StreamController<List<AssignmentLog>> verifiedLogsController =
      StreamController<List<AssignmentLog>>.broadcast();
  final StreamController<List<AssignmentLog>> officerLogsController =
      StreamController<List<AssignmentLog>>.broadcast();
  final Map<String, StreamController<List<ReportComment>>> commentControllers =
      {};

  final List<ContentFlag> createdFlags = [];
  final List<(String, FlagStatus)> updatedFlags = [];
  final List<String> softDeletedReports = [];
  final List<(String, String)> softDeletedComments = [];
  final List<(String, String)> editedReports = [];
  int _flagSeq = 1;

  StreamController<List<ReportComment>> controllerForReport(String reportId) =>
      commentControllers.putIfAbsent(
        reportId,
        () => StreamController<List<ReportComment>>.broadcast(),
      );

  @override
  Future<AppUser?> fetchUserProfile(String uid) async => usersById[uid];

  @override
  Stream<List<AppUser>> watchAllUsers() => usersController.stream;

  @override
  Stream<List<CityReport>> watchReports({String? currentUserId}) =>
      reportsController.stream;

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

  @override
  String newFlagId() => 'fs-flag-${_flagSeq++}';

  @override
  Future<String> createFlag(ContentFlag flag) async {
    createdFlags.add(flag);
    return flag.id;
  }

  @override
  Future<void> updateFlagReview({
    required String flagId,
    required FlagStatus status,
    FlagClassification? classification,
    String? operatorNote,
    String? reviewedByName,
    DateTime? reviewedAt,
  }) async {
    updatedFlags.add((flagId, status));
  }

  @override
  Stream<List<ContentFlag>> watchFlags() => flagsController.stream;

  @override
  Stream<List<AssignmentLog>> watchVerifiedLogs() =>
      verifiedLogsController.stream;

  @override
  Stream<List<AssignmentLog>> watchOfficerLogs(String officerId) =>
      officerLogsController.stream;

  @override
  Stream<List<ReportComment>> watchComments(String reportId) =>
      controllerForReport(reportId).stream;

  @override
  Future<List<ReportComment>> fetchComments(String reportId) async => const [];

  @override
  Future<void> softDeleteReportByAdmin({required String reportId}) async {
    softDeletedReports.add(reportId);
  }

  @override
  Future<void> softDeleteCommentByAdmin({
    required String reportId,
    required String commentId,
  }) async {
    softDeletedComments.add((reportId, commentId));
  }

  @override
  Future<void> updateReportByAuthor({
    required String reportId,
    required String title,
    required String description,
    required String category,
    required String address,
    required double latitude,
    required double longitude,
    required int severity,
  }) async {
    editedReports.add((reportId, title));
  }

  Future<void> dispose() async {
    await usersController.close();
    await reportsController.close();
    await flagsController.close();
    await verifiedLogsController.close();
    await officerLogsController.close();
    for (final c in commentControllers.values) {
      await c.close();
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapWithAppTheme(Widget child) {
  return MaterialApp(
    theme: buildKotaKuTheme(Brightness.light),
    home: child,
  );
}

void main() {
  group('Tahap 1 — Live Firebase sync, media & moderation persistence', () {
    test('Operator Firebase session streams live Petugas accounts from watchAllUsers', () async {
      final repo = _FakeAuditRepository();
      const operatorUser = AppUser(
        id: 'op-live-1',
        name: 'Operator Live',
        email: 'operator@live.id',
        role: UserRole.operator,
      );
      repo.usersById[operatorUser.id] = operatorUser;

      final fakeAuth = _FakeFirebaseAuth(
        fakeCurrentUser: _FakeFirebaseUser(
          uid: operatorUser.id,
          email: operatorUser.email,
          displayName: operatorUser.name,
        ),
      );

      final authStore = AuthStore(
        useFirebase: true,
        firebaseAuth: fakeAuth,
        repository: repo,
        hashIterations: 100,
      );

      await authStore.restoreSession();
      expect(authStore.currentUser?.role, UserRole.operator);

      repo.usersController.add([
        operatorUser,
        const AppUser(
          id: 'petugas-live-99',
          name: 'Andi Lapangan',
          email: 'andi@live.id',
          role: UserRole.petugas,
        ),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(
        authStore.activeOfficers.any((u) => u.id == 'petugas-live-99'),
        isTrue,
      );

      authStore.dispose();
      await repo.dispose();
    });

    test('Avatar photo sanitization & model serialization preserve valid data URIs only', () {
      const dataUri = 'data:image/jpeg;base64,QUJDRA==';
      expect(FirestoreRepository.sanitizeAvatarPhoto(dataUri), dataUri);
      expect(
        FirestoreRepository.sanitizeAvatarPhoto('https://example.com/a.jpg'),
        'https://example.com/a.jpg',
      );
      expect(
        FirestoreRepository.sanitizeAvatarPhoto('/data/user/0/cache/pic.jpg'),
        isNull,
      );
      expect(
        FirestoreRepository.sanitizeAvatarPhoto(
          'data:image/jpeg;base64,${'A' * 250000}',
        ),
        isNull,
      );

      const userWithAvatar = AppUser(
        id: 'u1',
        name: 'Warga',
        email: 'w@kota.id',
        role: UserRole.warga,
        photoUrl: dataUri,
      );
      expect(userWithAvatar.toFirestore()['photoUrl'], dataUri);
      expect(userWithAvatar.copyWith(clearPhotoUrl: true).photoUrl, isNull);

      final report = CityReport(
        id: 'r1',
        authorId: 'u1',
        authorName: 'Warga',
        authorPhotoUrl: dataUri,
        title: 'Lampu mati',
        description: 'Lampu jalan mati total',
        category: 'Lampu Jalan',
        address: 'Jl. Dago',
        latitude: -6.9,
        longitude: 107.6,
        createdAt: DateTime(2026, 12, 1),
        votes: 0,
        comments: const [],
        status: ReportStatus.reported,
      );
      expect(report.toFirestore()['authorPhotoUrl'], dataUri);
    });

    test('ContentFlag roundtrips through Firestore map with all fields intact', () {
      final now = DateTime(2026, 12, 17, 10, 30);
      final flag = ContentFlag(
        id: 'flag-99',
        reportId: 'report-1',
        reportTitle: 'Jalan berlubang',
        reportCategory: 'Jalan',
        reason: 'Tidak pantas',
        reportedById: 'u-warga',
        reportedByName: 'Rina',
        createdAt: now,
        targetType: 'comment',
        commentId: 'c-42',
        contentPreview: 'Komentar kasar',
        status: FlagStatus.escalatedToAdmin,
        classification: FlagClassification.inappropriate,
        operatorNote: 'Perlu penghapusan oleh admin',
        reviewedByName: 'Budi Operator',
        reviewedAt: now.add(const Duration(minutes: 10)),
      );

      final restored = ContentFlag.fromFirestore(flag.toFirestore(), id: flag.id);
      expect(restored.id, 'flag-99');
      expect(restored.targetType, 'comment');
      expect(restored.commentId, 'c-42');
      expect(restored.status, FlagStatus.escalatedToAdmin);
      expect(restored.classification, FlagClassification.inappropriate);
      expect(restored.operatorNote, 'Perlu penghapusan oleh admin');
      expect(restored.reviewedByName, 'Budi Operator');
      expect(restored.reviewedAt, now.add(const Duration(minutes: 10)));
    });

    test('CitizenStore syncs moderation actions & live streams in Firebase mode', () async {
      final repo = _FakeAuditRepository();
      final store = CitizenStore(useFirebase: true, repository: repo);

      store.syncSession(
        userId: 'op-1',
        userName: 'Budi Operator',
        userRole: UserRole.operator,
        firebaseSession: true,
      );

      final report = CityReport(
        id: 'live-r1',
        authorId: 'warga-1',
        authorName: 'Rina',
        title: 'Sampah menumpuk',
        description: 'Tumpukan sampah belum diangkut sejak kemarin.',
        category: 'Sampah',
        address: 'Jl. Riau',
        latitude: -6.91,
        longitude: 107.61,
        createdAt: DateTime(2026, 12, 17, 9, 0),
        votes: 0,
        comments: const [],
        status: ReportStatus.reported,
      );
      repo.reportsController.add([report]);
      await Future<void>.delayed(Duration.zero);

      final flag = store.flagReport(
        reportId: 'live-r1',
        reason: 'Spam',
        reporterId: 'op-1',
        reporterName: 'Budi Operator',
      );
      expect(flag, isNotNull);
      expect(repo.createdFlags.length, 1);

      const opUser = AppUser(
        id: 'op-1',
        name: 'Budi Operator',
        email: 'op@kota.id',
        role: UserRole.operator,
      );
      store.escalateFlagToAdmin(
        flagId: flag!.id,
        operatorUser: opUser,
        classification: FlagClassification.spam,
        operatorNote: 'Promosi berulang tidak terkait layanan kota.',
      );
      expect(
        repo.updatedFlags.any(
          (e) => e.$1 == flag.id && e.$2 == FlagStatus.escalatedToAdmin,
        ),
        isTrue,
      );

      store.syncSession(
        userId: 'admin-1',
        userName: 'Andi Admin',
        userRole: UserRole.admin,
        firebaseSession: true,
      );
      repo.verifiedLogsController.add([
        AssignmentLog(
          id: 'log-v-1',
          reportId: 'live-r1',
          reportTitle: 'Sampah menumpuk',
          reportAddress: 'Jl. Riau',
          officerId: 'petugas-1',
          officerName: 'Dimas',
          outcome: OfficerWorkOutcome.resolved,
          officerNote: 'Sudah dibersihkan tuntas.',
          evidencePhotoPaths: const ['data:image/jpeg;base64,QUJD'],
          assignmentStatus: AssignmentStatus.verified,
          submittedAt: DateTime(2026, 12, 17, 10, 0),
          verifiedAt: DateTime(2026, 12, 17, 11, 0),
        ),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(store.verifiedOversightLogs.length, 1);

      store.startWatchingComments('live-r1');
      repo.controllerForReport('live-r1').add([
        ReportComment(
          id: 'c-live-1',
          authorId: 'warga-2',
          author: 'Agus',
          message: 'Terima kasih tim kebersihan!',
          createdAt: DateTime(2026, 12, 17, 11, 5),
        ),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(store.reportById('live-r1')?.comments.length, 1);
      store.stopWatchingComments('live-r1');

      const adminUser = AppUser(
        id: 'admin-1',
        name: 'Andi Admin',
        email: 'admin@kota.id',
        role: UserRole.admin,
      );
      store.softDeleteFlaggedReportByAdmin(
        flagId: flag.id,
        adminUser: adminUser,
      );
      expect(repo.softDeletedReports, contains('live-r1'));

      store.dispose();
      await repo.dispose();
    });
  });

  group('Tahap 2 — Comment moderation, citizen self-edit & persistence', () {
    test('softDeleteCommentByAdmin replaces comment & resolves matching comment flags', () {
      final store = CitizenStore();
      const nonAdmin = AppUser(
        id: 'user-operator-1',
        name: 'Budi',
        email: 'op@kota.id',
        role: UserRole.operator,
      );
      const admin = AppUser(
        id: 'user-admin-1',
        name: 'Andi Kusuma',
        email: 'admin@kotaku.id',
        role: UserRole.admin,
      );

      final flagged = store.flagReport(
        reportId: 'report-1',
        reason: 'Tidak pantas',
        commentId: 'comment-seed-1',
        contentPreview: 'Saya juga melihat ini tadi pagi.',
      );
      expect(flagged?.targetType, 'comment');

      expect(
        store.softDeleteCommentByAdmin(
          reportId: 'report-1',
          commentId: 'comment-seed-1',
          adminUser: nonAdmin,
        ),
        isFalse,
      );

      expect(
        store.softDeleteCommentByAdmin(
          reportId: 'report-1',
          commentId: 'comment-seed-1',
          adminUser: admin,
        ),
        isTrue,
      );

      final comment = store
          .reportById('report-1')!
          .comments
          .firstWhere((c) => c.id == 'comment-seed-1');
      expect(comment.isDeleted, isTrue);
      expect(comment.message, '<telah dihapus admin>');

      final resolvedFlag = store.flags.firstWhere((f) => f.id == flagged!.id);
      expect(resolvedFlag.status, FlagStatus.resolved);
      store.dispose();
    });

    testWidgets('ReportDetailPage lets Admin soft-delete and Warga flag comments', (tester) async {
      final store = CitizenStore();
      const admin = AppUser(
        id: 'user-admin-1',
        name: 'Andi Kusuma',
        email: 'admin@kotaku.id',
        role: UserRole.admin,
      );

      await tester.pumpWidget(
        _wrapWithAppTheme(
          ReportDetailPage(
            store: store,
            reportId: 'report-1',
            currentUser: admin,
          ),
        ),
      );

      final deleteBtn = find.byKey(const ValueKey('admin-delete-comment-comment-seed-1'));
      expect(deleteBtn, findsOneWidget);
      await tester.ensureVisible(deleteBtn);
      await tester.pumpAndSettle();
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('confirm-admin-delete-comment')));
      await tester.pumpAndSettle();
      expect(find.byType(SoftDeletedBlock), findsOneWidget);

      const warga = AppUser(
        id: 'user-warga-2',
        name: 'Agus',
        email: 'agus@kotaku.id',
        role: UserRole.warga,
      );
      await tester.pumpWidget(
        _wrapWithAppTheme(
          ReportDetailPage(
            store: store,
            reportId: 'report-1',
            currentUser: warga,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final flagBtn = find.byKey(const ValueKey('flag-comment-comment-seed-2'));
      expect(flagBtn, findsOneWidget);
      await tester.ensureVisible(flagBtn);
      await tester.pumpAndSettle();
      await tester.tap(flagBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('flag-submit-button')));
      await tester.pumpAndSettle();

      expect(
        store.flags.any(
          (f) => f.targetType == 'comment' && f.commentId == 'comment-seed-2',
        ),
        isTrue,
      );
      store.dispose();
    });

    test('updateOwnReportAsync allows editing unassigned reported report and blocks processed ones', () async {
      final store = CitizenStore(
        activeUserId: 'user-warga-1',
        activeUserName: 'Rina Pratama',
      );
      final submit = await store.submitReportAsync(
        title: 'Lampu taman mati total',
        description: 'Semua lampu di jalur pejalan kaki taman padam sejak malam.',
        category: 'Lampu Jalan',
        address: 'Taman Kota Bandung',
        latitude: -6.91,
        longitude: 107.61,
        photoPath: '',
        isAnonymous: false,
        severity: 3,
      );
      expect(submit.success, isTrue);

      final editOk = await store.updateOwnReportAsync(
        reportId: submit.report!.id,
        title: 'Tiga lampu taman padam',
        description: 'Tiga tiang lampu taman di sisi utara padam seluruhnya malam ini.',
        category: 'Fasilitas Umum',
        address: 'Taman Kota Sisi Utara',
        severity: 4,
      );
      expect(editOk.success, isTrue);
      expect(store.reportById(submit.report!.id)?.title, 'Tiga lampu taman padam');
      expect(store.reportById(submit.report!.id)?.severity, 4);

      // report-1 is already assigned / inProgress -> must be rejected
      final editBlocked = await store.updateOwnReportAsync(
        reportId: 'report-1',
        title: 'Judul baru yang tidak boleh disimpan',
        description: 'Deskripsi baru untuk laporan yang sedang diproses.',
        category: 'Jalan',
        address: 'Jl. Merdeka',
        severity: 2,
      );
      expect(editBlocked.success, isFalse);
      store.dispose();
    });

    testWidgets('ReportDetailPage exposes Edit laporan menu for unassigned Dilaporkan owner', (tester) async {
      final store = CitizenStore(
        activeUserId: 'user-warga-1',
        activeUserName: 'Rina Pratama',
      );
      final submit = await store.submitReportAsync(
        title: 'Trotoar retak di depan sekolah',
        description: 'Ubin trotoar banyak yang terlepas dan membahayakan siswa.',
        category: 'Jalan',
        address: 'Jl. Belitung No. 4',
        latitude: -6.912,
        longitude: 107.614,
        photoPath: '',
        isAnonymous: false,
        severity: 3,
      );
      const owner = AppUser(
        id: 'user-warga-1',
        name: 'Rina Pratama',
        email: 'warga@kotaku.id',
        role: UserRole.warga,
      );

      await tester.pumpWidget(
        _wrapWithAppTheme(
          ReportDetailPage(
            store: store,
            reportId: submit.report!.id,
            currentUser: owner,
          ),
        ),
      );

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('report-menu-edit')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('report-menu-edit')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('edit-report-title-field')),
        'Trotoar retak parah depan sekolah',
      );
      await tester.tap(find.byKey(const ValueKey('edit-report-save-button')));
      await tester.pumpAndSettle();

      expect(
        store.reportById(submit.report!.id)?.title,
        'Trotoar retak parah depan sekolah',
      );

      // Assigned/inProgress report should not show Edit laporan menu
      await tester.pumpWidget(
        _wrapWithAppTheme(
          ReportDetailPage(
            store: store,
            reportId: 'report-1',
            currentUser: owner,
          ),
        ),
      );
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('report-menu-edit')), findsNothing);
      store.dispose();
    });

    testWidgets('MyReportsPage passes currentUser so ReportDetailPage allows commenting', (tester) async {
      final store = CitizenStore(
        activeUserId: 'user-warga-1',
        activeUserName: 'Rina Pratama',
      );
      const owner = AppUser(
        id: 'user-warga-1',
        name: 'Rina Pratama',
        email: 'warga@kotaku.id',
        role: UserRole.warga,
      );

      await tester.pumpWidget(
        _wrapWithAppTheme(
          MyReportsPage(store: store, currentUser: owner),
        ),
      );

      await tester.tap(find.text('Jalan berlubang di dekat taman').first);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('comment-input')), findsOneWidget);
      expect(find.byKey(const ValueKey('guest-comment-gate')), findsNothing);
      store.dispose();
    });

    test('LocalPreferencesService & CitizenStore persist ThemeMode, draft, and read notifications', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = LocalPreferencesService();

      await prefs.saveThemeMode(ThemeMode.dark);
      expect(await prefs.loadThemeMode(), ThemeMode.dark);

      final storeA = CitizenStore(localPreferences: prefs);
      storeA.saveDraft(
        const ReportDraft(
          title: 'Draft tersimpan',
          description: 'Deskripsi draft tersimpan di perangkat',
          category: 'Jalan',
          address: 'Jl. Asia Afrika',
          severity: 4,
        ),
      );

      final firstWargaNotif = storeA
          .notificationsForRole(UserRole.warga, userId: 'user-warga-1')
          .first;
      storeA.markNotificationAsRead(firstWargaNotif.id, userId: 'user-warga-1');
      await Future<void>.delayed(Duration.zero);

      final storeB = CitizenStore(localPreferences: prefs);
      await storeB.hydrateLocalState();

      expect(storeB.currentDraft?.title, 'Draft tersimpan');
      expect(storeB.currentDraft?.address, 'Jl. Asia Afrika');
      final restoredNotif = storeB
          .notificationsForRole(UserRole.warga, userId: 'user-warga-1')
          .firstWhere((n) => n.id == firstWargaNotif.id);
      expect(restoredNotif.isReadBy(userId: 'user-warga-1'), isTrue);

      storeB.clearDraft();
      await Future<void>.delayed(Duration.zero);
      expect(await prefs.loadReportDraft(), isNull);

      storeA.dispose();
      storeB.dispose();
    });
  });

  group('Tahap 3 — Reset password feedback', () {
    test('requestPasswordResetAsync validates, hides unknown emails, and surfaces network error', () async {
      final invalidAuth = _FakeFirebaseAuth();
      final repo = _FakeAuditRepository();
      final store = AuthStore(
        useFirebase: true,
        firebaseAuth: invalidAuth,
        repository: repo,
        hashIterations: 100,
      );

      final badEmail = await store.requestPasswordResetAsync('bukan-email');
      expect(badEmail.isSuccess, isFalse);

      invalidAuth.resetException = FirebaseAuthException(code: 'user-not-found');
      final hidden = await store.requestPasswordResetAsync('tidakada@kotaku.id');
      expect(hidden.isSuccess, isTrue);
      expect(hidden.message, AuthStore.passwordResetNeutralMessage);

      invalidAuth.resetException =
          FirebaseAuthException(code: 'network-request-failed');
      final offline = await store.requestPasswordResetAsync('warga@kotaku.id');
      expect(offline.isSuccess, isFalse);
      expect(offline.message, contains('Koneksi internet bermasalah'));
      store.dispose();
      await repo.dispose();
    });

    testWidgets('LoginPage forgot password dialog awaits requestPasswordResetAsync and shows neutral SnackBar', (tester) async {
      final authStore = AuthStore(hashIterations: 100);

      await tester.pumpWidget(
        _wrapWithAppTheme(
          LoginPage(authStore: authStore, onContinueAsGuest: () {}),
        ),
      );

      await tester.tap(find.text('Lupa kata sandi?'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        'warga@kotaku.id',
      );
      await tester.tap(find.text('Kirim Tautan'));
      await tester.pumpAndSettle();

      expect(find.text(AuthStore.passwordResetNeutralMessage), findsOneWidget);
      authStore.dispose();
    });
  });
}

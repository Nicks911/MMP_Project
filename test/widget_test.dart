import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/app/kotaku_app.dart';
import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/screens/citizen_shell.dart';
import 'package:mmp_project/screens/login_page.dart';
import 'package:mmp_project/screens/report_detail_page.dart';
import 'package:mmp_project/screens/role_dashboard_shell.dart';
import 'package:mmp_project/state/auth_store.dart';
import 'package:mmp_project/state/citizen_store.dart';
import 'package:mmp_project/widgets/report_card.dart';

Future<void> _openLoginFromGuestIfNeeded(WidgetTester tester) async {
  final guestLogin = find.byKey(const ValueKey('guest-login-button'));
  if (guestLogin.evaluate().isNotEmpty) {
    await tester.tap(guestLogin);
    await tester.pumpAndSettle();
  }
}

Future<void> _loginWithCredentials(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await _openLoginFromGuestIfNeeded(tester);
  await tester.enterText(find.byKey(const ValueKey('login-email-input')), email);
  await tester.enterText(
    find.byKey(const ValueKey('login-password-input')),
    password,
  );
  final submitButton = find.byKey(const ValueKey('login-submit-button'));
  await tester.ensureVisible(submitButton);
  await tester.tap(submitButton);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'app starts in guest mode when unauthenticated and allows viewing reports and map only',
    (tester) async {
      final authStore = AuthStore(hashIterations: 100);
      await tester.pumpWidget(KotaKuApp(authStore: authStore));
      await tester.pumpAndSettle();

      // Starts directly as Guest on CitizenShell
      expect(find.byKey(const ValueKey('citizen-shell-guest')), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
      expect(find.byKey(const ValueKey('guest-mode-banner')), findsOneWidget);
      expect(find.byKey(const ValueKey('guest-login-button')), findsOneWidget);
      expect(find.byType(ReportCard), findsAtLeastNWidgets(1));

      // Guest bottom navigation only exposes Beranda & Peta (no Asisten, Profil, or Buat Laporan)
      expect(find.byKey(const ValueKey('citizen-nav-home')), findsOneWidget);
      expect(find.byKey(const ValueKey('citizen-nav-map')), findsOneWidget);
      expect(find.byKey(const ValueKey('citizen-nav-assistant')), findsNothing);
      expect(find.byKey(const ValueKey('citizen-nav-profile')), findsNothing);
      expect(find.byKey(const ValueKey('create-report')), findsNothing);
      expect(find.byKey(const ValueKey('forum-quick-composer')), findsNothing);

      // Guest cannot upvote or comment inside ReportDetailPage
      final firstCard = find.byType(ReportCard).first;
      await tester.ensureVisible(firstCard);
      await tester.tap(firstCard);
      await tester.pumpAndSettle();

      expect(find.byType(ReportDetailPage), findsOneWidget);
      final upvoteButton = tester.widget<OutlinedButton>(
        find.byKey(const ValueKey('detail-upvote-button')),
      );
      expect(upvoteButton.onPressed, isNull);
      expect(find.byKey(const ValueKey('comment-input')), findsNothing);
      expect(find.byKey(const ValueKey('guest-comment-gate')), findsOneWidget);

      // Tapping Masuk from detail page opens LoginPage with Continue as Guest and hides demo credentials by default
      final detailLogin = find.byKey(const ValueKey('detail-guest-login-button'));
      await tester.scrollUntilVisible(
        detailLogin,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(detailLogin);
      await tester.pumpAndSettle();
      await tester.tap(detailLogin);
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byKey(const ValueKey('demo-credentials-card')), findsNothing);

      // Can return to Guest mode from LoginPage
      final continueGuest = find.byKey(
        const ValueKey('login-continue-guest-button'),
      );
      await tester.ensureVisible(continueGuest);
      await tester.tap(continueGuest);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('citizen-shell-guest')), findsOneWidget);
      authStore.dispose();
    },
  );

  testWidgets('citizen logs in, switches to their reports, and can log out', (
    tester,
  ) async {
    final authStore = AuthStore(hashIterations: 100);
    await tester.pumpWidget(KotaKuApp(authStore: authStore));
    await tester.pumpAndSettle();

    await _loginWithCredentials(
      tester,
      email: 'warga@kotaku.id',
      password: 'Warga#2026',
    );

    expect(find.byType(CitizenShell), findsOneWidget);
    expect(find.text('KotaKu Lapor'), findsOneWidget);
    expect(find.byType(ReportCard), findsAtLeastNWidgets(1));
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Peta'), findsOneWidget);
    expect(find.text('Asisten'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
    expect(find.byKey(const ValueKey('create-report')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('citizen-nav-assistant')));
    await tester.pumpAndSettle();
    expect(find.text('Asisten Kota'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('citizen-nav-profile')));
    await tester.pumpAndSettle();

    final myReportsTile = find.byKey(const ValueKey('citizen-my-reports-button'));
    await tester.ensureVisible(myReportsTile);
    await tester.tap(myReportsTile);
    await tester.pumpAndSettle();

    expect(find.text('Laporanku'), findsOneWidget);
    expect(find.byType(ReportCard), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    final logoutTile = find.byKey(const ValueKey('citizen-logout-button'));
    await tester.scrollUntilVisible(logoutTile, 200);
    await tester.tap(logoutTile);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Keluar').last);
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    authStore.dispose();
  });

  testWidgets('citizen can comment on a report after logging in', (tester) async {
    final authStore = AuthStore(hashIterations: 100);
    await tester.pumpWidget(KotaKuApp(authStore: authStore));
    await tester.pumpAndSettle();

    await _loginWithCredentials(
      tester,
      email: 'warga@kotaku.id',
      password: 'Warga#2026',
    );

    final reportCard = find.byType(ReportCard).first;
    await tester.ensureVisible(reportCard);
    await tester.tap(reportCard);
    await tester.pumpAndSettle();

    expect(find.byType(ReportDetailPage), findsOneWidget);
    final commentInput = find.byKey(const ValueKey('comment-input'));
    await tester.ensureVisible(commentInput);
    await tester.enterText(commentInput, 'Mohon segera ditangani.');
    final sendComment = find.byTooltip('Kirim komentar');
    await tester.ensureVisible(sendComment);
    await tester.tap(sendComment);
    await tester.pumpAndSettle();

    expect(find.text('Mohon segera ditangani.'), findsOneWidget);
    authStore.dispose();
  });

  testWidgets('operator, petugas, and admin route to role dashboards', (
    tester,
  ) async {
    final roleCases = <(String, String, String, String)>[
      (
        'operator@kotaku.id',
        'Operator#2026',
        'perlu ditugaskan',
        'Antrean Penugasan',
      ),
      (
        'petugas@kotaku.id',
        'Petugas#2026',
        'tugas aktif',
        'Tugas Saya',
      ),
      (
        'admin@kotaku.id',
        'Admin#2026',
        'eskalasi moderasi',
        'Moderasi Konten',
      ),
    ];

    final authStore = AuthStore(hashIterations: 100);
    await tester.pumpWidget(KotaKuApp(authStore: authStore));
    await tester.pumpAndSettle();

    for (final (email, password, subtitleFragment, centerTitle) in roleCases) {
      await _loginWithCredentials(tester, email: email, password: password);

      expect(find.byType(RoleDashboardShell), findsOneWidget);
      expect(find.textContaining(subtitleFragment), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('role-center-action')));
      await tester.pumpAndSettle();
      expect(find.text(centerTitle), findsOneWidget);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();

      final logoutBtn = find.byKey(const ValueKey('role-logout-button'));
      await tester.scrollUntilVisible(
        logoutBtn,
        150,
        scrollable: find
            .descendant(
              of: find.byType(IndexedStack),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      await tester.ensureVisible(logoutBtn);
      await tester.pumpAndSettle();
      await tester.tap(logoutBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluar').last);
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
    }
    authStore.dispose();
  });

  testWidgets('suspended account is blocked with error banner on login page', (
    tester,
  ) async {
    final authStore = AuthStore(hashIterations: 100);
    await tester.pumpWidget(KotaKuApp(authStore: authStore));
    await tester.pumpAndSettle();

    await _loginWithCredentials(
      tester,
      email: 'suspended@kotaku.id',
      password: 'Warga#2026',
    );

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-error-banner')), findsOneWidget);
    authStore.dispose();
  });

  testWidgets('login page renders without overflow on 320dp screen and 2.0x text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final authStore = AuthStore(hashIterations: 100);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2.0),
        ),
        child: KotaKuApp(authStore: authStore),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('citizen-shell-guest')), findsOneWidget);

    await _openLoginFromGuestIfNeeded(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(LoginPage), findsOneWidget);
    authStore.dispose();
  });

  testWidgets('password input stays editable after invalid or wrong login password', (
    tester,
  ) async {
    final authStore = AuthStore(hashIterations: 100);
    await tester.pumpWidget(KotaKuApp(authStore: authStore));
    await tester.pumpAndSettle();

    // 1. Short/invalid password format
    await _loginWithCredentials(
      tester,
      email: 'warga@kotaku.id',
      password: '123',
    );
    expect(find.text('Kata sandi minimal 8 karakter.'), findsOneWidget);

    // 2. Wrong password (8+ chars, fails verification)
    await _loginWithCredentials(
      tester,
      email: 'warga@kotaku.id',
      password: 'WrongPassword1',
    );
    expect(find.byKey(const ValueKey('auth-error-banner')), findsOneWidget);
    expect(find.byType(LoginPage), findsOneWidget);

    // 3. Password input remains editable and succeeds on valid password
    await _loginWithCredentials(
      tester,
      email: 'warga@kotaku.id',
      password: 'Warga#2026',
    );
    expect(find.byType(CitizenShell), findsOneWidget);
    authStore.dispose();
  });

  testWidgets('register password inputs stay editable after invalid rules or mismatched password', (
    tester,
  ) async {
    final authStore = AuthStore(hashIterations: 100);
    await tester.pumpWidget(KotaKuApp(authStore: authStore));
    await tester.pumpAndSettle();
    await _openLoginFromGuestIfNeeded(tester);

    final openRegister = find.byKey(const ValueKey('open-register-button'));
    await tester.ensureVisible(openRegister);
    await tester.tap(openRegister);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('register-name-input')),
      'Budi Santoso',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register-email-input')),
      'budi@kotaku.id',
    );

    // 1. Toggle visibility and enter password violating rule (no digit),
    //    matching the unobscured password + validation error scenario.
    await tester.tap(find.byTooltip('Tampilkan kata sandi'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('register-password-input')),
      'IniPassword',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register-confirm-password-input')),
      'IniPassword',
    );

    final registerSubmit = find.byKey(const ValueKey('register-submit-button'));
    await tester.ensureVisible(registerSubmit);
    await tester.tap(registerSubmit);
    await tester.pumpAndSettle();

    expect(
      find.text('Gunakan kombinasi huruf besar, huruf kecil, dan angka.'),
      findsOneWidget,
    );

    // Verify password field is not readOnly, unobscured, and remains editable
    final passwordField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey('register-password-input')),
        matching: find.byType(TextField),
      ),
    );
    expect(passwordField.readOnly, isFalse);
    expect(passwordField.obscureText, isFalse);

    // 2. Fix password to satisfy rule; confirm password now mismatches
    await tester.enterText(
      find.byKey(const ValueKey('register-password-input')),
      'IniPassword1',
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Gunakan kombinasi huruf besar, huruf kecil, dan angka.'),
      findsNothing,
    );

    await tester.ensureVisible(registerSubmit);
    await tester.tap(registerSubmit);
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi kata sandi tidak cocok.'), findsOneWidget);

    // 3. Toggle confirm visibility, fix confirm password, and submit cleanly
    await tester.tap(find.byTooltip('Tampilkan konfirmasi kata sandi'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('register-confirm-password-input')),
      'IniPassword1',
    );
    await tester.ensureVisible(registerSubmit);
    await tester.tap(registerSubmit);
    await tester.pumpAndSettle();

    expect(find.byType(CitizenShell), findsOneWidget);
    authStore.dispose();
  });

  testWidgets('Google sign-in button logs in Warga and cancel leaves form clean', (
    tester,
  ) async {
    var shouldSucceed = false;
    final authStore = AuthStore(
      hashIterations: 100,
      googleSignInOverride: () async {
        if (!shouldSucceed) {
          return AuthResult.failure(
            AuthStatus.cancelled,
            'Masuk dengan Google dibatalkan.',
          );
        }
        return AuthResult.success(
          const AppUser(
            id: 'google-warga-1',
            name: 'Nadia Google',
            email: 'nadia@gmail.com',
            role: UserRole.warga,
          ),
        );
      },
    );

    await tester.pumpWidget(KotaKuApp(authStore: authStore));
    await tester.pumpAndSettle();
    await _openLoginFromGuestIfNeeded(tester);

    final googleBtn = find.byKey(const ValueKey('login-google-button'));
    await tester.ensureVisible(googleBtn);
    await tester.tap(googleBtn);
    await tester.pumpAndSettle();

    // Cancel keeps user on LoginPage with no error banner
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-error-banner')), findsNothing);

    // Succeeding routes directly into CitizenShell
    shouldSucceed = true;
    await tester.tap(googleBtn);
    await tester.pumpAndSettle();

    expect(find.byType(CitizenShell), findsOneWidget);
    authStore.dispose();
  });

  test('CitizenStore blocks upvote, comment, and report submission in guest mode', () async {
    final store = CitizenStore();
    store.syncSession(
      userId: '',
      userName: AppUser.guest.name,
      firebaseSession: false,
      isGuest: true,
    );

    final target = store.reportById('report-2')!;
    final initialVotes = target.votes;
    final initialComments = target.comments.length;
    final initialTotal = store.reports.length;

    // Guest has no owned reports
    expect(store.myReports, isEmpty);

    // Upvote is blocked
    store.toggleUpvote(target.id);
    expect(store.reportById(target.id)!.votes, initialVotes);
    expect(store.reportById(target.id)!.isUpvoted, isFalse);

    // Comment is blocked
    store.addComment(target.id, 'Komentar dari tamu');
    expect(store.reportById(target.id)!.comments.length, initialComments);

    // Report creation is blocked
    final submitResult = await store.submitReportAsync(
      title: 'Laporan Tamu',
      description: 'Tidak boleh tersimpan',
      category: 'Jalan',
      address: 'Jl. Merdeka',
      latitude: -6.9147,
      longitude: 107.6098,
      photoPath: '',
      isAnonymous: false,
      severity: 3,
    );
    expect(submitResult.success, isFalse);
    expect(store.reports.length, initialTotal);

    store.dispose();
  });
}

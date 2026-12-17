import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/screens/officer_task_detail_page.dart';
import 'package:mmp_project/screens/officer_tasks_tab.dart';
import 'package:mmp_project/screens/operator_assignment_page.dart';
import 'package:mmp_project/screens/operator_moderation_page.dart';
import 'package:mmp_project/screens/operator_verification_page.dart';
import 'package:mmp_project/screens/report_detail_page.dart';
import 'package:mmp_project/screens/role_dashboard_shell.dart';
import 'package:mmp_project/screens/settings_page.dart';
import 'package:mmp_project/state/auth_store.dart';
import 'package:mmp_project/state/citizen_store.dart';
import 'package:mmp_project/widgets/kotaku_bottom_nav_bar.dart';
import 'package:mmp_project/widgets/operational_report_card.dart';

const _adminUser = AppUser(
  id: 'user-admin-1',
  name: 'Andi Kusuma',
  email: 'admin@kotaku.id',
  role: UserRole.admin,
);

const _operatorUser = AppUser(
  id: 'user-operator-1',
  name: 'Budi Santoso',
  email: 'operator@kotaku.id',
  role: UserRole.operator,
);

const _petugasUser = AppUser(
  id: 'user-petugas-1',
  name: 'Dimas Wijaya',
  email: 'petugas@kotaku.id',
  role: UserRole.petugas,
);

const _petugasFreeUser = AppUser(
  id: 'user-petugas-idle',
  name: 'Eko Pratama',
  email: 'eko@kotaku.id',
  role: UserRole.petugas,
);

void main() {
  group('Store UX support methods', () {
    test(
      'AuthStore.updateUserByAdminAsync enforces admin auth, self-guard, and clears reason when reactivating',
      () async {
        final authStore = AuthStore(hashIterations: 100);

        final unauth = await authStore.updateUserByAdminAsync(
          userId: 'user-warga-7',
          role: UserRole.petugas,
          isSuspended: false,
        );
        expect(unauth.status, AuthStatus.validationError);

        final adminLogin = await authStore.loginAsync(
          email: 'admin@kotaku.id',
          password: 'Admin#2026',
        );
        expect(adminLogin.status, AuthStatus.success);

        final selfDemote = await authStore.updateUserByAdminAsync(
          userId: _adminUser.id,
          role: UserRole.warga,
          isSuspended: false,
        );
        expect(selfDemote.status, AuthStatus.validationError);

        final selfSuspend = await authStore.updateUserByAdminAsync(
          userId: _adminUser.id,
          role: UserRole.admin,
          isSuspended: true,
        );
        expect(selfSuspend.status, AuthStatus.validationError);

        final suspendRes = await authStore.updateUserByAdminAsync(
          userId: 'user-warga-7',
          role: UserRole.petugas,
          isSuspended: true,
          suspendedReason: 'Verifikasi identitas diperlukan',
        );
        expect(suspendRes.status, AuthStatus.success);
        expect(suspendRes.user!.role, UserRole.petugas);
        expect(suspendRes.user!.isSuspended, isTrue);
        expect(
          suspendRes.user!.suspendedReason,
          'Verifikasi identitas diperlukan',
        );

        final reactivateRes = await authStore.updateUserByAdminAsync(
          userId: 'user-warga-7',
          role: UserRole.warga,
          isSuspended: false,
        );
        expect(reactivateRes.status, AuthStatus.success);
        expect(reactivateRes.user!.role, UserRole.warga);
        expect(reactivateRes.user!.isSuspended, isFalse);
        expect(reactivateRes.user!.suspendedReason, isNull);

        authStore.dispose();
      },
    );

    test(
      'CitizenStore exposes officer workload, operator queues, and Admin pin toggle',
      () {
        final store = CitizenStore();

        expect(store.pendingAssignmentCount, store.unassignedReports.length);
        expect(
          store.awaitingVerificationCount,
          store.awaitingVerificationReports.length,
        );
        expect(
          store.activeTaskCountForOfficer(_petugasUser.id),
          greaterThan(0),
        );
        expect(store.activeTaskCountForOfficer(_petugasFreeUser.id), 0);

        final target = store.unassignedReports.first;
        final initialPin = target.isPinned;

        expect(
          store.toggleReportPinByAdmin(
            reportId: target.id,
            adminUser: _operatorUser,
          ),
          isFalse,
        );
        expect(
          store.toggleReportPinByAdmin(
            reportId: target.id,
            adminUser: _adminUser,
          ),
          isTrue,
        );
        expect(store.reportById(target.id)!.isPinned, !initialPin);
      },
    );
  });

  group('Petugas UX redesign', () {
    testWidgets(
      'OfficerTaskListTab renders summary bar tiles, chip counters, and action cues',
      (tester) async {
        final store = CitizenStore();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: OfficerTaskListTab(store: store, officer: _petugasUser),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tugas Baru'), findsOneWidget);
        expect(find.byKey(const ValueKey('officer-summary-revision')), findsOneWidget);
        expect(find.text('Dikerjakan'), findsWidgets);

        await tester.tap(find.byKey(const ValueKey('officer-summary-revision')));
        await tester.pumpAndSettle();
        final revChip = tester.widget<ChoiceChip>(
          find.widgetWithText(ChoiceChip, 'Revisi'),
        );
        expect(revChip.selected, isTrue);
      },
    );

    testWidgets(
      'OfficerTaskDetailPage displays stepper, sticky stage CTA, and location clipboard buttons',
      (tester) async {
        final store = CitizenStore();
        await tester.pumpWidget(
          MaterialApp(
            home: OfficerTaskDetailPage(
              store: store,
              reportId: 'report-1',
              officer: _petugasUser,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1. Terima'), findsOneWidget);
        expect(find.text('2. Kerjakan'), findsOneWidget);
        expect(find.text('3. Bukti'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('officer-copy-maps-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('officer-copy-address-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('officer-accept-task-button')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('officer-accept-task-button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('officer-start-work-button')),
          findsOneWidget,
        );
      },
    );
  });

  group('Operator UX redesign', () {
    testWidgets(
      'OperatorAssignmentPage orders officers by ascending active workload with pills',
      (tester) async {
        final store = CitizenStore();
        final unassignedId = store.unassignedReports.first.id;
        await tester.pumpWidget(
          MaterialApp(
            home: OperatorAssignmentPage(
              store: store,
              reportId: unassignedId,
              operatorUser: _operatorUser,
              availableOfficers: const [_petugasUser, _petugasFreeUser],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final freeFinder = find.byKey(
          ValueKey('select-officer-${_petugasFreeUser.id}'),
        );
        final busyFinder = find.byKey(
          ValueKey('select-officer-${_petugasUser.id}'),
        );
        expect(freeFinder, findsOneWidget);
        expect(busyFinder, findsOneWidget);

        expect(
          tester.getTopLeft(freeFinder).dy,
          lessThan(tester.getTopLeft(busyFinder).dy),
        );
        expect(find.text('Siap Tugas'), findsOneWidget);
        expect(find.textContaining('tugas aktif'), findsOneWidget);
      },
    );

    testWidgets(
      'OperatorVerificationPage displays sticky bottom decision dock with 3 actions',
      (tester) async {
        final store = CitizenStore();
        await tester.pumpWidget(
          MaterialApp(
            home: OperatorVerificationPage(
              store: store,
              reportId: 'report-7',
              operatorUser: _operatorUser,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('operator-verify-done-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('operator-verify-cannot-resolve-button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('operator-request-revision-button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'RoleDashboardShell Operator shows KPI strip, OperationalReportCard, focused queues, and badge counts',
      (tester) async {
        final authStore = AuthStore(hashIterations: 100);
        final reportStore = CitizenStore();
        await tester.pumpWidget(
          MaterialApp(
            home: RoleDashboardShell(
              user: _operatorUser,
              authStore: authStore,
              reportStore: reportStore,
              onLogout: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(KotaKuBottomNavBar), findsOneWidget);
        expect(find.byType(OperationalReportCard), findsWidgets);
        expect(
          find.byKey(const ValueKey('operator-kpi-assign')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('operator-kpi-verify')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('operator-kpi-moderation')),
          findsOneWidget,
        );
        expect(find.textContaining('perlu ditugaskan'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('operator-kpi-assign')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('assign-tab-unassigned')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('assign-tab-pending')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('assign-tab-pending')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Menunggu Diterima'), findsWidgets);

        await tester.tap(find.text('Verifikasi'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('verify-tab-awaiting')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('verify-tab-revision')), findsOneWidget);
        expect(find.byKey(const ValueKey('verify-tab-verified')), findsOneWidget);

        authStore.dispose();
      },
    );

    testWidgets(
      'OperatorModerationPage shows reset filter action on empty state',
      (tester) async {
        final authStore = AuthStore(hashIterations: 100);
        final reportStore = CitizenStore();
        await tester.pumpWidget(
          MaterialApp(
            home: OperatorModerationPage(
              store: reportStore,
              currentUser: _operatorUser,
              authStore: authStore,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final resolvedChip = find.byKey(const ValueKey('mod-filter-resolved'));
        await tester.ensureVisible(resolvedChip);
        await tester.pumpAndSettle();
        await tester.tap(resolvedChip);
        await tester.pumpAndSettle();

        final resetBtn = find.text('Lihat Semua');
        expect(resetBtn, findsOneWidget);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();

        expect(find.text('Lihat Semua'), findsNothing);
        authStore.dispose();
      },
    );
  });

  group('Admin UX redesign', () {
    testWidgets(
      'Admin stats drill-down, account management sheet, pin toggle, and settings navigation work end-to-end',
      (tester) async {
        final authStore = AuthStore(hashIterations: 100);
        await authStore.loginAsync(
          email: 'admin@kotaku.id',
          password: 'Admin#2026',
        );
        final reportStore = CitizenStore();

        await tester.pumpWidget(
          MaterialApp(
            home: RoleDashboardShell(
              user: _adminUser,
              authStore: authStore,
              reportStore: reportStore,
              onLogout: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final categoryTitle = find.text('Distribusi Kategori Laporan');
        await tester.scrollUntilVisible(
          categoryTitle,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(categoryTitle, findsOneWidget);
        final oversightCard = find.byKey(
          const ValueKey('admin-oversight-logs-card'),
        );
        await tester.scrollUntilVisible(
          oversightCard,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(oversightCard, findsOneWidget);

        final inProgressTile = find.byKey(const ValueKey('admin-stat-inProgress'));
        await tester.scrollUntilVisible(
          inProgressTile,
          -200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.ensureVisible(inProgressTile);
        await tester.pumpAndSettle();
        await tester.tap(inProgressTile);
        await tester.pumpAndSettle();
        expect(find.text('Status: Diproses'), findsOneWidget);

        final firstPinBtn = find.byKey(const ValueKey('admin-pin-report-1'));
        await tester.ensureVisible(firstPinBtn);
        await tester.pumpAndSettle();
        final wasPinned = reportStore.reportById('report-1')!.isPinned;
        await tester.tap(firstPinBtn);
        await tester.pumpAndSettle();
        expect(reportStore.reportById('report-1')!.isPinned, !wasPinned);

        await tester.tap(find.text('Akun'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('admin-account-search')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const ValueKey('admin-account-search')),
          'Bambang',
        );
        await tester.pumpAndSettle();
        final bambangCard = find.byKey(
          const ValueKey('admin-account-card-user-warga-7'),
        );
        expect(bambangCard, findsOneWidget);

        await tester.tap(bambangCard);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('admin-edit-role-petugas')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('admin-edit-suspend-switch')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('admin-edit-suspend-reason')),
          'Nonaktif sementara',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('admin-save-account-button')));
        await tester.pumpAndSettle();

        final updatedBambang = authStore.allUsers.firstWhere(
          (u) => u.id == 'user-warga-7',
        );
        expect(updatedBambang.role, UserRole.petugas);
        expect(updatedBambang.isSuspended, isTrue);

        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('role-settings-button')));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsPage), findsOneWidget);

        authStore.dispose();
      },
    );

    testWidgets(
      'Admin ReportDetailPage includes pin panel that toggles report pin',
      (tester) async {
        final store = CitizenStore();
        final initial = store.reportById('report-2')!.isPinned;

        await tester.pumpWidget(
          MaterialApp(
            home: ReportDetailPage(
              store: store,
              reportId: 'report-2',
              currentUser: _adminUser,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('admin-detail-panel')), findsOneWidget);
        final pinBtn = find.byKey(const ValueKey('admin-detail-pin-button'));
        await tester.ensureVisible(pinBtn);
        await tester.pumpAndSettle();
        await tester.tap(pinBtn);
        await tester.pumpAndSettle();

        expect(store.reportById('report-2')!.isPinned, !initial);
      },
    );
  });

  group('Responsive 320dp & 2.0x text scale checks', () {
    testWidgets(
      'Petugas, Operator, and Admin RoleDashboardShell views render without overflow at 320dp & 2.0x text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final authStore = AuthStore(hashIterations: 100);
        await authStore.loginAsync(
          email: 'admin@kotaku.id',
          password: 'Admin#2026',
        );
        final reportStore = CitizenStore();

        Future<void> pumpScaledShell(AppUser user) async {
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 640),
                  textScaler: TextScaler.linear(2.0),
                ),
                child: RoleDashboardShell(
                  user: user,
                  authStore: authStore,
                  reportStore: reportStore,
                  onLogout: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        await pumpScaledShell(_petugasUser);

        await pumpScaledShell(_operatorUser);
        await tester.tap(find.byKey(const ValueKey('role-center-action')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Verifikasi'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await pumpScaledShell(_adminUser);
        await tester.tap(find.text('Laporan'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Akun'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.enterText(
          find.byKey(const ValueKey('admin-account-search')),
          'Bambang',
        );
        await tester.pumpAndSettle();
        final bambangCard = find.byKey(
          const ValueKey('admin-account-card-user-warga-7'),
        );
        await tester.scrollUntilVisible(
          bambangCard,
          150,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.ensureVisible(bambangCard);
        await tester.pumpAndSettle();
        await tester.tap(bambangCard);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        authStore.dispose();
      },
    );
  });
}

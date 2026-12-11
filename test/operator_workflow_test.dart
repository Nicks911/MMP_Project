import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/app/kotaku_app.dart';
import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/models/city_report.dart';
import 'package:mmp_project/screens/operator_assignment_page.dart';
import 'package:mmp_project/screens/operator_verification_page.dart';
import 'package:mmp_project/screens/report_detail_page.dart';
import 'package:mmp_project/state/auth_store.dart';
import 'package:mmp_project/state/citizen_store.dart';

const _operatorUser = AppUser(
  id: 'user-operator-1',
  name: 'Budi Santoso',
  email: 'operator@kotaku.id',
  role: UserRole.operator,
);

const _suspendedOperator = AppUser(
  id: 'user-operator-suspended',
  name: 'Budi Nonaktif',
  email: 'op.suspended@kotaku.id',
  role: UserRole.operator,
  isSuspended: true,
);

const _petugasUser = AppUser(
  id: 'user-petugas-1',
  name: 'Dimas Wijaya',
  email: 'petugas@kotaku.id',
  role: UserRole.petugas,
);

const _suspendedPetugas = AppUser(
  id: 'user-petugas-suspended',
  name: 'Petugas Nonaktif',
  email: 'petugas.suspended@kotaku.id',
  role: UserRole.petugas,
  isSuspended: true,
);

const _wargaUser = AppUser(
  id: 'user-warga-1',
  name: 'Rina Pratama',
  email: 'warga@kotaku.id',
  role: UserRole.warga,
);

Future<void> _loginOperator(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey('login-email-input')),
    'operator@kotaku.id',
  );
  await tester.enterText(
    find.byKey(const ValueKey('login-password-input')),
    'Operator#2026',
  );
  final submit = find.byKey(const ValueKey('login-submit-button'));
  await tester.ensureVisible(submit);
  await tester.tap(submit);
  await tester.pumpAndSettle();
}

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    finder,
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('CitizenStore Operator assignment & verification workflow', () {
    test('enforces role and active-status guards on assignment', () {
      final store = CitizenStore();

      // Non-operator (Warga or Petugas) cannot assign.
      expect(
        store.assignReportToOfficer(
          reportId: 'report-2',
          operatorUser: _wargaUser,
          officer: _petugasUser,
          priority: AssignmentPriority.high,
          instruction: 'Bersihkan area taman.',
        ),
        isFalse,
      );
      expect(
        store.assignReportToOfficer(
          reportId: 'report-2',
          operatorUser: _petugasUser,
          officer: _petugasUser,
          priority: AssignmentPriority.high,
          instruction: 'Bersihkan area taman.',
        ),
        isFalse,
      );

      // Suspended operator cannot assign.
      expect(
        store.assignReportToOfficer(
          reportId: 'report-2',
          operatorUser: _suspendedOperator,
          officer: _petugasUser,
          priority: AssignmentPriority.high,
          instruction: 'Bersihkan area taman.',
        ),
        isFalse,
      );

      // Cannot assign to a suspended Petugas or non-Petugas.
      expect(
        store.assignReportToOfficer(
          reportId: 'report-2',
          operatorUser: _operatorUser,
          officer: _suspendedPetugas,
          priority: AssignmentPriority.high,
          instruction: 'Bersihkan area taman.',
        ),
        isFalse,
      );
      expect(
        store.assignReportToOfficer(
          reportId: 'report-2',
          operatorUser: _operatorUser,
          officer: _wargaUser,
          priority: AssignmentPriority.high,
          instruction: 'Bersihkan area taman.',
        ),
        isFalse,
      );

      // Empty instruction rejected.
      expect(
        store.assignReportToOfficer(
          reportId: 'report-2',
          operatorUser: _operatorUser,
          officer: _petugasUser,
          priority: AssignmentPriority.high,
          instruction: '   ',
        ),
        isFalse,
      );

      expect(store.reportById('report-2')!.status, ReportStatus.reported);
      expect(store.reportById('report-2')!.assignment, isNull);
    });

    test(
      'assigning changes public status to Diproses and supports full loop: '
      'assign -> work -> revision -> resubmit -> verify Selesai',
      () {
        final store = CitizenStore();

        // 1. Operator assigns report-2 -> status automatically becomes Diproses.
        final assigned = store.assignReportToOfficer(
          reportId: 'report-2',
          operatorUser: _operatorUser,
          officer: _petugasUser,
          priority: AssignmentPriority.high,
          instruction: 'Angkut tumpukan sampah di Taman Cempaka.',
        );
        expect(assigned, isTrue);

        final afterAssign = store.reportById('report-2')!;
        expect(afterAssign.status, ReportStatus.inProgress);
        expect(
          afterAssign.assignment?.status,
          AssignmentStatus.pendingAcceptance,
        );
        expect(afterAssign.assignment?.officerId, _petugasUser.id);
        expect(afterAssign.assignment?.assignedByName, _operatorUser.name);

        // 2. Petugas accepts, starts, and submits evidence.
        expect(
          store.acceptAssignment('report-2', officerId: _petugasUser.id),
          isTrue,
        );
        expect(
          store.startAssignmentWork('report-2', officerId: _petugasUser.id),
          isTrue,
        );
        expect(
          store.submitAssignmentReport(
            reportId: 'report-2',
            officerId: _petugasUser.id,
            outcome: OfficerWorkOutcome.resolved,
            officerNote: 'Sampah sudah diangkut.',
            evidencePhotoPaths: const ['/tmp/proof1.jpg'],
          ),
          isTrue,
        );
        expect(
          store.reportById('report-2')!.assignment?.status,
          AssignmentStatus.awaitingVerification,
        );

        // 3. Operator requests revision -> status stays Diproses.
        expect(
          store.requestAssignmentRevision(
            reportId: 'report-2',
            operatorUser: _operatorUser,
            revisionNote: '   ',
          ),
          isFalse,
        );
        expect(
          store.requestAssignmentRevision(
            reportId: 'report-2',
            operatorUser: _operatorUser,
            revisionNote: 'Foto area sekitar bangku taman masih perlu difoto.',
          ),
          isTrue,
        );
        final afterRevision = store.reportById('report-2')!;
        expect(afterRevision.status, ReportStatus.inProgress);
        expect(
          afterRevision.assignment?.status,
          AssignmentStatus.needsRevision,
        );
        expect(
          afterRevision.assignment?.revisionNote,
          'Foto area sekitar bangku taman masih perlu difoto.',
        );

        // 4. Petugas resubmits, then Operator approves Selesai.
        expect(
          store.submitAssignmentReport(
            reportId: 'report-2',
            officerId: _petugasUser.id,
            outcome: OfficerWorkOutcome.resolved,
            officerNote: 'Foto ulang area bangku taman sudah bersih.',
            evidencePhotoPaths: const ['/tmp/proof2.jpg'],
          ),
          isTrue,
        );
        expect(
          store.verifyAssignment(
            reportId: 'report-2',
            operatorUser: _operatorUser,
            finalStatus: ReportStatus.done,
          ),
          isTrue,
        );
        final afterVerify = store.reportById('report-2')!;
        expect(afterVerify.status, ReportStatus.done);
        expect(afterVerify.assignment?.status, AssignmentStatus.verified);
      },
    );

    test('Operator can finalize constrained report as Tidak Dapat Diselesaikan', () {
      final store = CitizenStore();

      expect(
        store.assignReportToOfficer(
          reportId: 'report-3',
          operatorUser: _operatorUser,
          officer: _petugasUser,
          priority: AssignmentPriority.high,
          instruction: 'Periksa genangan di Jl. Anggrek.',
        ),
        isTrue,
      );
      expect(
        store.acceptAssignment('report-3', officerId: _petugasUser.id),
        isTrue,
      );
      expect(
        store.startAssignmentWork('report-3', officerId: _petugasUser.id),
        isTrue,
      );
      expect(
        store.submitAssignmentReport(
          reportId: 'report-3',
          officerId: _petugasUser.id,
          outcome: OfficerWorkOutcome.constrained,
          officerNote: 'Saluran tertutup proyek utilitas berizin.',
          evidencePhotoPaths: const ['/tmp/obstacle.jpg'],
        ),
        isTrue,
      );

      expect(
        store.verifyAssignment(
          reportId: 'report-3',
          operatorUser: _operatorUser,
          finalStatus: ReportStatus.cannotResolve,
        ),
        isTrue,
      );

      final updated = store.reportById('report-3')!;
      expect(updated.status, ReportStatus.cannotResolve);
      expect(updated.assignment?.status, AssignmentStatus.verified);
    });
  });

  group('Operator UI screens & ReportDetailPage panel', () {
    testWidgets(
      'Operator sees action panel in ReportDetailPage and assigns report-2 to Petugas',
      (tester) async {
        final authStore = AuthStore(hashIterations: 100);
        await tester.pumpWidget(KotaKuApp(authStore: authStore));
        await tester.pumpAndSettle();

        await _loginOperator(tester);

        // Open unassigned report ("Sampah menumpuk di taman kota").
        final targetCard = find.text('Sampah menumpuk di taman kota');
        await tester.scrollUntilVisible(
          targetCard,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(targetCard);
        await tester.pumpAndSettle();

        expect(find.byType(ReportDetailPage), findsOneWidget);
        expect(
          find.byKey(const ValueKey('operator-detail-panel')),
          findsOneWidget,
        );

        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('operator-open-assign-button')),
        );

        expect(find.byType(OperatorAssignmentPage), findsOneWidget);
        expect(find.text('Taman Cempaka, Bandung'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('priority-high')));
        await tester.enterText(
          find.byKey(const ValueKey('operator-instruction-input')),
          'Segera bersihkan sampah di sekitar taman.',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('operator-assign-submit-button')),
        );

        // Back on ReportDetailPage, public status is now Diproses.
        expect(find.byType(ReportDetailPage), findsOneWidget);
        expect(find.text('Diproses'), findsAtLeastNWidgets(1));
        expect(find.text('Petugas: Dimas Wijaya'), findsOneWidget);

        authStore.dispose();
      },
    );

    testWidgets(
      'Operator opens OperatorVerificationPage to request revision and approve Selesai',
      (tester) async {
        final store = CitizenStore();
        // Prepare report-1 into awaitingVerification state.
        expect(
          store.acceptAssignment('report-1', officerId: _petugasUser.id),
          isTrue,
        );
        expect(
          store.startAssignmentWork('report-1', officerId: _petugasUser.id),
          isTrue,
        );
        expect(
          store.submitAssignmentReport(
            reportId: 'report-1',
            officerId: _petugasUser.id,
            outcome: OfficerWorkOutcome.resolved,
            officerNote: 'Lubang sudah ditambal aspal.',
            evidencePhotoPaths: const ['/tmp/aspal.jpg'],
          ),
          isTrue,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ReportDetailPage(
              store: store,
              reportId: 'report-1',
              currentUser: _operatorUser,
              availableOfficers: const [_petugasUser],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open OperatorVerificationPage from Panel Operator.
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('operator-open-verification-button')),
        );
        expect(find.byType(OperatorVerificationPage), findsOneWidget);
        expect(find.text('Lubang sudah ditambal aspal.'), findsOneWidget);

        // Request revision -> stays Diproses, assignment becomes Perlu Revisi.
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('operator-request-revision-button')),
        );
        await tester.enterText(
          find.byKey(const ValueKey('operator-revision-note-input')),
          'Mohon tambahkan foto tampak samping.',
        );
        await tester.tap(
          find.byKey(const ValueKey('operator-revision-confirm-button')),
        );
        await tester.pumpAndSettle();

        expect(store.reportById('report-1')!.status, ReportStatus.inProgress);
        expect(
          store.reportById('report-1')!.assignment?.status,
          AssignmentStatus.needsRevision,
        );

        // Petugas resubmits, then Operator approves Selesai.
        expect(
          store.submitAssignmentReport(
            reportId: 'report-1',
            officerId: _petugasUser.id,
            outcome: OfficerWorkOutcome.resolved,
            officerNote: 'Foto tampak samping telah dilampirkan.',
            evidencePhotoPaths: const ['/tmp/aspal_2.jpg'],
          ),
          isTrue,
        );
        await tester.pumpAndSettle();

        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('operator-open-verification-button')),
        );
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('operator-verify-done-button')),
        );
        await tester.tap(
          find.byKey(const ValueKey('operator-verify-confirm-dialog-button')),
        );
        await tester.pumpAndSettle();

        expect(store.reportById('report-1')!.status, ReportStatus.done);
        expect(
          store.reportById('report-1')!.assignment?.status,
          AssignmentStatus.verified,
        );
      },
    );

    testWidgets('non-operator users do not see Panel Operator on ReportDetailPage', (
      tester,
    ) async {
      final store = CitizenStore();
      await tester.pumpWidget(
        MaterialApp(
          home: ReportDetailPage(
            store: store,
            reportId: 'report-2',
            currentUser: _wargaUser,
            availableOfficers: const [_petugasUser],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('operator-detail-panel')),
        findsNothing,
      );
    });

    testWidgets(
      'OperatorAssignmentPage and OperatorVerificationPage render without overflow at 320dp & 2.0x text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = CitizenStore();
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: OperatorAssignmentPage(
                store: store,
                reportId: 'report-2',
                operatorUser: _operatorUser,
                availableOfficers: const [_petugasUser],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(
          store.acceptAssignment('report-1', officerId: _petugasUser.id),
          isTrue,
        );
        expect(
          store.startAssignmentWork('report-1', officerId: _petugasUser.id),
          isTrue,
        );
        expect(
          store.submitAssignmentReport(
            reportId: 'report-1',
            officerId: _petugasUser.id,
            outcome: OfficerWorkOutcome.resolved,
            officerNote: 'Sudah ditambal rapi.',
            evidencePhotoPaths: const ['/tmp/proof.jpg'],
          ),
          isTrue,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: OperatorVerificationPage(
                store: store,
                reportId: 'report-1',
                operatorUser: _operatorUser,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'Demo mode preserves Operator assignments and Petugas submissions across role switches',
      () {
        final store = CitizenStore();
        store.syncSession(
          userId: _operatorUser.id,
          userName: _operatorUser.name,
          firebaseSession: false,
        );

        expect(
          store.assignReportToOfficer(
            reportId: 'report-2',
            operatorUser: _operatorUser,
            officer: _petugasUser,
            priority: AssignmentPriority.high,
            instruction: 'Angkut tumpukan sampah hari ini.',
          ),
          isTrue,
        );

        // Logout -> Petugas login must keep the assignment intact.
        store.syncSession(
          userId: '',
          userName: 'Rina Pratama',
          firebaseSession: false,
        );
        store.syncSession(
          userId: _petugasUser.id,
          userName: _petugasUser.name,
          firebaseSession: false,
        );
        expect(store.reportById('report-2')!.status, ReportStatus.inProgress);
        expect(
          store.reportById('report-2')!.assignment?.officerId,
          _petugasUser.id,
        );

        expect(
          store.acceptAssignment('report-2', officerId: _petugasUser.id),
          isTrue,
        );
        expect(
          store.startAssignmentWork('report-2', officerId: _petugasUser.id),
          isTrue,
        );
        expect(
          store.submitAssignmentReport(
            reportId: 'report-2',
            officerId: _petugasUser.id,
            outcome: OfficerWorkOutcome.resolved,
            officerNote: 'Taman sudah bersih.',
            evidencePhotoPaths: const ['/tmp/clean.jpg'],
          ),
          isTrue,
        );

        // Logout -> Operator login must still see awaitingVerification.
        store.syncSession(
          userId: '',
          userName: 'Rina Pratama',
          firebaseSession: false,
        );
        store.syncSession(
          userId: _operatorUser.id,
          userName: _operatorUser.name,
          firebaseSession: false,
        );
        expect(
          store.reportById('report-2')!.assignment?.status,
          AssignmentStatus.awaitingVerification,
        );
      },
    );

    testWidgets(
      'Operator Verifikasi tab shows ready report-7 with direct verify button',
      (tester) async {
        final authStore = AuthStore(hashIterations: 100);
        await tester.pumpWidget(KotaKuApp(authStore: authStore));
        await tester.pumpAndSettle();

        await _loginOperator(tester);

        await tester.tap(find.text('Verifikasi'));
        await tester.pumpAndSettle();

        final verifyQuickBtn = find.byKey(const ValueKey('queue-verify-report-7'));
        await _scrollAndTap(tester, verifyQuickBtn);

        expect(find.byType(OperatorVerificationPage), findsOneWidget);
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

        authStore.dispose();
      },
    );
  });
}

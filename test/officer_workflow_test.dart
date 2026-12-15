import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'package:mmp_project/app/kotaku_app.dart';
import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/models/city_report.dart';
import 'package:mmp_project/screens/officer_submission_log_page.dart';
import 'package:mmp_project/screens/officer_task_detail_page.dart';
import 'package:mmp_project/screens/officer_tasks_tab.dart';
import 'package:mmp_project/state/auth_store.dart';
import 'package:mmp_project/state/citizen_store.dart';

const _petugasUser = AppUser(
  id: 'user-petugas-1',
  name: 'Dimas Wijaya',
  email: 'petugas@kotaku.id',
  role: UserRole.petugas,
);

Future<void> _loginPetugas(WidgetTester tester) async {
  final guestLogin = find.byKey(const ValueKey('guest-login-button'));
  if (guestLogin.evaluate().isNotEmpty) {
    await tester.tap(guestLogin);
    await tester.pumpAndSettle();
  }
  await tester.enterText(
    find.byKey(const ValueKey('login-email-input')),
    'petugas@kotaku.id',
  );
  await tester.enterText(
    find.byKey(const ValueKey('login-password-input')),
    'Petugas#2026',
  );
  final submit = find.byKey(const ValueKey('login-submit-button'));
  await tester.ensureVisible(submit);
  await tester.tap(submit);
  await tester.pumpAndSettle();
}

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  // Let any active SnackBar finish and dismiss so it does not cover bottom controls.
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
  group('CitizenStore Petugas workflow', () {
    test(
      'staged transitions update internal status without mutating public ReportStatus',
      () {
        final store = CitizenStore();
        final initial = store.reportById('report-1')!;
        expect(initial.status, ReportStatus.inProgress);
        expect(
          initial.assignment?.status,
          AssignmentStatus.pendingAcceptance,
        );

        // Wrong officer cannot accept.
        expect(
          store.acceptAssignment('report-1', officerId: 'other-officer'),
          isFalse,
        );

        // Cannot start work or submit before accepting.
        expect(
          store.startAssignmentWork('report-1', officerId: _petugasUser.id),
          isFalse,
        );
        expect(
          store.submitAssignmentReport(
            reportId: 'report-1',
            officerId: _petugasUser.id,
            outcome: OfficerWorkOutcome.resolved,
            officerNote: 'Sudah selesai diperbaiki.',
            evidencePhotoPaths: const ['/tmp/proof.jpg'],
          ),
          isFalse,
        );

        // Stage 1: Accept assignment.
        expect(
          store.acceptAssignment('report-1', officerId: _petugasUser.id),
          isTrue,
        );
        final afterAccept = store.reportById('report-1')!;
        expect(afterAccept.assignment?.status, AssignmentStatus.accepted);
        expect(afterAccept.assignment?.acceptedAt, isNotNull);
        expect(afterAccept.status, ReportStatus.inProgress);

        // Stage 2: Start work.
        expect(
          store.startAssignmentWork('report-1', officerId: _petugasUser.id),
          isTrue,
        );
        final afterStart = store.reportById('report-1')!;
        expect(afterStart.assignment?.status, AssignmentStatus.inProgress);
        expect(afterStart.assignment?.startedAt, isNotNull);
        expect(afterStart.status, ReportStatus.inProgress);

        // Stage 3 validation: requires non-empty note and at least 1 photo.
        expect(
          store.submitAssignmentReport(
            reportId: 'report-1',
            officerId: _petugasUser.id,
            outcome: OfficerWorkOutcome.resolved,
            officerNote: '   ',
            evidencePhotoPaths: const ['/tmp/proof.jpg'],
          ),
          isFalse,
        );
        expect(
          store.submitAssignmentReport(
            reportId: 'report-1',
            officerId: _petugasUser.id,
            outcome: OfficerWorkOutcome.resolved,
            officerNote: 'Penambalan sementara selesai dilakukan.',
            evidencePhotoPaths: const [],
          ),
          isFalse,
        );

        // Stage 3: Submit evidence + note to Operator.
        expect(
          store.submitAssignmentReport(
            reportId: 'report-1',
            officerId: _petugasUser.id,
            outcome: OfficerWorkOutcome.constrained,
            officerNote: 'Kendala utilitas PDAM di bawah aspal.',
            evidencePhotoPaths: const ['/tmp/proof-1.jpg', '/tmp/proof-2.jpg'],
          ),
          isTrue,
        );
        final afterSubmit = store.reportById('report-1')!;
        expect(
          afterSubmit.assignment?.status,
          AssignmentStatus.awaitingVerification,
        );
        expect(
          afterSubmit.assignment?.outcome,
          OfficerWorkOutcome.constrained,
        );
        expect(
          afterSubmit.assignment?.officerNote,
          'Kendala utilitas PDAM di bawah aspal.',
        );
        expect(
          afterSubmit.assignment?.evidencePhotoPaths,
          ['/tmp/proof-1.jpg', '/tmp/proof-2.jpg'],
        );
        expect(afterSubmit.assignment?.submittedAt, isNotNull);
        // Hard constraint: public ReportStatus remains untouched by Petugas.
        expect(afterSubmit.status, ReportStatus.inProgress);
      },
    );

    test(
      'needsRevision task can be resubmitted and activeTasks prioritizes needsRevision',
      () {
        final store = CitizenStore();
        final active = store.activeTasksForOfficer(_petugasUser.id);
        expect(active, isNotEmpty);
        expect(active.first.id, 'report-6');
        expect(active.first.assignment?.status, AssignmentStatus.needsRevision);
        expect(
          active.any((r) => r.assignment?.status == AssignmentStatus.verified),
          isFalse,
        );

        expect(
          store.submitAssignmentReport(
            reportId: 'report-6',
            officerId: _petugasUser.id,
            outcome: OfficerWorkOutcome.resolved,
            officerNote:
                'Foto jarak dekat aliran gorong-gorong sudah dilampirkan.',
            evidencePhotoPaths: const ['/tmp/closeup.jpg'],
          ),
          isTrue,
        );
        final updated = store.reportById('report-6')!;
        expect(
          updated.assignment?.status,
          AssignmentStatus.awaitingVerification,
        );
        expect(updated.status, ReportStatus.inProgress);

        final history = store.historyTasksForOfficer(_petugasUser.id);
        expect(history.any((r) => r.id == 'report-6'), isTrue);
        expect(history.any((r) => r.id == 'report-4'), isTrue);
        expect(history.any((r) => r.id == 'report-5'), isTrue);
      },
    );
  });

  group('Petugas UI workflow', () {
    testWidgets(
      'Petugas logs in, filters active tasks, and sees Menunggu & Revisi cards',
      (tester) async {
        final authStore = AuthStore(hashIterations: 100);
        await tester.pumpWidget(KotaKuApp(authStore: authStore));
        await tester.pumpAndSettle();

        await _loginPetugas(tester);

        expect(find.byType(OfficerTaskListTab), findsOneWidget);
        expect(find.text('Tugas Saya'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('officer-task-card-report-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('officer-task-card-report-6')),
          findsOneWidget,
        );

        // Filter by Revisi chip.
        await tester.tap(find.widgetWithText(ChoiceChip, 'Revisi'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('officer-task-card-report-6')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('officer-task-card-report-1')),
          findsNothing,
        );

        // Reset to Semua.
        await tester.tap(find.widgetWithText(ChoiceChip, 'Semua'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('officer-task-card-report-1')),
          findsOneWidget,
        );

        authStore.dispose();
      },
    );

    testWidgets(
      'OfficerTaskDetailPage walks through Accept -> Start -> Upload Evidence -> Submit without changing public status',
      (tester) async {
        final store = CitizenStore();

        await tester.pumpWidget(
          MaterialApp(
            home: OfficerTaskDetailPage(
              store: store,
              reportId: 'report-1',
              officer: _petugasUser,
              pickImageOverride: (_) async => '/mock/evidence_photo.jpg',
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Public status is Diproses and notice is visible.
        expect(find.text('Menunggu Diterima'), findsOneWidget);
        expect(find.text('Diproses'), findsOneWidget);

        // Stage 1: Accept assignment.
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('officer-accept-task-button')),
        );
        expect(find.text('Diterima'), findsOneWidget);

        // Stage 2: Start field work.
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('officer-start-work-button')),
        );
        expect(find.text('Dalam Pengerjaan'), findsOneWidget);

        // Stage 3: Select "Kendala Lapangan", add photo, enter reason, submit.
        await _scrollAndTap(tester, find.text('Kendala Lapangan'));
        expect(find.text('Alasan Kendala di Lapangan'), findsOneWidget);

        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('officer-add-photo-button')),
        );

        await tester.tap(find.byKey(const ValueKey('officer-photo-camera')));
        await tester.pumpAndSettle();
        expect(find.text('Foto Bukti Lapangan (1)'), findsOneWidget);

        final noteInput = find.byKey(const ValueKey('officer-note-input'));
        await tester.scrollUntilVisible(
          noteInput,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(noteInput);
        await tester.enterText(
          noteInput,
          'Akses perbaikan terhambat pipa air utama bocor.',
        );
        await tester.pumpAndSettle();

        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('officer-submit-report-button')),
        );

        // Submission log page opens automatically with all reported fields.
        expect(find.byType(OfficerSubmissionLogPage), findsOneWidget);
        expect(find.text('Detail Log Pengiriman'), findsOneWidget);
        expect(find.text('Menunggu Verifikasi'), findsAtLeastNWidgets(1));
        expect(find.text('Laporan Hasil Terkirim'), findsOneWidget);
        expect(find.text('Nama Laporan'), findsOneWidget);
        expect(find.text('Jalan berlubang di dekat taman'), findsOneWidget);
        expect(find.text('Jalan Laporan'), findsOneWidget);
        expect(find.text('Jl. Merdeka, Bandung'), findsOneWidget);
        expect(find.text('Nama Petugas'), findsOneWidget);
        expect(find.text('Dimas Wijaya'), findsOneWidget);
        expect(find.text('Tanggal & Waktu Pengiriman'), findsOneWidget);
        expect(find.text('Hasil Penanganan'), findsOneWidget);
        expect(find.text('Kendala di Lapangan'), findsOneWidget);
        expect(find.text('Catatan Penanganan'), findsOneWidget);
        expect(
          find.text('Akses perbaikan terhambat pipa air utama bocor.'),
          findsOneWidget,
        );
        expect(find.text('Bukti Penanganan (1 foto)'), findsOneWidget);

        // Return to task detail; inline log card and button remain available.
        await _scrollAndTap(
          tester,
          find.byKey(const ValueKey('officer-log-done-button')),
        );
        expect(find.byType(OfficerSubmissionLogPage), findsNothing);
        expect(
          find.byKey(const ValueKey('officer-submission-log-card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('officer-open-log-button')),
          findsOneWidget,
        );

        expect(
          store.reportById('report-1')?.status,
          ReportStatus.inProgress,
        );
        expect(
          store.reportById('report-1')?.assignment?.status,
          AssignmentStatus.awaitingVerification,
        );
      },
    );

    testWidgets(
      'OfficerTaskDetailPage renders without overflow on 320dp width',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = CitizenStore();
        store.acceptAssignment('report-1', officerId: _petugasUser.id);
        store.startAssignmentWork('report-1', officerId: _petugasUser.id);

        await tester.pumpWidget(
          MaterialApp(
            home: OfficerTaskDetailPage(
              store: store,
              reportId: 'report-1',
              officer: _petugasUser,
              pickImageOverride: (ImageSource source) async => '/mock/img.jpg',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Petugas can switch to Riwayat Tugas tab and inspect verified/revisi tasks',
      (tester) async {
        final authStore = AuthStore(hashIterations: 100);
        await tester.pumpWidget(KotaKuApp(authStore: authStore));
        await tester.pumpAndSettle();

        await _loginPetugas(tester);

        await tester.tap(find.text('Riwayat'));
        await tester.pumpAndSettle();

        expect(find.byType(OfficerTaskHistoryTab), findsOneWidget);
        expect(find.text('Riwayat Tugas'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('officer-task-card-report-4')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('officer-task-card-report-5')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('officer-task-card-report-6')),
          findsOneWidget,
        );

        authStore.dispose();
      },
    );
  });
}

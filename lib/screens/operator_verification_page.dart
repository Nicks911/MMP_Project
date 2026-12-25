import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/citizen_store.dart';
import '../widgets/before_after_slider.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/platform_image.dart';
import '../widgets/report_status_style.dart';

/// Operator Verification screen (`/operator/verification/:id`, Spec Section 4 #16):
/// Operator inspects Petugas identity, timestamps, outcome, evidence photos,
/// and field notes, then either:
/// - Approves as `Selesai` ([ReportStatus.done])
/// - Approves as `Tidak Dapat Diselesaikan` ([ReportStatus.cannotResolve])
/// - Requests revision (`Perlu Revisi`) with a required note while keeping
///   public [ReportStatus] at `Diproses`.
class OperatorVerificationPage extends StatefulWidget {
  const OperatorVerificationPage({
    super.key,
    required this.store,
    required this.reportId,
    required this.operatorUser,
  });

  final CitizenStore store;
  final String reportId;
  final AppUser operatorUser;

  @override
  State<OperatorVerificationPage> createState() =>
      _OperatorVerificationPageState();
}

class _OperatorVerificationPageState extends State<OperatorVerificationPage> {
  Future<void> _approveFinalStatus(
    CityReport report,
    ReportStatus finalStatus,
  ) async {
    final verificationNote = await showDialog<String>(
      context: context,
      builder: (_) => _ApproveVerificationDialog(
        reportTitle: report.title,
        finalStatus: finalStatus,
      ),
    );

    if (verificationNote == null || !mounted) return;

    final ok = widget.store.verifyAssignment(
      reportId: report.id,
      operatorUser: widget.operatorUser,
      finalStatus: finalStatus,
      verificationNote: verificationNote,
    );

    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Verifikasi gagal. Status tugas sudah berubah.'),
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(true);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Laporan diverifikasi (${finalStatus.label}) dan diteruskan ke Admin.',
        ),
      ),
    );
  }

  Future<void> _openRevisionDialog(CityReport report) async {
    final revisionNote = await showDialog<String>(
      context: context,
      builder: (_) => const _RevisionNoteDialog(),
    );

    if (revisionNote == null || !mounted) return;

    final ok = widget.store.requestAssignmentRevision(
      reportId: report.id,
      operatorUser: widget.operatorUser,
      revisionNote: revisionNote,
    );

    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Permintaan revisi gagal dikirim.'),
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(true);
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Tugas dikembalikan ke Petugas (Perlu Revisi). Status publik tetap Diproses.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);

    if (widget.operatorUser.role != UserRole.operator ||
        widget.operatorUser.isSuspended) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verifikasi Bukti Lapangan')),
        body: const EmptyStateView(
          icon: Icons.lock_outline_rounded,
          title: 'Akses Ditolak',
          message:
              'Halaman verifikasi hanya tersedia untuk akun Operator aktif.',
        ),
      );
    }

    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final report = widget.store.reportById(widget.reportId);
        final assignment = report?.assignment;
        if (report == null || assignment == null || report.isDeleted) {
          return Scaffold(
            appBar: AppBar(title: const Text('Verifikasi Bukti Lapangan')),
            body: const EmptyStateView(
              icon: Icons.fact_check_outlined,
              title: 'Data penugasan tidak ditemukan',
              message:
                  'Laporan ini belum memiliki bukti penanganan dari Petugas.',
            ),
          );
        }

        final isAwaiting =
            assignment.status == AssignmentStatus.awaitingVerification;
        final canShowBeforeAfter =
            report.photoPath != null &&
            report.photoPath!.isNotEmpty &&
            assignment.evidencePhotoPaths.isNotEmpty;

        final summaryHeaderCard = Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    AssignmentStatusBadge(status: assignment.status),
                    StatusBadge(status: report.status),
                    AssignmentPriorityBadge(priority: assignment.priority),
                    CategoryBadge(category: report.category),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  report.title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: c.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        report.address,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        return Scaffold(
          appBar: AppBar(title: const Text('Verifikasi Bukti Lapangan')),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 900;
                final horizontalPad = constraints.maxWidth >= 840 ? 24.0 : 16.0;
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    16,
                    horizontalPad,
                    28,
                  ),
                  child: Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1100),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          summaryHeaderCard,
                          const SizedBox(height: 12),
                          if (isWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (canShowBeforeAfter) ...[
                                        Card(
                                          clipBehavior: Clip.antiAlias,
                                          child: BeforeAfterSlider(
                                            beforePath: report.photoPath!,
                                            afterPath: assignment
                                                .evidencePhotoPaths
                                                .first,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                      ],
                                      _EvidenceGalleryCard(
                                        evidencePaths:
                                            assignment.evidencePhotoPaths,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  flex: 5,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _OfficerIdentityAndNotesCard(
                                        assignment: assignment,
                                      ),
                                      if (assignment
                                          .revisionNote
                                          .isNotEmpty) ...[
                                        const SizedBox(height: 12),
                                        _RevisionHistoryCard(
                                          note: assignment.revisionNote,
                                        ),
                                      ],
                                      if (!isAwaiting) ...[
                                        const SizedBox(height: 12),
                                        _NonAwaitingNoticeCard(
                                          assignment: assignment,
                                          report: report,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            if (canShowBeforeAfter) ...[
                              BeforeAfterSlider(
                                beforePath: report.photoPath!,
                                afterPath: assignment.evidencePhotoPaths.first,
                              ),
                              const SizedBox(height: 12),
                            ],
                            _EvidenceGalleryCard(
                              evidencePaths: assignment.evidencePhotoPaths,
                            ),
                            const SizedBox(height: 12),
                            _OfficerIdentityAndNotesCard(
                              assignment: assignment,
                            ),
                            if (assignment.revisionNote.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              _RevisionHistoryCard(
                                note: assignment.revisionNote,
                              ),
                            ],
                            if (!isAwaiting) ...[
                              const SizedBox(height: 12),
                              _NonAwaitingNoticeCard(
                                assignment: assignment,
                                report: report,
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          bottomNavigationBar: isAwaiting
              ? _VerificationBottomDock(
                  outcome: assignment.outcome,
                  onApproveDone: () =>
                      _approveFinalStatus(report, ReportStatus.done),
                  onApproveCannotResolve: () => _approveFinalStatus(
                    report,
                    ReportStatus.cannotResolve,
                  ),
                  onRequestRevision: () => _openRevisionDialog(report),
                )
              : null,
        );
      },
    );
  }
}

class _OfficerIdentityAndNotesCard extends StatelessWidget {
  const _OfficerIdentityAndNotesCard({required this.assignment});

  final OfficerAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Identitas & Laporan Petugas',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            _DetailRow(
              icon: Icons.engineering_outlined,
              label: 'Petugas Lapangan',
              value: assignment.officerName,
            ),
            const SizedBox(height: 8),
            _DetailRow(
              icon: Icons.assignment_ind_outlined,
              label: 'Ditugaskan Oleh',
              value:
                  '${assignment.assignedByName} · ${formatReportDateTime(assignment.assignedAt)}',
            ),
            if (assignment.submittedAt != null) ...[
              const SizedBox(height: 8),
              _DetailRow(
                icon: Icons.schedule_rounded,
                label: 'Waktu Kirim Bukti',
                value: formatReportDateTime(assignment.submittedAt!),
              ),
            ],
            if (assignment.outcome != null) ...[
              const SizedBox(height: 8),
              _DetailRow(
                icon: Icons.fact_check_outlined,
                label: 'Klaim Hasil Petugas',
                value: assignment.outcome!.label,
              ),
            ],
            const SizedBox(height: 10),
            Divider(height: 1, color: c.border),
            const SizedBox(height: 10),
            Text(
              'Instruksi Awal Operator',
              style: TextStyle(
                color: c.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              assignment.operatorInstruction.isEmpty
                  ? '-'
                  : assignment.operatorInstruction,
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              assignment.outcome == OfficerWorkOutcome.constrained
                  ? 'Alasan Kendala Lapangan'
                  : 'Catatan Penanganan Petugas',
              style: TextStyle(
                color: c.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              assignment.officerNote.isEmpty
                  ? 'Belum ada catatan dari Petugas.'
                  : assignment.officerNote,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 14,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EvidenceGalleryCard extends StatelessWidget {
  const _EvidenceGalleryCard({required this.evidencePaths});

  final List<String> evidencePaths;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Foto Bukti Lapangan (${evidencePaths.length})',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            if (evidencePaths.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.surfaceSubtle,
                  borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
                ),
                child: Text(
                  'Belum ada foto bukti terlampir.',
                  style: TextStyle(color: c.textMuted, fontSize: 13),
                ),
              )
            else
              SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: evidencePaths.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final path = evidencePaths[index];
                    return InkWell(
                      onTap: () => _openPreview(context, path, index + 1),
                      borderRadius: BorderRadius.circular(
                        KotaKuLayout.radiusChip,
                      ),
                      child: Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          color: c.surfaceSubtle,
                          borderRadius: BorderRadius.circular(
                            KotaKuLayout.radiusChip,
                          ),
                          border: Border.all(color: c.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: PlatformImage(
                          path: path,
                          fit: BoxFit.cover,
                          cacheWidth: 336,
                          errorBuilder: (_, _, _) => Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.photo_outlined,
                                  color: c.primary,
                                  size: 24,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Bukti ${index + 1}',
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openPreview(BuildContext context, String path, int number) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              automaticallyImplyLeading: false,
              title: Text('Bukti Penanganan #$number'),
              actions: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            AspectRatio(
              aspectRatio: 4 / 3,
              child: PlatformImage(
                path: path,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Center(
                  child: Icon(Icons.broken_image_outlined, size: 48),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RevisionHistoryCard extends StatelessWidget {
  const _RevisionHistoryCard({required this.note});

  final String note;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.dangerSoft,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
        border: Border.all(color: c.danger.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.history_edu_rounded, color: c.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Catatan Revisi Sebelumnya',
                  style: TextStyle(
                    color: c.danger,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  note,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VerificationBottomDock extends StatelessWidget {
  const _VerificationBottomDock({
    required this.outcome,
    required this.onApproveDone,
    required this.onApproveCannotResolve,
    required this.onRequestRevision,
  });

  final OfficerWorkOutcome? outcome;
  final VoidCallback onApproveDone;
  final VoidCallback onApproveCannotResolve;
  final VoidCallback onRequestRevision;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final constrainedSuggested = outcome == OfficerWorkOutcome.constrained;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.44;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;
            final horizontalPad = constraints.maxWidth >= 840 ? 24.0 : 16.0;
            final headerLabel = Text(
              constrainedSuggested
                  ? 'Petugas melapor kendala. Tetapkan status akhir:'
                  : 'Keputusan Verifikasi Operator',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: constrainedSuggested ? c.warningFg : c.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            );
            final approveDoneBtn = FilledButton.icon(
              key: const ValueKey('operator-verify-done-button'),
              onPressed: onApproveDone,
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: const Text('Setujui: Selesai'),
            );
            final cannotResolveBtn = OutlinedButton.icon(
              key: const ValueKey('operator-verify-cannot-resolve-button'),
              onPressed: onApproveCannotResolve,
              icon: const Icon(Icons.block_rounded, size: 16),
              label: const Text('Tidak Selesai'),
            );
            final revisionBtn = OutlinedButton.icon(
              key: const ValueKey('operator-request-revision-button'),
              onPressed: onRequestRevision,
              style: OutlinedButton.styleFrom(
                foregroundColor: c.danger,
                side: BorderSide(color: c.danger.withValues(alpha: 0.5)),
              ),
              icon: const Icon(Icons.replay_rounded, size: 16),
              label: const Text('Minta Revisi'),
            );

            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: SingleChildScrollView(
                child: Center(
                  heightFactor: 1.0,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPad,
                        10,
                        horizontalPad,
                        12,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          headerLabel,
                          const SizedBox(height: 8),
                          if (isWide)
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.end,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                revisionBtn,
                                cannotResolveBtn,
                                approveDoneBtn,
                              ],
                            )
                          else ...[
                            approveDoneBtn,
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [cannotResolveBtn, revisionBtn],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _NonAwaitingNoticeCard extends StatelessWidget {
  const _NonAwaitingNoticeCard({
    required this.assignment,
    required this.report,
  });

  final OfficerAssignment assignment;
  final CityReport report;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final message = switch (assignment.status) {
      AssignmentStatus.verified =>
        'Penugasan telah diverifikasi dengan status publik ${report.status.label}.',
      AssignmentStatus.needsRevision =>
        'Menunggu Petugas (${assignment.officerName}) mengunggah ulang bukti revisi.',
      _ =>
        'Petugas (${assignment.officerName}) belum mengirim bukti penanganan '
            '(status saat ini: ${assignment.status.label}).',
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded, color: c.primary, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: c.textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: c.textMuted, fontSize: 11.5),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RevisionNoteDialog extends StatefulWidget {
  const _RevisionNoteDialog();

  @override
  State<_RevisionNoteDialog> createState() => _RevisionNoteDialogState();
}

class _RevisionNoteDialogState extends State<_RevisionNoteDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Minta Revisi Petugas'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Status publik laporan tetap Diproses, sedangkan tugas '
              'dikembalikan ke Petugas dengan status Perlu Revisi.',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('operator-revision-note-input'),
              controller: _controller,
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Catatan Perbaikan',
                hintText:
                    'Contoh: Foto bukti kurang jelas, mohon ambil ulang dari '
                    'jarak dekat.',
              ),
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.length < 5) {
                  return 'Catatan revisi minimal 5 karakter.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const ValueKey('operator-revision-confirm-button'),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, _controller.text.trim());
            }
          },
          child: const Text('Kirim Revisi'),
        ),
      ],
    );
  }
}

class _ApproveVerificationDialog extends StatefulWidget {
  const _ApproveVerificationDialog({
    required this.reportTitle,
    required this.finalStatus,
  });

  final String reportTitle;
  final ReportStatus finalStatus;

  @override
  State<_ApproveVerificationDialog> createState() =>
      _ApproveVerificationDialogState();
}

class _ApproveVerificationDialogState
    extends State<_ApproveVerificationDialog> {
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDone = widget.finalStatus == ReportStatus.done;
    return AlertDialog(
      title: Text(
        isDone
            ? 'Setujui Laporan Selesai?'
            : 'Tetapkan Tidak Dapat Diselesaikan?',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isDone
                  ? 'Status publik laporan "${widget.reportTitle}" akan diperbarui '
                      'menjadi Selesai dan hasil verifikasi diteruskan ke Admin.'
                  : 'Status publik laporan "${widget.reportTitle}" akan diperbarui '
                      'menjadi Tidak Dapat Diselesaikan dan diteruskan ke Admin.',
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('operator-verify-note-input'),
              controller: _noteController,
              minLines: 2,
              maxLines: 3,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Catatan Verifikasi untuk Admin (Opsional)',
                hintText:
                    'Contoh: Bukti foto jelas dan sesuai dengan titik lokasi.',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const ValueKey('operator-verify-confirm-dialog-button'),
          onPressed: () => Navigator.pop(context, _noteController.text.trim()),
          child: Text(isDone ? 'Setujui Selesai' : 'Konfirmasi'),
        ),
      ],
    );
  }
}

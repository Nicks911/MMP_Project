import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../app/design_tokens.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/citizen_store.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/platform_image.dart';
import '../widgets/report_status_style.dart';
import 'officer_submission_log_page.dart';
import 'report_detail_page.dart';

/// Field task detail & staged progression screen for Petugas (`design.md` 6.4 #15):
/// 1. Terima Tugas (pendingAcceptance -> accepted)
/// 2. Mulai Pengerjaan (accepted -> inProgress)
/// 3. Unggah Foto Bukti + Catatan Penanganan / Alasan Kendala -> Kirim ke Operator
///    (inProgress / needsRevision -> awaitingVerification)
///
/// Petugas never modifies the public [ReportStatus] directly.
class OfficerTaskDetailPage extends StatefulWidget {
  const OfficerTaskDetailPage({
    super.key,
    required this.store,
    required this.reportId,
    required this.officer,
    this.pickImageOverride,
  });

  final CitizenStore store;
  final String reportId;
  final AppUser officer;

  /// Optional test hook to supply an image path without platform channels.
  final Future<String?> Function(ImageSource source)? pickImageOverride;

  @override
  State<OfficerTaskDetailPage> createState() => _OfficerTaskDetailPageState();
}

class _OfficerTaskDetailPageState extends State<OfficerTaskDetailPage> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  final _picker = ImagePicker();

  OfficerWorkOutcome _outcome = OfficerWorkOutcome.resolved;
  final List<String> _evidencePhotos = [];
  bool _seededFromAssignment = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _seedExistingDraft(OfficerAssignment assignment) {
    if (_seededFromAssignment) return;
    _seededFromAssignment = true;
    if (assignment.outcome != null) {
      _outcome = assignment.outcome!;
    }
    if (assignment.officerNote.isNotEmpty) {
      _noteController.text = assignment.officerNote;
    }
    if (assignment.evidencePhotoPaths.isNotEmpty) {
      _evidencePhotos.addAll(assignment.evidencePhotoPaths);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final report = widget.store.reportById(widget.reportId);
        final assignment = report?.assignment;
        if (report == null ||
            assignment == null ||
            assignment.officerId != widget.officer.id) {
          return Scaffold(
            appBar: AppBar(title: const Text('Detail Tugas')),
            body: const EmptyStateView(
              icon: Icons.assignment_late_outlined,
              title: 'Tugas tidak ditemukan',
              message: 'Penugasan ini tidak tersedia untuk akun Anda.',
            ),
          );
        }

        _seedExistingDraft(assignment);

        final canEditEvidence =
            assignment.status == AssignmentStatus.inProgress ||
            assignment.status == AssignmentStatus.needsRevision;
        final isSubmitted =
            assignment.status == AssignmentStatus.awaitingVerification ||
            assignment.status == AssignmentStatus.verified;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Detail Tugas Lapangan'),
            actions: [
              IconButton(
                tooltip: 'Lihat laporan publik',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ReportDetailPage(
                      store: widget.store,
                      reportId: report.id,
                    ),
                  ),
                ),
                icon: const Icon(Icons.forum_outlined),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 900;
                final horizontalPad = constraints.maxWidth >= 840 ? 24.0 : 16.0;

                if (isWide) {
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPad,
                      18,
                      horizontalPad,
                      28,
                    ),
                    child: Center(
                      heightFactor: 1.0,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1080),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 6,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (assignment.status ==
                                          AssignmentStatus.needsRevision &&
                                      assignment.revisionNote.isNotEmpty) ...[
                                    _RevisionBanner(
                                      note: assignment.revisionNote,
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  Card(
                                    clipBehavior: Clip.antiAlias,
                                    child: _InitialReportPhoto(report: report),
                                  ),
                                  const SizedBox(height: 14),
                                  Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: [
                                              AssignmentStatusBadge(
                                                status: assignment.status,
                                              ),
                                              AssignmentPriorityBadge(
                                                priority: assignment.priority,
                                              ),
                                              CategoryBadge(
                                                category: report.category,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            report.title,
                                            style: TextStyle(
                                              color: c.textPrimary,
                                              fontSize: 20,
                                              fontWeight: FontWeight.w600,
                                              height: 1.3,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            report.description,
                                            style: TextStyle(
                                              color: c.textSecondary,
                                              fontSize: 14,
                                              height: 1.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _OperatorInstructionCard(
                                    assignment: assignment,
                                  ),
                                  const SizedBox(height: 12),
                                  _TaskLocationCard(report: report),
                                ],
                              ),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _PublicStatusNotice(
                                    publicStatus: report.status,
                                  ),
                                  const SizedBox(height: 12),
                                  _OfficerProgressStepper(
                                    status: assignment.status,
                                  ),
                                  if (canEditEvidence || isSubmitted)
                                    const SizedBox(height: 14),
                                  if (canEditEvidence)
                                    _buildEvidenceForm(context, report)
                                  else if (isSubmitted) ...[
                                    OfficerSubmissionLogCard(
                                      report: report,
                                      assignment: assignment,
                                    ),
                                    const SizedBox(height: 12),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        key: const ValueKey(
                                          'officer-open-log-button',
                                        ),
                                        onPressed: () =>
                                            Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    OfficerSubmissionLogPage(
                                                      report: report,
                                                      assignment: assignment,
                                                    ),
                                              ),
                                            ),
                                        icon: const Icon(
                                          Icons.receipt_long_outlined,
                                        ),
                                        label: const Text(
                                          'Lihat Detail Log Pengiriman',
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return Center(
                  heightFactor: 1.0,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1080),
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 24),
                      children: [
                        _InitialReportPhoto(report: report),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPad,
                            16,
                            horizontalPad,
                            0,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (assignment.status ==
                                      AssignmentStatus.needsRevision &&
                                  assignment.revisionNote.isNotEmpty) ...[
                                _RevisionBanner(note: assignment.revisionNote),
                                const SizedBox(height: 12),
                              ],
                              _OfficerProgressStepper(
                                status: assignment.status,
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  AssignmentStatusBadge(
                                    status: assignment.status,
                                  ),
                                  AssignmentPriorityBadge(
                                    priority: assignment.priority,
                                  ),
                                  CategoryBadge(category: report.category),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                report.title,
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                report.description,
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 14),
                              _OperatorInstructionCard(assignment: assignment),
                              const SizedBox(height: 12),
                              _TaskLocationCard(report: report),
                              const SizedBox(height: 12),
                              _PublicStatusNotice(publicStatus: report.status),
                              const SizedBox(height: KotaKuLayout.sectionGap),
                              if (canEditEvidence)
                                _buildEvidenceForm(context, report)
                              else if (isSubmitted) ...[
                                OfficerSubmissionLogCard(
                                  report: report,
                                  assignment: assignment,
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    key: const ValueKey(
                                      'officer-open-log-button',
                                    ),
                                    onPressed: () =>
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                OfficerSubmissionLogPage(
                                                  report: report,
                                                  assignment: assignment,
                                                ),
                                          ),
                                        ),
                                    icon: const Icon(
                                      Icons.receipt_long_outlined,
                                    ),
                                    label: const Text(
                                      'Lihat Detail Log Pengiriman',
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          bottomNavigationBar: _buildStickyStageBar(context, report, assignment),
        );
      },
    );
  }

  Widget? _buildStickyStageBar(
    BuildContext context,
    CityReport report,
    OfficerAssignment assignment,
  ) {
    final isAcceptStage =
        assignment.status == AssignmentStatus.pendingAcceptance;
    final isStartStage = assignment.status == AssignmentStatus.accepted;
    if (!isAcceptStage && !isStartStage) return null;

    final c = KotaKuColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPad = constraints.maxWidth >= 840 ? 24.0 : 16.0;
        return Container(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: SafeArea(
            top: false,
            child: Center(
              heightFactor: 1.0,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    10,
                    horizontalPad,
                    12,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: ValueKey(
                        isAcceptStage
                            ? 'officer-accept-task-button'
                            : 'officer-start-work-button',
                      ),
                      onPressed: () => isAcceptStage
                          ? _acceptTask(report.id)
                          : _startWork(report.id),
                      icon: Icon(
                        isAcceptStage
                            ? Icons.check_circle_outline_rounded
                            : Icons.construction_rounded,
                        size: 18,
                      ),
                      label: Text(
                        isAcceptStage ? 'Terima Tugas' : 'Mulai Pengerjaan',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEvidenceForm(BuildContext context, CityReport report) {
    final c = KotaKuColors.of(context);
    final isConstrained = _outcome == OfficerWorkOutcome.constrained;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tahap 3 · Bukti & Laporan Hasil',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Unggah foto bukti lapangan dan isi catatan penanganan atau '
                'alasan kendala sebelum mengirim ke Operator.',
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Hasil Penanganan',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<OfficerWorkOutcome>(
                segments: const [
                  ButtonSegment(
                    value: OfficerWorkOutcome.resolved,
                    icon: Icon(Icons.task_alt_rounded, size: 18),
                    label: Text('Selesai Ditangani'),
                  ),
                  ButtonSegment(
                    value: OfficerWorkOutcome.constrained,
                    icon: Icon(Icons.report_problem_outlined, size: 18),
                    label: Text('Kendala Lapangan'),
                  ),
                ],
                selected: {_outcome},
                showSelectedIcon: false,
                onSelectionChanged: (selection) =>
                    setState(() => _outcome = selection.first),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Foto Bukti Lapangan (${_evidencePhotos.length})',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    key: const ValueKey('officer-add-photo-button'),
                    onPressed: _chooseEvidencePhoto,
                    icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                    label: const Text('Tambah Foto'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (_evidencePhotos.isEmpty)
                InkWell(
                  onTap: _chooseEvidencePhoto,
                  borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 120),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: c.surfaceSubtle,
                      borderRadius: BorderRadius.circular(
                        KotaKuLayout.radiusCard,
                      ),
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate_outlined,
                          color: c.primary,
                          size: 30,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Unggah minimal 1 foto bukti',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Kamera atau galeri perangkat',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: c.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 104,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _evidencePhotos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final path = _evidencePhotos[index];
                      return _EvidencePhotoThumb(
                        path: path,
                        onRemove: () =>
                            setState(() => _evidencePhotos.removeAt(index)),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 14),
              TextFormField(
                key: const ValueKey('officer-note-input'),
                controller: _noteController,
                minLines: 3,
                maxLines: 5,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: isConstrained
                      ? 'Alasan Kendala di Lapangan'
                      : 'Catatan Penanganan',
                  hintText: isConstrained
                      ? 'Jelaskan kendala teknis, akses, atau koordinasi yang dibutuhkan...'
                      : 'Jelaskan tindakan yang telah dilakukan di lokasi...',
                  alignLabelWithHint: true,
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.length < 5) {
                    return isConstrained
                        ? 'Alasan kendala wajib diisi (minimal 5 karakter).'
                        : 'Catatan penanganan wajib diisi (minimal 5 karakter).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const ValueKey('officer-submit-report-button'),
                onPressed: () => _submitToOperator(report.id),
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text('Kirim Laporan ke Operator'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _acceptTask(String reportId) {
    final ok = widget.store.acceptAssignment(
      reportId,
      officerId: widget.officer.id,
    );
    if (!mounted) return;
    if (ok) {
      _showMessage(
        'Penugasan diterima. Lanjutkan ke lokasi dan mulai pengerjaan.',
      );
    }
  }

  void _startWork(String reportId) {
    final ok = widget.store.startAssignmentWork(
      reportId,
      officerId: widget.officer.id,
    );
    if (!mounted) return;
    if (ok) {
      _showMessage('Status tugas diperbarui menjadi Dalam Pengerjaan.');
    }
  }

  Future<void> _chooseEvidencePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              key: const ValueKey('officer-photo-camera'),
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Ambil Foto dengan Kamera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              key: const ValueKey('officer-photo-gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari Galeri'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      String? pickedPath;
      if (widget.pickImageOverride != null) {
        pickedPath = await widget.pickImageOverride!(source);
      } else {
        final photo = await _picker.pickImage(
          source: source,
          imageQuality: 70,
          maxWidth: 960,
        );
        if (photo != null) {
          if (widget.store.isFirebaseSession) {
            final bytes = await photo.readAsBytes();
            const maxInlinePhotoBytes = 180 * 1024;
            if (bytes.isEmpty || bytes.length > maxInlinePhotoBytes) {
              if (mounted) {
                _showMessage(
                  'Ukuran foto bukti terlalu besar. Pilih foto lain atau ambil ulang.',
                );
              }
              return;
            }
            final lower = photo.path.toLowerCase();
            final mime = lower.endsWith('.png')
                ? 'image/png'
                : lower.endsWith('.webp')
                ? 'image/webp'
                : 'image/jpeg';
            pickedPath = 'data:$mime;base64,${base64Encode(bytes)}';
          } else {
            pickedPath = photo.path;
          }
        }
      }
      if (pickedPath != null && pickedPath.isNotEmpty && mounted) {
        setState(() => _evidencePhotos.add(pickedPath!));
      }
    } catch (error) {
      debugPrint('OfficerTaskDetailPage._chooseEvidencePhoto error: $error');
      if (mounted) {
        _showMessage('Tidak dapat memilih foto. Silakan coba lagi.');
      }
    }
  }

  void _submitToOperator(String reportId) {
    if (_evidencePhotos.isEmpty) {
      _showMessage('Unggah minimal 1 foto bukti lapangan terlebih dahulu.');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final ok = widget.store.submitAssignmentReport(
      reportId: reportId,
      officerId: widget.officer.id,
      outcome: _outcome,
      officerNote: _noteController.text,
      evidencePhotoPaths: _evidencePhotos,
    );
    if (!mounted) return;
    if (ok) {
      final updatedReport = widget.store.reportById(reportId);
      final updatedAssignment = updatedReport?.assignment;
      if (updatedReport != null && updatedAssignment != null) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => OfficerSubmissionLogPage(
              report: updatedReport,
              assignment: updatedAssignment,
            ),
          ),
        );
      } else {
        _showMessage(
          'Laporan hasil dikirim ke Operator. Status publik menunggu verifikasi Operator.',
        );
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _InitialReportPhoto extends StatelessWidget {
  const _InitialReportPhoto({required this.report});

  final CityReport report;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: report.photoPath != null
          ? PlatformImage(
              path: report.photoPath!,
              width: double.infinity,
              fit: BoxFit.cover,
              cacheWidth: 1080,
              errorBuilder: (_, _, _) => _placeholder(c),
            )
          : _placeholder(c),
    );
  }

  Widget _placeholder(KotaKuColors c) {
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        border: Border(bottom: BorderSide(color: c.border, width: 1)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(reportCategoryIcon(report.category), color: c.primary, size: 38),
          const SizedBox(height: 6),
          Text(
            'Foto awal · ${report.category}',
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _RevisionBanner extends StatelessWidget {
  const _RevisionBanner({required this.note});

  final String note;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.dangerSoft,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
        border: Border.all(color: c.danger.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, color: c.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Perlu Revisi dari Operator',
                  style: TextStyle(
                    color: c.danger,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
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

class _OperatorInstructionCard extends StatelessWidget {
  const _OperatorInstructionCard({required this.assignment});

  final OfficerAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.assignment_ind_outlined, size: 18, color: c.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Penugasan dari ${assignment.assignedByName}',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              assignment.operatorInstruction.isEmpty
                  ? 'Periksa kondisi laporan di lokasi dan laporkan hasilnya.'
                  : assignment.operatorInstruction,
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskLocationCard extends StatelessWidget {
  const _TaskLocationCard({required this.report});

  final CityReport report;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
              ),
              child: Icon(Icons.place_outlined, color: c.primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Lokasi Penanganan',
                    style: TextStyle(color: c.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    report.address,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${report.latitude.toStringAsFixed(5)}, '
                    '${report.longitude.toStringAsFixed(5)}',
                    style: TextStyle(
                      color: c.textMuted,
                      fontSize: 12,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        key: const ValueKey('officer-copy-maps-button'),
                        onPressed: () async {
                          final url =
                              'https://maps.google.com/?q='
                              '${report.latitude.toStringAsFixed(6)},'
                              '${report.longitude.toStringAsFixed(6)}';
                          await Clipboard.setData(ClipboardData(text: url));
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context)
                            ..clearSnackBars()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text('Tautan peta lokasi disalin.'),
                              ),
                            );
                        },
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                        icon: const Icon(Icons.map_outlined, size: 15),
                        label: const Text('Salin Tautan Peta'),
                      ),
                      OutlinedButton.icon(
                        key: const ValueKey('officer-copy-address-button'),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: report.address),
                          );
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context)
                            ..clearSnackBars()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text('Alamat lokasi disalin.'),
                              ),
                            );
                        },
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 15),
                        label: const Text('Salin Alamat'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PublicStatusNotice extends StatelessWidget {
  const _PublicStatusNotice({required this.publicStatus});

  final ReportStatus publicStatus;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.info_outline_rounded, size: 16, color: c.textSecondary),
              Text(
                'Status Publik:',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              StatusBadge(status: publicStatus),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Petugas memperbarui progres internal dan mengirim bukti; '
            'status publik ditetapkan oleh Operator.',
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _OfficerProgressStepper extends StatelessWidget {
  const _OfficerProgressStepper({required this.status});

  final AssignmentStatus status;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final currentStep = switch (status) {
      AssignmentStatus.pendingAcceptance => 0,
      AssignmentStatus.accepted => 1,
      AssignmentStatus.inProgress => 2,
      AssignmentStatus.needsRevision => 2,
      AssignmentStatus.awaitingVerification => 3,
      AssignmentStatus.verified => 3,
    };

    const labels = <String>['1. Terima', '2. Kerjakan', '3. Bukti'];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: i <= currentStep ? c.primary : c.textMuted,
                ),
              ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                decoration: BoxDecoration(
                  color: i == currentStep
                      ? c.primarySoft
                      : (i < currentStep
                            ? c.primary.withValues(alpha: 0.1)
                            : c.surfaceSubtle),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: i == currentStep ? c.primary : Colors.transparent,
                  ),
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (i < currentStep) ...[
                      Icon(Icons.check_rounded, size: 12, color: c.primary),
                      const SizedBox(width: 3),
                    ],
                    Flexible(
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: i <= currentStep ? c.primary : c.textMuted,
                          fontSize: 11.5,
                          fontWeight: i == currentStep
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EvidencePhotoThumb extends StatelessWidget {
  const _EvidencePhotoThumb({required this.path, required this.onRemove});

  final String path;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Stack(
      children: [
        Container(
          width: 104,
          height: 104,
          decoration: BoxDecoration(
            color: c.surfaceSubtle,
            borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
            border: Border.all(color: c.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: PlatformImage(
            path: path,
            fit: BoxFit.cover,
            cacheWidth: 312,
            errorBuilder: (_, _, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.image_outlined, color: c.primary, size: 24),
                    const SizedBox(height: 4),
                    Text(
                      'Gagal memuat',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: Semantics(
            button: true,
            label: 'Hapus foto bukti',
            child: InkWell(
              onTap: onRemove,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/citizen_store.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/platform_image.dart';
import '../widgets/report_status_style.dart';

/// Operator Assignment screen (`/operator/assign/:id`, Spec Section 4 #15):
/// Operator selects an active Petugas, sets priority, and writes instructions
/// while attaching road/address, GPS coordinates, issue content, category, and
/// initial photo. Assigning automatically changes public status to `Diproses`.
class OperatorAssignmentPage extends StatefulWidget {
  const OperatorAssignmentPage({
    super.key,
    required this.store,
    required this.reportId,
    required this.operatorUser,
    required this.availableOfficers,
  });

  final CitizenStore store;
  final String reportId;
  final AppUser operatorUser;
  final List<AppUser> availableOfficers;

  @override
  State<OperatorAssignmentPage> createState() => _OperatorAssignmentPageState();
}

class _OperatorAssignmentPageState extends State<OperatorAssignmentPage> {
  final _formKey = GlobalKey<FormState>();
  final _instructionController = TextEditingController();

  String? _selectedOfficerId;
  AssignmentPriority _priority = AssignmentPriority.medium;
  bool _seeded = false;

  List<AppUser> get _activeOfficers {
    final officers = widget.availableOfficers
        .where((u) => u.role == UserRole.petugas && !u.isSuspended)
        .toList();
    officers.sort((a, b) {
      final aTasks = widget.store.activeTaskCountForOfficer(a.id);
      final bTasks = widget.store.activeTaskCountForOfficer(b.id);
      final taskCmp = aTasks.compareTo(bTasks);
      if (taskCmp != 0) return taskCmp;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return List.unmodifiable(officers);
  }

  @override
  void dispose() {
    _instructionController.dispose();
    super.dispose();
  }

  void _seedDefaults(CityReport report) {
    if (_seeded) return;
    _seeded = true;

    final officers = _activeOfficers;
    final existing = report.assignment;
    if (existing != null) {
      _priority = existing.priority;
      if (existing.operatorInstruction.isNotEmpty) {
        _instructionController.text = existing.operatorInstruction;
      }
      if (officers.any((o) => o.id == existing.officerId)) {
        _selectedOfficerId = existing.officerId;
      }
    } else {
      _priority = switch (report.severity) {
        >= 4 => AssignmentPriority.high,
        <= 2 => AssignmentPriority.low,
        _ => AssignmentPriority.medium,
      };
    }

    if (_selectedOfficerId == null && officers.isNotEmpty) {
      _selectedOfficerId = officers.first.id;
    }
  }

  void _submit(CityReport report) {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final officers = _activeOfficers;
    final selectedMatches = officers.where((o) => o.id == _selectedOfficerId);
    if (selectedMatches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih Petugas lapangan aktif terlebih dahulu.'),
        ),
      );
      return;
    }
    final officer = selectedMatches.first;

    final ok = widget.store.assignReportToOfficer(
      reportId: report.id,
      operatorUser: widget.operatorUser,
      officer: officer,
      priority: _priority,
      instruction: _instructionController.text,
    );

    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Penugasan gagal. Pastikan laporan masih tersedia untuk ditugaskan.',
          ),
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(true);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Laporan ditugaskan ke ${officer.name} (Status: Diproses).',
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
        appBar: AppBar(title: const Text('Penugasan Petugas')),
        body: const EmptyStateView(
          icon: Icons.lock_outline_rounded,
          title: 'Akses Ditolak',
          message: 'Halaman penugasan hanya tersedia untuk akun Operator aktif.',
        ),
      );
    }

    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final report = widget.store.reportById(widget.reportId);
        if (report == null || report.isDeleted) {
          return Scaffold(
            appBar: AppBar(title: const Text('Penugasan Petugas')),
            body: const EmptyStateView(
              icon: Icons.assignment_late_outlined,
              title: 'Laporan tidak ditemukan',
              message: 'Laporan ini sudah dihapus atau tidak tersedia.',
            ),
          );
        }

        _seedDefaults(report);

        final canAssign =
            report.status == ReportStatus.reported ||
            (report.status == ReportStatus.inProgress &&
                (report.assignment == null ||
                    report.assignment!.status ==
                        AssignmentStatus.pendingAcceptance));

        final officers = _activeOfficers;

        final noticeBanner = Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.primarySoft,
            borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
            border: Border.all(color: c.primary.withValues(alpha: 0.25)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, color: c.primary, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Menugaskan Petugas otomatis mengubah status publik '
                  'laporan menjadi Diproses dan mengirim detail jalan, '
                  'GPS, foto awal, serta instruksi ke Petugas.',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        );

        final rightPane = !canAssign
            ? Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Laporan Tidak Dapat Ditugaskan Ulang',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Penugasan sudah berjalan (${report.assignment?.status.label ?? report.status.label}).',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : Form(
                key: _formKey,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '1. Pilih Petugas Lapangan Aktif',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (officers.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: c.surfaceSubtle,
                              borderRadius: BorderRadius.circular(
                                KotaKuLayout.radiusChip,
                              ),
                            ),
                            child: Text(
                              'Belum ada akun Petugas aktif tersedia.',
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          )
                        else
                          ...officers.map((officer) {
                            final isSelected = _selectedOfficerId == officer.id;
                            final activeTasks = widget.store
                                .activeTaskCountForOfficer(officer.id);
                            final revisionTasks = widget.store
                                .needsRevisionCountForOfficer(officer.id);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: InkWell(
                                key: ValueKey('select-officer-${officer.id}'),
                                onTap: () => setState(
                                  () => _selectedOfficerId = officer.id,
                                ),
                                borderRadius: BorderRadius.circular(
                                  KotaKuLayout.radiusButton,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? c.primarySoft
                                        : c.surfaceSubtle,
                                    borderRadius: BorderRadius.circular(
                                      KotaKuLayout.radiusButton,
                                    ),
                                    border: Border.all(
                                      color: isSelected ? c.primary : c.border,
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      AuthorAvatar(
                                        name: officer.name,
                                        initials: officer.initials,
                                        photoUrl: officer.photoUrl,
                                        size: 36,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              officer.name,
                                              style: TextStyle(
                                                color: c.textPrimary,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  '${officer.email} · Aktif',
                                                  style: TextStyle(
                                                    color: c.textMuted,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: activeTasks == 0
                                                        ? c.primarySoft
                                                        : c.surface,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                    border: Border.all(
                                                      color: activeTasks == 0
                                                          ? c.primary.withValues(
                                                              alpha: 0.35,
                                                            )
                                                          : c.border,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    activeTasks == 0
                                                        ? 'Siap Tugas'
                                                        : '$activeTasks tugas aktif',
                                                    style: TextStyle(
                                                      color: activeTasks == 0
                                                          ? c.primary
                                                          : c.textSecondary,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                if (revisionTasks > 0)
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: c.dangerSoft,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            6,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      '$revisionTasks revisi',
                                                      style: TextStyle(
                                                        color: c.danger,
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        isSelected
                                            ? Icons.radio_button_checked
                                            : Icons.radio_button_unchecked,
                                        color: isSelected
                                            ? c.primary
                                            : c.textMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        const SizedBox(height: 14),
                        Text(
                          '2. Prioritas Penanganan',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: AssignmentPriority.values.map((item) {
                            final selected = _priority == item;
                            return ChoiceChip(
                              key: ValueKey('priority-${item.name}'),
                              label: Text(item.label),
                              selected: selected,
                              onSelected: (_) =>
                                  setState(() => _priority = item),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '3. Catatan Instruksi Lapangan',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          key: const ValueKey('operator-instruction-input'),
                          controller: _instructionController,
                          minLines: 3,
                          maxLines: 5,
                          maxLength: 500,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText:
                                'Contoh: Periksa titik lokasi, amankan area, '
                                'dan unggah foto bukti setelah selesai.',
                          ),
                          validator: (value) {
                            final text = (value ?? '').trim();
                            if (text.length < 5) {
                              return 'Instruksi untuk Petugas minimal 5 karakter.';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );

        return Scaffold(
          appBar: AppBar(title: const Text('Tugaskan ke Petugas')),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isSplit = constraints.maxWidth >= 860;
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
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: isSplit
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _ReportAttachmentCard(report: report),
                                      const SizedBox(height: 12),
                                      noticeBanner,
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 20),
                                Expanded(flex: 6, child: rightPane),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _ReportAttachmentCard(report: report),
                                const SizedBox(height: 12),
                                noticeBanner,
                                const SizedBox(height: 14),
                                rightPane,
                              ],
                            ),
                    ),
                  ),
                );
              },
            ),
          ),
          bottomNavigationBar: !canAssign
              ? null
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final horizontalPad = constraints.maxWidth >= 840
                        ? 24.0
                        : 16.0;
                    final maxHeight = MediaQuery.sizeOf(context).height * 0.35;
                    return Container(
                      decoration: BoxDecoration(
                        color: c.surface,
                        border: Border(top: BorderSide(color: c.border)),
                      ),
                      child: SafeArea(
                        top: false,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: maxHeight),
                          child: SingleChildScrollView(
                            child: Center(
                              heightFactor: 1.0,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1000,
                                ),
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
                                      key: const ValueKey(
                                        'operator-assign-submit-button',
                                      ),
                                      onPressed: officers.isEmpty
                                          ? null
                                          : () => _submit(report),
                                      icon: const Icon(
                                        Icons.assignment_turned_in_rounded,
                                      ),
                                      label: Text(
                                        report.assignment == null
                                            ? 'Tugaskan ke Petugas'
                                            : 'Perbarui Penugasan',
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

class _ReportAttachmentCard extends StatelessWidget {
  const _ReportAttachmentCard({required this.report});

  final CityReport report;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (report.photoPath != null && report.photoPath!.isNotEmpty)
            SizedBox(
              height: 160,
              width: double.infinity,
              child: PlatformImage(
                path: report.photoPath!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: c.surfaceSubtle,
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.image_not_supported_outlined,
                    color: c.textMuted,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusBadge(status: report.status),
                    CategoryBadge(category: report.category),
                    SeverityBadge(severity: report.severity),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  report.title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  report.description,
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.location_on_outlined, size: 16, color: c.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.address,
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'GPS: ${report.latitude.toStringAsFixed(5)}, '
                            '${report.longitude.toStringAsFixed(5)}',
                            style: TextStyle(
                              color: c.textMuted,
                              fontSize: 11.5,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

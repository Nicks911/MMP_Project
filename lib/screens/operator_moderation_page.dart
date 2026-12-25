import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/auth_store.dart';
import '../state/citizen_store.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/report_status_style.dart';
import 'report_detail_page.dart';

/// Full-screen Moderation Queue (`/admin/moderation`, Spec Section 4 #12).
/// - **Operator**: reviews flagged reports/comments, classifies them
///   (Spam, Hoaks, Tidak Pantas, Duplikat), and escalates to Admin or marks
///   as safe. Operator never performs soft-delete.
/// - **Admin**: reviews escalated/pending flags and can soft-delete
///   (`<telah dihapus admin>`) or dismiss flags.
class OperatorModerationPage extends StatelessWidget {
  const OperatorModerationPage({
    super.key,
    required this.store,
    required this.currentUser,
    this.authStore,
  });

  final CitizenStore store;
  final AppUser currentUser;
  final AuthStore? authStore;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Antrean Moderasi')),
      body: SafeArea(
        child: ModerationQueueView(
          store: store,
          currentUser: currentUser,
          authStore: authStore,
        ),
      ),
    );
  }
}

/// Embeddable Moderation Queue view used inside [OperatorModerationPage]
/// and Admin's Moderasi Konten tab.
class ModerationQueueView extends StatefulWidget {
  const ModerationQueueView({
    super.key,
    required this.store,
    required this.currentUser,
    this.authStore,
  });

  final CitizenStore store;
  final AppUser currentUser;
  final AuthStore? authStore;

  @override
  State<ModerationQueueView> createState() => _ModerationQueueViewState();
}

class _ModerationQueueViewState extends State<ModerationQueueView> {
  FlagStatus? _statusFilter;

  bool get _isOperator =>
      widget.currentUser.role == UserRole.operator &&
      !widget.currentUser.isSuspended;

  bool get _isAdmin =>
      widget.currentUser.role == UserRole.admin &&
      !widget.currentUser.isSuspended;

  Future<void> _openEscalateDialog(ContentFlag flag) async {
    final result = await showDialog<_EscalationDecision>(
      context: context,
      builder: (_) => _EscalateFlagDialog(initialClassification: flag.classification),
    );
    if (result == null || !mounted) return;

    final ok = widget.store.escalateFlagToAdmin(
      flagId: flag.id,
      operatorUser: widget.currentUser,
      classification: result.classification,
      operatorNote: result.note,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Laporan ditandai sebagai ${result.classification.label} dan diteruskan ke Admin.'
              : 'Gagal meneruskan laporan ke Admin.',
        ),
      ),
    );
  }

  Future<void> _markSafe(ContentFlag flag) async {
    final ok = widget.store.markFlagReviewedNoViolation(
      flagId: flag.id,
      operatorUser: widget.currentUser,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Konten ditandai aman.'
              : 'Gagal memperbarui status tinjauan.',
        ),
      ),
    );
  }

  Future<void> _confirmSoftDelete(ContentFlag flag) async {
    final isComment = flag.targetType == 'comment';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          isComment ? 'Hapus Komentar?' : 'Hapus Konten Laporan?',
        ),
        content: Text(
          isComment
              ? 'Komentar pada "${flag.reportTitle}" akan diganti menjadi penanda terhapus di forum publik.'
              : 'Laporan "${flag.reportTitle}" akan disembunyikan dari forum publik '
                    'dan diganti dengan keterangan telah dihapus oleh admin tanpa merusak '
                    'riwayat diskusi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const ValueKey('admin-confirm-soft-delete'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus Konten'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final ok = widget.store.softDeleteFlaggedReportByAdmin(
      flagId: flag.id,
      adminUser: widget.currentUser,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (isComment
                    ? 'Komentar telah dihapus dari forum publik.'
                    : 'Laporan telah dihapus dari forum publik.')
              : 'Tindakan moderasi hanya untuk Admin aktif.',
        ),
      ),
    );
  }

  void _openReport(String reportId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportDetailPage(
          store: widget.store,
          reportId: reportId,
          currentUser: widget.currentUser,
          availableOfficers: widget.authStore?.activeOfficers ?? const [],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    if (!_isOperator && !_isAdmin) {
      return const EmptyStateView(
        icon: Icons.lock_outline_rounded,
        title: 'Akses Ditolak',
        message: 'Antrean moderasi hanya tersedia untuk Operator dan Admin aktif.',
      );
    }

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final allFlags = widget.store.flags;
        final filtered = allFlags
            .where((f) => _statusFilter == null || f.status == _statusFilter)
            .toList();
        int priorityRank(FlagStatus status) {
          if (_isAdmin) {
            return switch (status) {
              FlagStatus.escalatedToAdmin => 0,
              FlagStatus.pending => 1,
              FlagStatus.dismissed => 2,
              FlagStatus.resolved => 3,
            };
          }
          return switch (status) {
            FlagStatus.pending => 0,
            FlagStatus.escalatedToAdmin => 1,
            FlagStatus.dismissed => 2,
            FlagStatus.resolved => 3,
          };
        }
        filtered.sort((a, b) {
          final rankCmp = priorityRank(a.status).compareTo(priorityRank(b.status));
          if (rankCmp != 0) return rankCmp;
          return b.createdAt.compareTo(a.createdAt);
        });

        int countStatus(FlagStatus status) =>
            allFlags.where((f) => f.status == status).length;

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;
            final isTwoColumn = constraints.maxWidth >= 960;
            final horizontalPad = isWide ? 24.0 : 16.0;
            final rowCount = isTwoColumn
                ? (filtered.length + 1) ~/ 2
                : filtered.length;
            final totalItems = filtered.isEmpty ? 2 : rowCount + 1;

            return ListView.builder(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                12,
                horizontalPad,
                28,
              ),
              itemCount: totalItems,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1080),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Card(
                            clipBehavior: Clip.antiAlias,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border(
                                  left: BorderSide(
                                    color: _isAdmin
                                        ? UserRole.admin.color
                                        : c.primary,
                                    width: 3,
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _isAdmin
                                          ? 'Antrean Moderasi & Tindakan Admin'
                                          : 'Antrean Moderasi Operator (Klasifikasi & Eskalasi)',
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _isAdmin
                                          ? 'Tinjau laporan yang diteruskan Operator untuk '
                                                'menghapus konten yang melanggar atau menandainya '
                                                'aman.'
                                          : 'Tinjau konten yang dilaporkan warga, klasifikasikan '
                                                'jenis pelanggaran, dan teruskan ke Admin. '
                                                'Penghapusan konten hanya dilakukan oleh Admin.',
                                      style: TextStyle(
                                        color: c.textSecondary,
                                        fontSize: 12.5,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ChoiceChip(
                                  key: const ValueKey('mod-filter-all'),
                                  label: Text('Semua (${allFlags.length})'),
                                  selected: _statusFilter == null,
                                  onSelected: (_) =>
                                      setState(() => _statusFilter = null),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  key: const ValueKey('mod-filter-pending'),
                                  label: Text(
                                    'Menunggu (${countStatus(FlagStatus.pending)})',
                                  ),
                                  selected:
                                      _statusFilter == FlagStatus.pending,
                                  onSelected: (_) => setState(
                                    () => _statusFilter = FlagStatus.pending,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  key: const ValueKey('mod-filter-escalated'),
                                  label: Text(
                                    'Dieskalasi (${countStatus(FlagStatus.escalatedToAdmin)})',
                                  ),
                                  selected: _statusFilter ==
                                      FlagStatus.escalatedToAdmin,
                                  onSelected: (_) => setState(
                                    () => _statusFilter =
                                        FlagStatus.escalatedToAdmin,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  key: const ValueKey('mod-filter-dismissed'),
                                  label: Text(
                                    'Aman (${countStatus(FlagStatus.dismissed)})',
                                  ),
                                  selected:
                                      _statusFilter == FlagStatus.dismissed,
                                  onSelected: (_) => setState(
                                    () => _statusFilter = FlagStatus.dismissed,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  key: const ValueKey('mod-filter-resolved'),
                                  label: Text(
                                    'Ditindak (${countStatus(FlagStatus.resolved)})',
                                  ),
                                  selected:
                                      _statusFilter == FlagStatus.resolved,
                                  onSelected: (_) => setState(
                                    () => _statusFilter = FlagStatus.resolved,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  );
                }

                if (filtered.isEmpty) {
                  return Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1080),
                      child: EmptyStateView(
                        icon: Icons.shield_outlined,
                        title: 'Antrean moderasi kosong',
                        message: 'Tidak ada konten bermasalah pada filter ini.',
                        actionLabel:
                            _statusFilter != null ? 'Lihat Semua' : null,
                        onAction: _statusFilter != null
                            ? () => setState(() => _statusFilter = null)
                            : null,
                      ),
                    ),
                  );
                }

                if (!isTwoColumn) {
                  final flag = filtered[index - 1];
                  return Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1080),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildFlagCard(flag),
                      ),
                    ),
                  );
                }

                final leftIndex = (index - 1) * 2;
                final leftFlag = filtered[leftIndex];
                final rightFlag = leftIndex + 1 < filtered.length
                    ? filtered[leftIndex + 1]
                    : null;
                return Center(
                  heightFactor: 1.0,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1080),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _buildFlagCard(leftFlag)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: rightFlag != null
                                ? _buildFlagCard(rightFlag)
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildFlagCard(ContentFlag flag) {
    return _FlagCard(
      flag: flag,
      isAdmin: _isAdmin,
      onOpenReport: () => _openReport(flag.reportId),
      onEscalate: () => _openEscalateDialog(flag),
      onMarkSafe: () => _markSafe(flag),
      onSoftDelete: () => _confirmSoftDelete(flag),
    );
  }
}

class _FlagCard extends StatelessWidget {
  const _FlagCard({
    required this.flag,
    required this.isAdmin,
    required this.onOpenReport,
    required this.onEscalate,
    required this.onMarkSafe,
    required this.onSoftDelete,
  });

  final ContentFlag flag;
  final bool isAdmin;
  final VoidCallback onOpenReport;
  final VoidCallback onEscalate;
  final VoidCallback onMarkSafe;
  final VoidCallback onSoftDelete;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final (statusFg, statusBg) = switch (flag.status) {
      FlagStatus.pending => (c.warningFg, c.warningBg),
      FlagStatus.escalatedToAdmin => (c.danger, c.dangerSoft),
      FlagStatus.dismissed => (c.textSecondary, c.surfaceSubtle),
      FlagStatus.resolved => (c.primary, c.primarySoft),
    };

    final isUrgent = isAdmin
        ? flag.status == FlagStatus.escalatedToAdmin
        : flag.status == FlagStatus.pending;

    return Card(
      key: ValueKey('moderation-flag-card-${flag.id}'),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: isUrgent
            ? BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: isAdmin ? c.danger : c.warningFg,
                    width: 3.5,
                  ),
                ),
              )
            : const BoxDecoration(),
        child: Padding(
          padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(
                      KotaKuLayout.radiusChip,
                    ),
                  ),
                  child: Text(
                    flag.status.label,
                    style: TextStyle(
                      color: statusFg,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.surfaceSubtle,
                    borderRadius: BorderRadius.circular(
                      KotaKuLayout.radiusChip,
                    ),
                  ),
                  child: Text(
                    flag.classification.label,
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                CategoryBadge(category: flag.reportCategory),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              flag.reportTitle,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (flag.contentPreview.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                flag.contentPreview,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Alasan: ${flag.reason} · Dilaporkan oleh ${flag.reportedByName} · ${formatReportTimeAgo(flag.createdAt)}',
              style: TextStyle(color: c.textMuted, fontSize: 12),
            ),
            if (flag.operatorNote.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.surfaceSubtle,
                  borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
                ),
                child: Text(
                  'Catatan ${flag.reviewedByName ?? 'Operator'}: ${flag.operatorNote}',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onOpenReport,
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Lihat Laporan'),
                ),
                if (!isAdmin &&
                    (flag.status == FlagStatus.pending ||
                        flag.status == FlagStatus.dismissed))
                  FilledButton.icon(
                    key: ValueKey('flag-escalate-${flag.id}'),
                    onPressed: onEscalate,
                    icon: const Icon(Icons.outbound_outlined, size: 16),
                    label: const Text('Klasifikasi & Eskalasi'),
                  ),
                if (!isAdmin && flag.status == FlagStatus.pending)
                  OutlinedButton.icon(
                    key: ValueKey('flag-safe-${flag.id}'),
                    onPressed: onMarkSafe,
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text('Tandai Aman'),
                  ),
                if (isAdmin && flag.status != FlagStatus.resolved) ...[
                  FilledButton.icon(
                    key: ValueKey('flag-soft-delete-${flag.id}'),
                    onPressed: onSoftDelete,
                    style: FilledButton.styleFrom(backgroundColor: c.danger),
                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                    label: const Text('Hapus Konten'),
                  ),
                  if (flag.status != FlagStatus.dismissed)
                    OutlinedButton.icon(
                      key: ValueKey('flag-dismiss-${flag.id}'),
                      onPressed: onMarkSafe,
                      icon: const Icon(Icons.close_rounded, size: 16),
                      label: const Text('Tandai Aman'),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _EscalationDecision {
  const _EscalationDecision({
    required this.classification,
    required this.note,
  });

  final FlagClassification classification;
  final String note;
}

class _EscalateFlagDialog extends StatefulWidget {
  const _EscalateFlagDialog({required this.initialClassification});

  final FlagClassification initialClassification;

  @override
  State<_EscalateFlagDialog> createState() => _EscalateFlagDialogState();
}

class _EscalateFlagDialogState extends State<_EscalateFlagDialog> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  late FlagClassification _classification;

  @override
  void initState() {
    super.initState();
    _classification = widget.initialClassification;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Klasifikasi & Eskalasi ke Admin'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pilih klasifikasi pelanggaran dan catatan ringkas agar Admin '
                'dapat memutuskan apakah konten perlu dihapus atau diabaikan.',
                style: TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<FlagClassification>(
                key: const ValueKey('escalate-classification-dropdown'),
                initialValue: _classification,
                decoration: const InputDecoration(
                  labelText: 'Klasifikasi Pelanggaran',
                ),
                items: FlagClassification.values
                    .map(
                      (item) => DropdownMenuItem(
                        value: item,
                        child: Text(item.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _classification = value);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('escalate-note-input'),
                controller: _noteController,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Catatan Eskalasi untuk Admin',
                  hintText:
                      'Contoh: Terindikasi laporan duplikat dari titik yang sama.',
                ),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.length < 5) {
                    return 'Catatan eskalasi minimal 5 karakter.';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const ValueKey('escalate-confirm-button'),
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(
                context,
                _EscalationDecision(
                  classification: _classification,
                  note: _noteController.text.trim(),
                ),
              );
            }
          },
          child: const Text('Eskalasi ke Admin'),
        ),
      ],
    );
  }
}

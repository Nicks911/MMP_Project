import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../state/citizen_store.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/report_status_style.dart';
import 'officer_task_detail_page.dart';

/// Officer active task list (`design.md` 6.4 #14):
/// Horizontal internal-status filter chips + compact task cards with
/// priority badge, internal status badge, red left accent when Perlu Revisi,
/// problem title, street name, and assignment time.
class OfficerTaskListTab extends StatefulWidget {
  const OfficerTaskListTab({
    super.key,
    required this.store,
    required this.officer,
  });

  final CitizenStore store;
  final AppUser officer;

  @override
  State<OfficerTaskListTab> createState() => _OfficerTaskListTabState();
}

class _OfficerTaskListTabState extends State<OfficerTaskListTab> {
  AssignmentStatus? _filter;

  static const _filters = <(AssignmentStatus?, String)>[
    (null, 'Semua'),
    (AssignmentStatus.pendingAcceptance, 'Menunggu'),
    (AssignmentStatus.accepted, 'Diterima'),
    (AssignmentStatus.inProgress, 'Dikerjakan'),
    (AssignmentStatus.needsRevision, 'Revisi'),
    (AssignmentStatus.awaitingVerification, 'Verifikasi'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final allTasks = widget.store.activeTasksForOfficer(widget.officer.id);
        final filtered = _filter == null
            ? allTasks
            : allTasks
                .where((r) => r.assignment?.status == _filter)
                .toList();

        return Column(
          children: [
            Container(
              height: 54,
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(bottom: BorderSide(color: c.border, width: 1)),
              ),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                scrollDirection: Axis.horizontal,
                itemCount: _filters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final (status, label) = _filters[index];
                  final selected = _filter == status;
                  return ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) => setState(() => _filter = status),
                    showCheckmark: false,
                    selectedColor: c.primarySoft,
                    backgroundColor: c.surfaceSubtle,
                    side: BorderSide(
                      color: selected ? c.primary : Colors.transparent,
                    ),
                    labelStyle: TextStyle(
                      color: selected ? c.primary : c.textSecondary,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      fontSize: 12,
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(16, 48, 16, 24),
                      children: [
                        EmptyStateView(
                          icon: Icons.engineering_outlined,
                          title: _filter == null
                              ? 'Belum ada tugas aktif'
                              : 'Tidak ada tugas berstatus ${_filter!.label}',
                          message:
                              'Penugasan khusus dari Operator akan tampil di sini.',
                          actionLabel: _filter == null ? null : 'Lihat Semua',
                          onAction: _filter == null
                              ? null
                              : () => setState(() => _filter = null),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final report = filtered[index];
                        return _OfficerTaskCard(
                          report: report,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => OfficerTaskDetailPage(
                                store: widget.store,
                                reportId: report.id,
                                officer: widget.officer,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// Officer chronological history of tasks sent to Operator (`design.md` 6.4 #16).
class OfficerTaskHistoryTab extends StatelessWidget {
  const OfficerTaskHistoryTab({
    super.key,
    required this.store,
    required this.officer,
  });

  final CitizenStore store;
  final AppUser officer;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final history = store.historyTasksForOfficer(officer.id);
        if (history.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 48, 16, 24),
            children: const [
              EmptyStateView(
                icon: Icons.history_rounded,
                title: 'Belum ada riwayat tugas',
                message:
                    'Tugas yang sudah dikirimkan foto bukti dan catatannya ke '
                    'Operator akan tampil di sini.',
              ),
            ],
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: history.length,
          itemBuilder: (context, index) {
            final report = history[index];
            return _OfficerTaskCard(
              report: report,
              showSubmissionSummary: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => OfficerTaskDetailPage(
                    store: store,
                    reportId: report.id,
                    officer: officer,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _OfficerTaskCard extends StatelessWidget {
  const _OfficerTaskCard({
    required this.report,
    required this.onTap,
    this.showSubmissionSummary = false,
  });

  final CityReport report;
  final VoidCallback onTap;
  final bool showSubmissionSummary;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final assignment = report.assignment!;
    final isRevision = assignment.status == AssignmentStatus.needsRevision;

    return Card(
      key: ValueKey('officer-task-card-${report.id}'),
      margin: const EdgeInsets.only(bottom: KotaKuLayout.cardGap),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isRevision) Container(width: 4, color: c.danger),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(KotaKuLayout.cardPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          AssignmentStatusBadge(status: assignment.status),
                          AssignmentPriorityBadge(priority: assignment.priority),
                          StatusBadge(status: report.status),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        report.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (showSubmissionSummary &&
                          assignment.officerNote.isNotEmpty) ...[
                        Text(
                          assignment.officerNote,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ] else if (isRevision &&
                          assignment.revisionNote.isNotEmpty) ...[
                        Text(
                          'Revisi: ${assignment.revisionNote}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.danger,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ] else if (assignment.operatorInstruction.isNotEmpty) ...[
                        Text(
                          assignment.operatorInstruction,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: c.textMuted,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              report.address,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Text(
                            _relativeTime(
                              showSubmissionSummary
                                  ? (assignment.submittedAt ??
                                      assignment.assignedAt)
                                  : assignment.assignedAt,
                            ),
                            style: TextStyle(color: c.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _relativeTime(DateTime date) {
  final duration = DateTime.now().difference(date);
  if (duration.inMinutes < 1) return 'Baru saja';
  if (duration.inMinutes < 60) return '${duration.inMinutes} mnt lalu';
  if (duration.inHours < 24) return '${duration.inHours} jam lalu';
  return '${duration.inDays} hari lalu';
}

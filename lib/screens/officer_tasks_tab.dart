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
        final pendingCount = allTasks
            .where(
              (r) =>
                  r.assignment?.status == AssignmentStatus.pendingAcceptance,
            )
            .length;
        final revisionCount = allTasks
            .where(
              (r) => r.assignment?.status == AssignmentStatus.needsRevision,
            )
            .length;
        final activeWorkCount = allTasks
            .where((r) => r.assignment?.status == AssignmentStatus.inProgress)
            .length;
        final filtered = _filter == null
            ? allTasks
            : allTasks
                .where((r) => r.assignment?.status == _filter)
                .toList();

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;
            final isTwoColumn = constraints.maxWidth >= 960;
            final horizontalPad = isWide ? 24.0 : 16.0;

            return Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.fromLTRB(
                    horizontalPad,
                    10,
                    horizontalPad,
                    10,
                  ),
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border(bottom: BorderSide(color: c.border, width: 1)),
                  ),
                  child: Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: Row(
                        children: [
                          Expanded(
                            child: _OfficerSummaryTile(
                              key: const ValueKey('officer-summary-pending'),
                              label: 'Tugas Baru',
                              count: pendingCount,
                              selected:
                                  _filter == AssignmentStatus.pendingAcceptance,
                              onTap: () => setState(() {
                                _filter =
                                    _filter ==
                                        AssignmentStatus.pendingAcceptance
                                    ? null
                                    : AssignmentStatus.pendingAcceptance;
                              }),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _OfficerSummaryTile(
                              key: const ValueKey('officer-summary-revision'),
                              label: 'Perlu Revisi',
                              count: revisionCount,
                              urgent: revisionCount > 0,
                              selected: _filter == AssignmentStatus.needsRevision,
                              onTap: () => setState(() {
                                _filter =
                                    _filter == AssignmentStatus.needsRevision
                                    ? null
                                    : AssignmentStatus.needsRevision;
                              }),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _OfficerSummaryTile(
                              key: const ValueKey('officer-summary-inProgress'),
                              label: 'Dikerjakan',
                              count: activeWorkCount,
                              selected: _filter == AssignmentStatus.inProgress,
                              onTap: () => setState(() {
                                _filter =
                                    _filter == AssignmentStatus.inProgress
                                    ? null
                                    : AssignmentStatus.inProgress;
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Container(
                  height: 54,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border(bottom: BorderSide(color: c.border, width: 1)),
                  ),
                  child: Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: ListView.separated(
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPad,
                          vertical: 8,
                        ),
                        scrollDirection: Axis.horizontal,
                        itemCount: _filters.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final (status, label) = _filters[index];
                          final selected = _filter == status;
                          final count = status == null
                              ? allTasks.length
                              : allTasks
                                    .where((r) => r.assignment?.status == status)
                                    .length;
                          final isUrgentRevision =
                              status == AssignmentStatus.needsRevision &&
                              count > 0;
                          final chipBg = selected
                              ? (isUrgentRevision
                                    ? c.dangerSoft
                                    : c.primarySoft)
                              : (isUrgentRevision
                                    ? c.dangerSoft.withValues(alpha: 0.5)
                                    : c.surfaceSubtle);
                          final chipBorder = selected
                              ? (isUrgentRevision ? c.danger : c.primary)
                              : (isUrgentRevision
                                    ? c.danger.withValues(alpha: 0.45)
                                    : Colors.transparent);
                          final chipFg = selected
                              ? (isUrgentRevision ? c.danger : c.primary)
                              : (isUrgentRevision ? c.danger : c.textSecondary);

                          return ChoiceChip(
                            label: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(label),
                                if (count > 0) ...[
                                  const SizedBox(width: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? chipFg
                                          : chipFg.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '$count',
                                      style: TextStyle(
                                        color: selected ? Colors.white : chipFg,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            selected: selected,
                            onSelected: (_) => setState(() => _filter = status),
                            showCheckmark: false,
                            selectedColor: chipBg,
                            backgroundColor: chipBg,
                            side: BorderSide(color: chipBorder),
                            labelStyle: TextStyle(
                              color: chipFg,
                              fontWeight: selected || isUrgentRevision
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              fontSize: 12,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? ListView(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPad,
                            48,
                            horizontalPad,
                            24,
                          ),
                          children: [
                            Center(
                              heightFactor: 1.0,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1120,
                                ),
                                child: EmptyStateView(
                                  icon: Icons.engineering_outlined,
                                  title: _filter == null
                                      ? 'Belum ada tugas aktif'
                                      : 'Tidak ada tugas berstatus ${_filter!.label}',
                                  message:
                                      'Penugasan khusus dari Operator akan tampil di sini.',
                                  actionLabel: _filter == null
                                      ? null
                                      : 'Lihat Semua',
                                  onAction: _filter == null
                                      ? null
                                      : () => setState(() => _filter = null),
                                ),
                              ),
                            ),
                          ],
                        )
                      : _OfficerTaskGridList(
                          reports: filtered,
                          isTwoColumn: isTwoColumn,
                          horizontalPadding: horizontalPad,
                          onTapReport: (report) => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => OfficerTaskDetailPage(
                                store: widget.store,
                                reportId: report.id,
                                officer: widget.officer,
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            );
          },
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
        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;
            final isTwoColumn = constraints.maxWidth >= 960;
            final horizontalPad = isWide ? 24.0 : 16.0;

            if (history.isEmpty) {
              return ListView(
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  48,
                  horizontalPad,
                  24,
                ),
                children: [
                  Center(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: const EmptyStateView(
                        icon: Icons.history_rounded,
                        title: 'Belum ada riwayat tugas',
                        message:
                            'Tugas yang sudah dikirimkan foto bukti dan catatannya ke '
                            'Operator akan tampil di sini.',
                      ),
                    ),
                  ),
                ],
              );
            }

            return _OfficerTaskGridList(
              reports: history,
              isTwoColumn: isTwoColumn,
              horizontalPadding: horizontalPad,
              showSubmissionSummary: true,
              onTapReport: (report) => Navigator.of(context).push(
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

class _OfficerTaskGridList extends StatelessWidget {
  const _OfficerTaskGridList({
    required this.reports,
    required this.isTwoColumn,
    required this.horizontalPadding,
    required this.onTapReport,
    this.showSubmissionSummary = false,
  });

  final List<CityReport> reports;
  final bool isTwoColumn;
  final double horizontalPadding;
  final ValueChanged<CityReport> onTapReport;
  final bool showSubmissionSummary;

  @override
  Widget build(BuildContext context) {
    final rowCount = isTwoColumn ? (reports.length + 1) ~/ 2 : reports.length;
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        12,
        horizontalPadding,
        24,
      ),
      itemCount: rowCount,
      itemBuilder: (context, index) {
        if (!isTwoColumn) {
          final report = reports[index];
          return Center(
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: _OfficerTaskCard(
                report: report,
                showSubmissionSummary: showSubmissionSummary,
                onTap: () => onTapReport(report),
              ),
            ),
          );
        }

        final leftIndex = index * 2;
        final leftReport = reports[leftIndex];
        final rightReport = leftIndex + 1 < reports.length
            ? reports[leftIndex + 1]
            : null;
        return Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: const EdgeInsets.only(bottom: KotaKuLayout.cardGap),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _OfficerTaskCard(
                      report: leftReport,
                      showSubmissionSummary: showSubmissionSummary,
                      margin: EdgeInsets.zero,
                      onTap: () => onTapReport(leftReport),
                    ),
                  ),
                  const SizedBox(width: KotaKuLayout.cardGap),
                  Expanded(
                    child: rightReport != null
                        ? _OfficerTaskCard(
                            report: rightReport,
                            showSubmissionSummary: showSubmissionSummary,
                            margin: EdgeInsets.zero,
                            onTap: () => onTapReport(rightReport),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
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
    this.margin = const EdgeInsets.only(bottom: KotaKuLayout.cardGap),
  });

  final CityReport report;
  final VoidCallback onTap;
  final bool showSubmissionSummary;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final assignment = report.assignment!;
    final isRevision = assignment.status == AssignmentStatus.needsRevision;

    return RepaintBoundary(
      child: Card(
        key: ValueKey('officer-task-card-${report.id}'),
        margin: margin,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: DecoratedBox(
            decoration: isRevision
                ? BoxDecoration(
                    border: Border(left: BorderSide(color: c.danger, width: 4)),
                  )
                : const BoxDecoration(),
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
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        isRevision
                            ? Icons.edit_note_rounded
                            : Icons.arrow_forward_rounded,
                        size: 14,
                        color: isRevision ? c.danger : c.primary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _actionCueFor(assignment.status),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isRevision
                                ? c.danger
                                : (assignment.status ==
                                              AssignmentStatus
                                                  .awaitingVerification ||
                                          assignment.status ==
                                              AssignmentStatus.verified
                                      ? c.textMuted
                                      : c.primary),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _actionCueFor(AssignmentStatus status) {
    return switch (status) {
      AssignmentStatus.pendingAcceptance => 'Ketuk untuk terima tugas',
      AssignmentStatus.accepted => 'Ketuk untuk mulai pengerjaan',
      AssignmentStatus.inProgress => 'Unggah bukti penanganan',
      AssignmentStatus.needsRevision => 'Segera perbaiki bukti',
      AssignmentStatus.awaitingVerification => 'Menunggu verifikasi Operator',
      AssignmentStatus.verified => 'Selesai terverifikasi',
    };
  }
}

class _OfficerSummaryTile extends StatelessWidget {
  const _OfficerSummaryTile({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.urgent = false,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final bg = urgent
        ? c.dangerSoft
        : (selected ? c.primarySoft : c.surfaceSubtle);
    final fg = urgent ? c.danger : (selected ? c.primary : c.textPrimary);
    final border = selected
        ? (urgent ? c.danger : c.primary)
        : (urgent ? c.danger.withValues(alpha: 0.45) : c.border);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$count',
                style: TextStyle(
                  color: fg,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: urgent ? c.danger : c.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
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

import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/city_report.dart';
import 'platform_image.dart';
import 'report_status_style.dart';

/// Community forum report card following `design.md` Section 5 with a clean
/// forum-first visual hierarchy:
/// - Optional full-width pinned announcement ribbon at the top
/// - Author header with avatar, uploader name, relative timestamp (with exact
///   date tooltip), and top-right [StatusBadge]
/// - Crisp typography jump for title + excerpt
/// - Media-first 16:9 photo frame when a photo exists (clean text-only layout
///   when no photo is attached, avoiding repetitive placeholder icons)
/// - Compact context line: category badge, severity indicator, location/distance
/// - 3-step civic officer progress strip when assigned
/// - Inline latest-comment preview when discussion exists
/// - Tactile pill action footer (animated Upvote pill, Comment pill, Share)
class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.report,
    required this.onTap,
    this.onVote,
    this.onCommentTap,
    this.onShare,
    this.distanceMeters,
  });

  final CityReport report;
  final VoidCallback onTap;
  final VoidCallback? onVote;
  final VoidCallback? onCommentTap;
  final VoidCallback? onShare;
  final double? distanceMeters;

  bool get _hasPhoto =>
      report.photoPath != null && report.photoPath!.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final borderColor = report.isPinned
        ? c.primary.withValues(alpha: 0.45)
        : c.border;

    final locationText = distanceMeters == null
        ? report.address
        : '${report.address} · ${formatDistanceMeters(distanceMeters!)}';

    final latestComment = report.comments.isNotEmpty
        ? report.comments.last
        : null;

    return RepaintBoundary(
      child: Card(
        margin: const EdgeInsets.only(bottom: KotaKuLayout.cardGap),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
          side: BorderSide(color: borderColor, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (report.isPinned) _PinnedRibbon(shortCode: report.shortCode),
              Padding(
                padding: const EdgeInsets.all(KotaKuLayout.cardPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _AuthorStatusHeader(report: report),
                    const SizedBox(height: 10),
                    Text(
                      report.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 16,
                        letterSpacing: -0.2,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      report.description,
                      maxLines: _hasPhoto ? 2 : 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 13.5,
                        height: 1.44,
                      ),
                    ),
                    if (_hasPhoto) ...[
                      const SizedBox(height: 10),
                      _ReportMediaFrame(report: report),
                    ],
                    const SizedBox(height: 10),
                    _ContextMetadataRow(
                      category: report.category,
                      severity: report.severity,
                      locationText: locationText,
                    ),
                    if (report.assignment != null) ...[
                      const SizedBox(height: 10),
                      _OfficerProgressStrip(
                        reportStatus: report.status,
                        assignment: report.assignment!,
                      ),
                    ],
                    if (latestComment != null) ...[
                      const SizedBox(height: 8),
                      _InlineCommentPreview(
                        comment: latestComment,
                        totalComments: report.effectiveCommentsCount,
                        onTap: onCommentTap ?? onTap,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Divider(
                      height: 1,
                      color: c.border.withValues(alpha: 0.75),
                    ),
                    const SizedBox(height: 8),
                    _EngagementFooter(
                      report: report,
                      onVote: onVote,
                      onCommentTap: onCommentTap ?? onTap,
                      onShare: onShare,
                      onOpenDetail: onTap,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinnedRibbon extends StatelessWidget {
  const _PinnedRibbon({required this.shortCode});

  final String shortCode;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: KotaKuLayout.cardPadding,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: c.primarySoft,
        border: Border(
          bottom: BorderSide(
            color: c.primary.withValues(alpha: 0.18),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.push_pin_rounded, size: 13, color: c.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Disematkan oleh Admin',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            shortCode,
            style: TextStyle(
              color: c.primary.withValues(alpha: 0.8),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthorStatusHeader extends StatelessWidget {
  const _AuthorStatusHeader({required this.report});

  final CityReport report;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final exactDate = formatReportDateTime(report.createdAt);
    final relativeTime = formatReportTimeAgo(report.createdAt);
    final scaledBody = MediaQuery.textScalerOf(context).scale(14);

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackStatus = scaledBody >= 22 || constraints.maxWidth < 260;

        final authorInfo = Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AuthorAvatar(
              name: report.displayAuthorName,
              initials: report.authorInitials,
              photoUrl: report.authorPhotoUrl,
              isAnonymous: report.isAnonymous,
              size: 38,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          report.displayAuthorName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                      ),
                      if (report.isMine && !report.isAnonymous) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: c.primarySoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Anda',
                            style: TextStyle(
                              color: c.primary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Tooltip(
                    message: exactDate,
                    child: Text(
                      relativeTime,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 12,
                        height: 1.25,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

        if (stackStatus) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              authorInfo,
              const SizedBox(height: 8),
              StatusBadge(status: report.status),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: authorInfo),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * 0.44,
              ),
              child: StatusBadge(status: report.status),
            ),
          ],
        );
      },
    );
  }
}

class _ReportMediaFrame extends StatelessWidget {
  const _ReportMediaFrame({required this.report});

  final CityReport report;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final evidenceCount = report.assignment?.evidencePhotoPaths.length ?? 0;
    final totalPhotos = 1 + evidenceCount;

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 360.0;
          final rawHeight = maxW * 9 / 16;
          final boundedHeight = rawHeight > 220 ? 220.0 : rawHeight;
          final effectiveRatio = boundedHeight > 0 ? maxW / boundedHeight : 16 / 9;

          return AspectRatio(
            aspectRatio: effectiveRatio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PlatformImage(
                  path: report.photoPath!,
                  fit: BoxFit.cover,
                  cacheWidth: 960,
                  errorBuilder: (_, _, _) => Container(
                    color: c.surfaceSubtle,
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          reportCategoryIcon(report.category),
                          size: 32,
                          color: c.textMuted,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Foto tidak tersedia',
                          style: TextStyle(color: c.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: c.border.withValues(alpha: 0.7),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ),
                if (totalPhotos > 1)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.68),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.photo_library_outlined,
                            size: 13,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$totalPhotos foto',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ContextMetadataRow extends StatelessWidget {
  const _ContextMetadataRow({
    required this.category,
    required this.severity,
    required this.locationText,
  });

  final String category;
  final int severity;
  final String locationText;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final clamped = severity.clamp(1, 5);
    final (severityColor, severityLabel) = switch (clamped) {
      >= 5 => (
        isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
        'Darurat $clamped/5',
      ),
      4 => (
        isDark ? const Color(0xFFFDBA74) : const Color(0xFFC2410C),
        'Tinggi $clamped/5',
      ),
      3 => (
        isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
        'Sedang $clamped/5',
      ),
      2 => (
        isDark ? const Color(0xFF7DD3FC) : const Color(0xFF075985),
        'Rendah $clamped/5',
      ),
      _ => (
        isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
        'Ringan $clamped/5',
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CategoryBadge(category: category),
            Semantics(
              label: 'Tingkat keparahan $severityLabel',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: severityColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      severityLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: severityColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 15,
              color: c.primary,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                locationText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textMuted,
                  fontSize: 12.5,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OfficerProgressStrip extends StatelessWidget {
  const _OfficerProgressStrip({
    required this.reportStatus,
    required this.assignment,
  });

  final ReportStatus reportStatus;
  final OfficerAssignment assignment;

  int get _filledSteps {
    if (reportStatus == ReportStatus.done ||
        reportStatus == ReportStatus.cannotResolve ||
        assignment.status == AssignmentStatus.verified) {
      return 3;
    }
    return switch (assignment.status) {
      AssignmentStatus.pendingAcceptance => 1,
      AssignmentStatus.accepted ||
      AssignmentStatus.inProgress ||
      AssignmentStatus.awaitingVerification ||
      AssignmentStatus.needsRevision => 2,
      AssignmentStatus.verified => 3,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final brightness = Theme.of(context).brightness;
    final accent = assignment.status.foregroundColor(brightness);
    final evidenceCount = assignment.evidencePhotoPaths.length;
    final evidenceSuffix = evidenceCount > 0 ? ' · $evidenceCount bukti' : '';
    final filled = _filledSteps;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        border: Border.all(color: c.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3.5, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(assignment.status.icon, size: 14, color: accent),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Petugas: ${assignment.officerName} · ${assignment.status.label}$evidenceSuffix',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              height: 1.25,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      label: 'Progres penanganan $filled dari 3 tahap',
                      child: Row(
                        children: List.generate(3, (index) {
                          final active = index < filled;
                          return Expanded(
                            child: Container(
                              height: 3.5,
                              margin: EdgeInsets.only(right: index < 2 ? 4 : 0),
                              decoration: BoxDecoration(
                                color: active
                                    ? accent
                                    : c.border.withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineCommentPreview extends StatelessWidget {
  const _InlineCommentPreview({
    required this.comment,
    required this.totalComments,
    required this.onTap,
  });

  final ReportComment comment;
  final int totalComments;
  final VoidCallback onTap;

  String _initialsFor(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final extraCount = totalComments - 1;

    return Material(
      color: c.background,
      borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
            border: Border.all(
              color: c.border.withValues(alpha: 0.75),
              width: 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AuthorAvatar(
                name: comment.author,
                initials: _initialsFor(comment.author),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${comment.author}: ',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextSpan(
                        text: comment.message,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, height: 1.3),
                ),
              ),
              if (extraCount > 0) ...[
                const SizedBox(width: 6),
                Text(
                  '+$extraCount',
                  style: TextStyle(
                    color: c.primary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EngagementFooter extends StatefulWidget {
  const _EngagementFooter({
    required this.report,
    required this.onVote,
    required this.onCommentTap,
    required this.onShare,
    required this.onOpenDetail,
  });

  final CityReport report;
  final VoidCallback? onVote;
  final VoidCallback onCommentTap;
  final VoidCallback? onShare;
  final VoidCallback onOpenDetail;

  @override
  State<_EngagementFooter> createState() => _EngagementFooterState();
}

class _EngagementFooterState extends State<_EngagementFooter> {
  double _voteScale = 1.0;

  void _handleVoteTap() {
    if (widget.onVote == null) return;
    setState(() => _voteScale = 1.08);
    widget.onVote!();
    Future<void>.delayed(const Duration(milliseconds: 140), () {
      if (mounted) setState(() => _voteScale = 1.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final report = widget.report;
    final upvoted = report.isUpvoted;
    final compact = MediaQuery.textScalerOf(context).scale(14) >= 20;

    return Row(
      children: [
        Flexible(
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AnimatedScale(
                scale: _voteScale,
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutBack,
                child: _ActionPill(
                  icon: upvoted
                      ? Icons.thumb_up_alt_rounded
                      : Icons.thumb_up_alt_outlined,
                  label: compact
                      ? '${report.votes}'
                      : '${upvoted ? 'Didukung' : 'Dukung'} · ${report.votes}',
                  tooltip: report.isMine
                      ? 'Laporan Anda'
                      : widget.onVote == null
                      ? 'Masuk untuk mendukung'
                      : upvoted
                      ? 'Batal dukung'
                      : 'Dukung laporan',
                  selected: upvoted,
                  onTap: widget.onVote == null ? null : _handleVoteTap,
                ),
              ),
              _ActionPill(
                icon: Icons.chat_bubble_outline_rounded,
                label: '${report.effectiveCommentsCount}',
                tooltip: 'Komentar',
                onTap: widget.onCommentTap,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (widget.onShare != null)
          Semantics(
            button: true,
            label: 'Bagikan laporan',
            child: Tooltip(
              message: 'Bagikan laporan',
              child: InkWell(
                onTap: widget.onShare,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 38,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: c.surfaceSubtle,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.share_outlined,
                    size: 17,
                    color: c.textSecondary,
                  ),
                ),
              ),
            ),
          )
        else
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: c.textMuted,
          ),
      ],
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.tooltip,
    this.selected = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final bg = selected ? c.primarySoft : c.surfaceSubtle;
    final fg = selected ? c.primary : c.textSecondary;
    final border = selected
        ? c.primary.withValues(alpha: 0.45)
        : Colors.transparent;

    final pill = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      constraints: const BoxConstraints(minHeight: 38, minWidth: 44),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) {
      return Semantics(label: '$tooltip: $label', child: pill);
    }

    return Semantics(
      button: true,
      selected: selected,
      label: '$tooltip ($label)',
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: pill,
        ),
      ),
    );
  }
}

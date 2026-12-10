import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/city_report.dart';
import 'platform_image.dart';
import 'report_status_style.dart';

/// Community forum report card following `design.md` Section 5:
/// - 1 px border (teal tint when pinned), 12 dp padding, 10 dp gap
/// - Author header: profile picture/avatar, uploader name, `@username`,
///   "Anda" chip when owned, exact upload date & time + relative time
/// - Context badges: CategoryBadge, StatusBadge, SeverityBadge, PinnedBadge
/// - Content row: 88×88 dp thumbnail (with photo/evidence cue) + title,
///   description, address (with optional distance from user)
/// - Officer progress strip (when assigned) showing officer & handling stage
/// - Footer row: upvote count, comment count, report reference code
class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.report,
    required this.onTap,
    this.onVote,
    this.onCommentTap,
    this.distanceMeters,
  });

  final CityReport report;
  final VoidCallback onTap;
  final VoidCallback? onVote;
  final VoidCallback? onCommentTap;
  final double? distanceMeters;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final borderColor = report.isPinned
        ? c.primary.withValues(alpha: 0.45)
        : c.border;

    final locationText = distanceMeters == null
        ? report.address
        : '${report.address} · ${formatDistanceMeters(distanceMeters!)}';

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
          child: Padding(
            padding: const EdgeInsets.all(KotaKuLayout.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _AuthorHeader(report: report),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    CategoryBadge(category: report.category),
                    StatusBadge(status: report.status),
                    SeverityBadge(severity: report.severity),
                    if (report.isPinned) const PinnedBadge(),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ReportThumbnail(report: report),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 15,
                              height: 1.35,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            report.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 6),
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
                                  locationText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (report.assignment != null) ...[
                  const SizedBox(height: 10),
                  _AssignmentStrip(assignment: report.assignment!),
                ],
                const SizedBox(height: 10),
                Divider(height: 1, color: c.border),
                const SizedBox(height: 2),
                Row(
                  children: [
                    _MetaButton(
                      icon: report.isUpvoted
                          ? Icons.thumb_up_alt_rounded
                          : Icons.thumb_up_alt_outlined,
                      label: '${report.votes}',
                      tooltip: report.isMine
                          ? 'Laporan Anda'
                          : report.isUpvoted
                          ? 'Batal dukung'
                          : 'Dukung laporan',
                      selected: report.isUpvoted,
                      onTap: onVote,
                    ),
                    const SizedBox(width: 6),
                    _MetaButton(
                      icon: Icons.chat_bubble_outline_rounded,
                      label: '${report.effectiveCommentsCount}',
                      tooltip: 'Komentar',
                      onTap: onCommentTap ?? onTap,
                    ),
                    const Spacer(),
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              report.shortCode,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: c.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthorHeader extends StatelessWidget {
  const _AuthorHeader({required this.report});

  final CityReport report;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final exactDate = formatReportDateTime(report.createdAt);
    final relativeTime = formatReportTimeAgo(report.createdAt);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AuthorAvatar(
          name: report.displayAuthorName,
          initials: report.authorInitials,
          photoUrl: report.authorPhotoUrl,
          isAnonymous: report.isAnonymous,
          size: 36,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    report.displayAuthorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  Text(
                    report.authorHandle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      height: 1.25,
                    ),
                  ),
                  if (report.isMine && !report.isAnonymous)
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
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 12,
                    color: c.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '$exactDate · $relativeTime',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 11.5,
                        height: 1.25,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AssignmentStrip extends StatelessWidget {
  const _AssignmentStrip({required this.assignment});

  final OfficerAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final brightness = Theme.of(context).brightness;
    final accent = assignment.status.foregroundColor(brightness);
    final evidenceCount = assignment.evidencePhotoPaths.length;
    final evidenceSuffix = evidenceCount > 0 ? ' · $evidenceCount bukti' : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        border: Border.all(color: c.border, width: 1),
      ),
      child: Row(
        children: [
          Icon(assignment.status.icon, size: 14, color: accent),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Petugas: ${assignment.officerName} · ${assignment.status.label}$evidenceSuffix',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportThumbnail extends StatelessWidget {
  const _ReportThumbnail({required this.report});

  final CityReport report;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final evidenceCount = report.assignment?.evidencePhotoPaths.length ?? 0;
    final totalPhotos =
        (report.photoPath != null && report.photoPath!.isNotEmpty ? 1 : 0) +
        evidenceCount;

    return ClipRRect(
      borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      child: SizedBox(
        width: 88,
        height: 88,
        child: Stack(
          fit: StackFit.expand,
          children: [
            report.photoPath != null
                ? PlatformImage(
                    path: report.photoPath!,
                    fit: BoxFit.cover,
                    cacheWidth: 264,
                    errorBuilder: (_, _, _) => _placeholder(c),
                  )
                : _placeholder(c),
            if (totalPhotos > 0)
              Positioned(
                right: 5,
                bottom: 5,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.68),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.photo_camera_outlined,
                        size: 11,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '$totalPhotos',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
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
      ),
    );
  }

  Widget _placeholder(KotaKuColors c) {
    return Container(
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        border: Border.all(color: c.border, width: 1),
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      ),
      child: Center(
        child: Icon(
          reportCategoryIcon(report.category),
          size: 28,
          color: c.primary,
        ),
      ),
    );
  }
}

class _MetaButton extends StatelessWidget {
  const _MetaButton({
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
    final fg = selected ? c.primary : c.textMuted;

    final child = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: 40,
        minWidth: 44,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );

    if (onTap == null) {
      return Semantics(label: '$tooltip: $label', child: child);
    }

    return Semantics(
      button: true,
      label: '$tooltip ($label)',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        child: child,
      ),
    );
  }
}

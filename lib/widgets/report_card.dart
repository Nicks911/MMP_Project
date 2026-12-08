import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/city_report.dart';
import 'platform_image.dart';
import 'report_status_style.dart';

/// Compact report card following `design.md` Section 5:
/// - 1 px border (teal tint when pinned), 12 dp padding, 10 dp gap
/// - Top row: category badge + StatusBadge + PinnedBadge
/// - Middle row: 88×88 dp thumbnail (left) + title, summary, address (right)
/// - Bottom row: upvote count, comment count, relative time
class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.report,
    required this.onTap,
    this.onVote,
  });

  final CityReport report;
  final VoidCallback onTap;
  final VoidCallback? onVote;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final borderColor = report.isPinned
        ? c.primary.withValues(alpha: 0.45)
        : c.border;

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
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  CategoryBadge(category: report.category),
                  StatusBadge(status: report.status),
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
                                report.address,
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
                    tooltip: report.isUpvoted ? 'Batal dukung' : 'Dukung laporan',
                    selected: report.isUpvoted,
                    onTap: onVote,
                  ),
                  const SizedBox(width: 8),
                  _MetaButton(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: '${report.effectiveCommentsCount}',
                    tooltip: 'Komentar',
                  ),
                  const Spacer(),
                  Flexible(
                    child: Text(
                      _timeAgo(report.createdAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.textMuted, fontSize: 12),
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

class _ReportThumbnail extends StatelessWidget {
  const _ReportThumbnail({required this.report});

  final CityReport report;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      child: SizedBox(
        width: 88,
        height: 88,
        child: report.photoPath != null
            ? PlatformImage(
                path: report.photoPath!,
                fit: BoxFit.cover,
                cacheWidth: 264,
                errorBuilder: (_, _, _) => _placeholder(c),
              )
            : _placeholder(c),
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

String _timeAgo(DateTime date) {
  final difference = DateTime.now().difference(date);
  if (difference.inMinutes < 1) return 'Baru saja';
  if (difference.inMinutes < 60) return '${difference.inMinutes} mnt lalu';
  if (difference.inHours < 24) return '${difference.inHours} jam lalu';
  return '${difference.inDays} hari lalu';
}

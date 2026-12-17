import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/city_report.dart';
import 'platform_image.dart';
import 'report_status_style.dart';

/// Compact, triage-focused report card for Operator and Admin consoles.
/// Highlights report code, severity, location, optional thumbnail, officer
/// assignment progress, and role-specific [footerActions] without social feed
/// clutter.
class OperationalReportCard extends StatelessWidget {
  const OperationalReportCard({
    super.key,
    required this.report,
    required this.onTap,
    this.distanceMeters,
    this.footerActions = const [],
  });

  final CityReport report;
  final VoidCallback onTap;
  final double? distanceMeters;
  final List<Widget> footerActions;

  bool get _hasPhoto =>
      report.photoPath != null && report.photoPath!.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final assignment = report.assignment;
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
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: c.surfaceSubtle,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '#${report.shortCode}',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    if (report.isPinned) const PinnedBadge(),
                    Tooltip(
                      message: formatReportDateTime(report.createdAt),
                      child: Text(
                        formatReportTimeAgo(report.createdAt),
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                              height: 1.3,
                              fontWeight: FontWeight.w700,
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
                        ],
                      ),
                    ),
                    if (_hasPhoto) ...[
                      const SizedBox(width: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: PlatformImage(
                          path: report.photoPath!.trim(),
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                          cacheWidth: 192,
                          cacheHeight: 192,
                          errorBuilder: (_, _, _) => Container(
                            width: 64,
                            height: 64,
                            color: c.surfaceSubtle,
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.broken_image_outlined,
                              size: 20,
                              color: c.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusBadge(status: report.status),
                    SeverityBadge(severity: report.severity),
                    CategoryBadge(category: report.category),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: c.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        locationText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.textMuted, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                if (assignment != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: c.surfaceSubtle,
                      borderRadius: BorderRadius.circular(
                        KotaKuLayout.radiusChip,
                      ),
                      border: Border.all(color: c.border),
                    ),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(
                          Icons.engineering_outlined,
                          size: 14,
                          color: c.primary,
                        ),
                        Text(
                          assignment.officerName,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        AssignmentStatusBadge(status: assignment.status),
                        AssignmentPriorityBadge(priority: assignment.priority),
                      ],
                    ),
                  ),
                ],
                if (footerActions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Divider(height: 1, thickness: 1, color: c.border),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: footerActions,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

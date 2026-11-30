import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/city_report.dart';

/// Shared visual styling for public report statuses from `design.md` Section 2.
/// Always pairs background color + icon + text label (WCAG & color-blind safe).
extension ReportStatusStyle on ReportStatus {
  /// Foreground / accent color (light mode baseline, used for map markers too).
  Color get color => switch (this) {
    ReportStatus.reported => const Color(0xFF075985),
    ReportStatus.inProgress => const Color(0xFF92400E),
    ReportStatus.done => const Color(0xFF166534),
    ReportStatus.cannotResolve => const Color(0xFF334155),
  };

  Color backgroundColor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (this) {
      ReportStatus.reported =>
        isDark ? const Color(0xFF0C2D48) : const Color(0xFFE0F2FE),
      ReportStatus.inProgress =>
        isDark ? const Color(0xFF3B2A0C) : const Color(0xFFFEF3C7),
      ReportStatus.done =>
        isDark ? const Color(0xFF10321E) : const Color(0xFFDCFCE7),
      ReportStatus.cannotResolve =>
        isDark ? const Color(0xFF25303D) : const Color(0xFFF1F5F9),
    };
  }

  Color foregroundColor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (this) {
      ReportStatus.reported =>
        isDark ? const Color(0xFF7DD3FC) : const Color(0xFF075985),
      ReportStatus.inProgress =>
        isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
      ReportStatus.done =>
        isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
      ReportStatus.cannotResolve =>
        isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
    };
  }

  IconData get icon => switch (this) {
    ReportStatus.reported => Icons.campaign_rounded,
    ReportStatus.inProgress => Icons.engineering_rounded,
    ReportStatus.done => Icons.check_circle_rounded,
    ReportStatus.cannotResolve => Icons.block_rounded,
  };
}

/// Reusable status pill from `design.md` Section 5:
/// padding 8×4 dp, radius 8 dp, 14 dp icon + 12 sp semibold label.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final bg = status.backgroundColor(brightness);
    final fg = status.foregroundColor(brightness);

    return Semantics(
      label: 'Status ${status.label}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(status.icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                status.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact category badge with icon and label (`radius: 8 dp`).
class CategoryBadge extends StatelessWidget {
  const CategoryBadge({super.key, required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            reportCategoryIcon(category),
            size: 14,
            color: c.textSecondary,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              category,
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

/// Compact pinned indicator (`design.md` Section 5 & 6.2 #6).
class PinnedBadge extends StatelessWidget {
  const PinnedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.primarySoft,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.push_pin_rounded, size: 13, color: c.primary),
          const SizedBox(width: 4),
          Text(
            'Disematkan',
            style: TextStyle(
              color: c.primary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

/// Icon used for a report category on cards and map markers.
IconData reportCategoryIcon(String category) {
  return switch (category) {
    'Jalan' => Icons.add_road_rounded,
    'Sampah' => Icons.delete_outline_rounded,
    'Banjir & Drainase' => Icons.water_drop_outlined,
    'Lampu Jalan' => Icons.lightbulb_outline_rounded,
    'Fasilitas Umum' => Icons.apartment_rounded,
    'Pohon Tumbang' => Icons.park_outlined,
    _ => Icons.report_problem_outlined,
  };
}

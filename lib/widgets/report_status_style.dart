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

/// Visual tokens for internal Petugas assignment status (`design.md` Section 2).
extension AssignmentStatusStyle on AssignmentStatus {
  Color backgroundColor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (this) {
      AssignmentStatus.pendingAcceptance =>
        isDark ? const Color(0xFF25303D) : const Color(0xFFF1F5F9),
      AssignmentStatus.accepted =>
        isDark ? const Color(0xFF0C2D48) : const Color(0xFFE0F2FE),
      AssignmentStatus.inProgress =>
        isDark ? const Color(0xFF3B2A0C) : const Color(0xFFFEF3C7),
      AssignmentStatus.awaitingVerification =>
        isDark ? const Color(0xFF2E1D4E) : const Color(0xFFEDE9FE),
      AssignmentStatus.needsRevision =>
        isDark ? const Color(0xFF3B181A) : const Color(0xFFFEE2E2),
      AssignmentStatus.verified =>
        isDark ? const Color(0xFF10321E) : const Color(0xFFDCFCE7),
    };
  }

  Color foregroundColor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (this) {
      AssignmentStatus.pendingAcceptance =>
        isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
      AssignmentStatus.accepted =>
        isDark ? const Color(0xFF7DD3FC) : const Color(0xFF075985),
      AssignmentStatus.inProgress =>
        isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
      AssignmentStatus.awaitingVerification =>
        isDark ? const Color(0xFFDDD6FE) : const Color(0xFF5B21B6),
      AssignmentStatus.needsRevision =>
        isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
      AssignmentStatus.verified =>
        isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
    };
  }

  IconData get icon => switch (this) {
    AssignmentStatus.pendingAcceptance => Icons.mark_email_unread_outlined,
    AssignmentStatus.accepted => Icons.thumb_up_alt_outlined,
    AssignmentStatus.inProgress => Icons.construction_rounded,
    AssignmentStatus.awaitingVerification => Icons.hourglass_top_rounded,
    AssignmentStatus.needsRevision => Icons.error_outline_rounded,
    AssignmentStatus.verified => Icons.verified_outlined,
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

/// Reusable internal assignment status pill for Petugas & Operator screens.
class AssignmentStatusBadge extends StatelessWidget {
  const AssignmentStatusBadge({super.key, required this.status});

  final AssignmentStatus status;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final bg = status.backgroundColor(brightness);
    final fg = status.foregroundColor(brightness);

    return Semantics(
      label: 'Status tugas ${status.label}',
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

/// Priority badge for Petugas tasks (`Rendah / Sedang / Tinggi`).
class AssignmentPriorityBadge extends StatelessWidget {
  const AssignmentPriorityBadge({super.key, required this.priority});

  final AssignmentPriority priority;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (bg, fg) = switch (priority) {
      AssignmentPriority.low => (
        isDark ? const Color(0xFF25303D) : const Color(0xFFF1F5F9),
        isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
      ),
      AssignmentPriority.medium => (
        isDark ? const Color(0xFF3B2A0C) : const Color(0xFFFEF3C7),
        isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
      ),
      AssignmentPriority.high => (
        isDark ? const Color(0xFF3B181A) : const Color(0xFFFEE2E2),
        isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.flag_outlined, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            'Prioritas ${priority.label}',
            style: TextStyle(
              color: fg,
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

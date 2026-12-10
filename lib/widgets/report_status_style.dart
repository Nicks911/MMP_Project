import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../models/city_report.dart';
import 'platform_image.dart';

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
          Flexible(
            child: Text(
              'Prioritas ${priority.label}',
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
          Flexible(
            child: Text(
              'Disematkan',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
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

/// Color-coded severity pill (WCAG & color-blind safe with icon + label).
class SeverityBadge extends StatelessWidget {
  const SeverityBadge({super.key, required this.severity});

  final int severity;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final clamped = severity.clamp(1, 5);
    final (bg, fg, icon, label) = switch (clamped) {
      >= 5 => (
        isDark ? const Color(0xFF3F1518) : const Color(0xFFFEE2E2),
        isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
        Icons.warning_amber_rounded,
        'Darurat $clamped/5',
      ),
      4 => (
        isDark ? const Color(0xFF3F1D10) : const Color(0xFFFFEDD5),
        isDark ? const Color(0xFFFDBA74) : const Color(0xFF9A3412),
        Icons.priority_high_rounded,
        'Tinggi $clamped/5',
      ),
      3 => (
        isDark ? const Color(0xFF3B2A0C) : const Color(0xFFFEF3C7),
        isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
        Icons.error_outline_rounded,
        'Sedang $clamped/5',
      ),
      2 => (
        isDark ? const Color(0xFF152A36) : const Color(0xFFE0F2FE),
        isDark ? const Color(0xFF7DD3FC) : const Color(0xFF075985),
        Icons.info_outline_rounded,
        'Rendah $clamped/5',
      ),
      _ => (
        isDark ? const Color(0xFF10321E) : const Color(0xFFDCFCE7),
        isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
        Icons.info_outline_rounded,
        'Ringan $clamped/5',
      ),
    };

    return Semantics(
      label: 'Tingkat keparahan $label',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Circular uploader avatar supporting network/local profile picture,
/// deterministic soft-tinted initials, or anonymous masked icon.
class AuthorAvatar extends StatelessWidget {
  const AuthorAvatar({
    super.key,
    required this.name,
    required this.initials,
    this.photoUrl,
    this.isAnonymous = false,
    this.size = 36,
  });

  final String name;
  final String initials;
  final String? photoUrl;
  final bool isAnonymous;
  final double size;

  static const _lightPalette = <(Color, Color)>[
    (Color(0xFFE0F2F1), Color(0xFF0F6E6E)),
    (Color(0xFFE0F2FE), Color(0xFF075985)),
    (Color(0xFFFEF3C7), Color(0xFF92400E)),
    (Color(0xFFDCFCE7), Color(0xFF166534)),
    (Color(0xFFEDE9FE), Color(0xFF5B21B6)),
    (Color(0xFFFFE4E6), Color(0xFF9F1239)),
  ];

  static const _darkPalette = <(Color, Color)>[
    (Color(0xFF123438), Color(0xFF5EEAD4)),
    (Color(0xFF0C2D48), Color(0xFF7DD3FC)),
    (Color(0xFF3B2A0C), Color(0xFFFCD34D)),
    (Color(0xFF10321E), Color(0xFF86EFAC)),
    (Color(0xFF2E1D4E), Color(0xFFDDD6FE)),
    (Color(0xFF3F1623), Color(0xFFFDA4AF)),
  ];

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    if (isAnonymous) {
      return Semantics(
        label: 'Foto profil anonim',
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c.surfaceSubtle,
            border: Border.all(color: c.border, width: 1),
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.visibility_off_outlined,
            size: size * 0.48,
            color: c.textMuted,
          ),
        ),
      );
    }

    final cleanPhoto = photoUrl?.trim();
    if (cleanPhoto != null && cleanPhoto.isNotEmpty) {
      return Semantics(
        label: 'Foto profil $name',
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.border, width: 1),
          ),
          child: ClipOval(
            child: PlatformImage(
              path: cleanPhoto,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: (size * 3).round(),
              errorBuilder: (_, _, _) => _buildInitials(context),
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: 'Avatar $name',
      child: _buildInitials(context),
    );
  }

  Widget _buildInitials(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = isDark ? _darkPalette : _lightPalette;
    final hash = name.codeUnits.fold<int>(0, (acc, unit) => acc * 31 + unit);
    final (bg, fg) = palette[hash.abs() % palette.length];

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bg,
        border: Border.all(color: fg.withValues(alpha: 0.22), width: 1),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: fg,
          fontSize: size * 0.37,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          height: 1.0,
        ),
      ),
    );
  }
}

const _indonesianShortMonths = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Formats a report timestamp as `dd MMM yyyy, HH:mm` (e.g. `10 Des 2026, 10:53`).
String formatReportDateTime(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = _indonesianShortMonths[date.month - 1];
  final year = date.year;
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '$day $month $year, $hour:$minute';
}

/// Formats relative elapsed time in Indonesian (e.g. `2 jam lalu`).
String formatReportTimeAgo(DateTime date, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final difference = reference.difference(date);
  if (difference.inMinutes < 1) return 'Baru saja';
  if (difference.inMinutes < 60) return '${difference.inMinutes} mnt lalu';
  if (difference.inHours < 24) return '${difference.inHours} jam lalu';
  if (difference.inDays < 30) return '${difference.inDays} hari lalu';
  final months = (difference.inDays / 30).floor();
  return '$months bln lalu';
}

/// Formats distance in meters concisely (e.g. `420 m` or `1,4 km`).
String formatDistanceMeters(double meters) {
  if (meters < 1000) {
    return '${meters.round()} m';
  }
  final km = meters / 1000.0;
  return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
}

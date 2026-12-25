import 'package:flutter/material.dart';

/// Layout, spacing, radius, and typography tokens from `design.md`.
abstract final class KotaKuLayout {
  static const double gridUnit = 4;
  static const double screenPaddingX = 16;
  static const double sectionGap = 20;
  static const double cardPadding = 14;
  static const double cardGap = 12;
  static const double radiusCard = 14;
  static const double radiusButton = 10;
  static const double radiusChip = 8;
  static const double radiusInput = 10;
  static const double minTouchTarget = 48;
  static const double forumMaxWidth = 680;
  static const double compactMaxWidth = 600;
  static const double expandedMinWidth = 840;
  static const double desktopSidebarMinWidth = 1100;
  static const double contentMaxWidth = 840;
  static const double wideMaxWidth = 1120;
  static const double chatMaxWidth = 820;
  static const double authMaxWidth = 460;
  static const String fontPrimary = 'PlusJakartaSans';
}

/// Semantic Light & Dark color tokens from `design.md` Section 2.
@immutable
class KotaKuColors extends ThemeExtension<KotaKuColors> {
  const KotaKuColors({
    required this.background,
    required this.surface,
    required this.surfaceSubtle,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.primary,
    required this.primaryHover,
    required this.primarySoft,
    required this.onPrimary,
    required this.danger,
    required this.dangerSoft,
    required this.warningBg,
    required this.warningFg,
  });

  final Color background;
  final Color surface;
  final Color surfaceSubtle;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color primary;
  final Color primaryHover;
  final Color primarySoft;
  final Color onPrimary;
  final Color danger;
  final Color dangerSoft;
  final Color warningBg;
  final Color warningFg;

  static const light = KotaKuColors(
    background: Color(0xFFF7F9FB),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFEEF2F6),
    border: Color(0xFFD8E0E8),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF64748B),
    primary: Color(0xFF0F6E6E),
    primaryHover: Color(0xFF0B5555),
    primarySoft: Color(0xFFE6F4F4),
    onPrimary: Color(0xFFFFFFFF),
    danger: Color(0xFFB91C1C),
    dangerSoft: Color(0xFFFEE2E2),
    warningBg: Color(0xFFFEF3C7),
    warningFg: Color(0xFF92400E),
  );

  static const dark = KotaKuColors(
    background: Color(0xFF0F1419),
    surface: Color(0xFF171E26),
    surfaceSubtle: Color(0xFF222C37),
    border: Color(0xFF2E3A47),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFFCBD5E1),
    textMuted: Color(0xFF94A3B8),
    primary: Color(0xFF2DD4BF),
    primaryHover: Color(0xFF14B8A6),
    primarySoft: Color(0xFF133638),
    onPrimary: Color(0xFF062424),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF3B181A),
    warningBg: Color(0xFF3B2A0C),
    warningFg: Color(0xFFFCD34D),
  );

  static KotaKuColors of(BuildContext context) {
    return Theme.of(context).extension<KotaKuColors>() ??
        (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  @override
  KotaKuColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceSubtle,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? primary,
    Color? primaryHover,
    Color? primarySoft,
    Color? onPrimary,
    Color? danger,
    Color? dangerSoft,
    Color? warningBg,
    Color? warningFg,
  }) {
    return KotaKuColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      warningBg: warningBg ?? this.warningBg,
      warningFg: warningFg ?? this.warningFg,
    );
  }

  @override
  KotaKuColors lerp(ThemeExtension<KotaKuColors>? other, double t) {
    if (other is! KotaKuColors) return this;
    return KotaKuColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      warningFg: Color.lerp(warningFg, other.warningFg, t)!,
    );
  }
}

/// Builds a Material 3 [ThemeData] strictly aligned with `design.md`.
ThemeData buildKotaKuTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final c = isDark ? KotaKuColors.dark : KotaKuColors.light;

  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: c.primary,
    onPrimary: c.onPrimary,
    primaryContainer: c.primarySoft,
    onPrimaryContainer: c.primary,
    secondary: c.primary,
    onSecondary: c.onPrimary,
    secondaryContainer: c.primarySoft,
    onSecondaryContainer: c.primary,
    tertiary: c.textSecondary,
    onTertiary: c.surface,
    error: c.danger,
    onError: isDark ? const Color(0xFF1F080A) : Colors.white,
    errorContainer: c.dangerSoft,
    onErrorContainer: c.danger,
    surface: c.surface,
    onSurface: c.textPrimary,
    onSurfaceVariant: c.textSecondary,
    surfaceContainerLowest: c.surface,
    surfaceContainerLow: c.background,
    surfaceContainer: c.surfaceSubtle,
    surfaceContainerHigh: c.surfaceSubtle,
    surfaceContainerHighest: c.surfaceSubtle,
    outline: c.border,
    outlineVariant: c.border,
    shadow: Colors.transparent,
    scrim: Colors.black54,
    inverseSurface: c.textPrimary,
    onInverseSurface: c.surface,
    inversePrimary: c.primary,
  );

  final textTheme = TextTheme(
    titleLarge: TextStyle(
      fontFamily: KotaKuLayout.fontPrimary,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.25,
      height: 1.3,
      color: c.textPrimary,
    ),
    titleMedium: TextStyle(
      fontFamily: KotaKuLayout.fontPrimary,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      height: 1.35,
      color: c.textPrimary,
    ),
    titleSmall: TextStyle(
      fontFamily: KotaKuLayout.fontPrimary,
      fontSize: 15,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.15,
      height: 1.35,
      color: c.textPrimary,
    ),
    bodyLarge: TextStyle(
      fontFamily: KotaKuLayout.fontPrimary,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.5,
      color: c.textPrimary,
    ),
    bodyMedium: TextStyle(
      fontFamily: KotaKuLayout.fontPrimary,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.5,
      color: c.textPrimary,
    ),
    bodySmall: TextStyle(
      fontFamily: KotaKuLayout.fontPrimary,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.35,
      color: c.textMuted,
    ),
    labelLarge: TextStyle(
      fontFamily: KotaKuLayout.fontPrimary,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: c.textPrimary,
    ),
    labelMedium: TextStyle(
      fontFamily: KotaKuLayout.fontPrimary,
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.3,
      color: c.textSecondary,
    ),
    labelSmall: TextStyle(
      fontFamily: KotaKuLayout.fontPrimary,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 1.35,
      color: c.textMuted,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: KotaKuLayout.fontPrimary,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: c.background,
    textTheme: textTheme,
    extensions: [c],
    materialTapTargetSize: MaterialTapTargetSize.padded,
    appBarTheme: AppBarTheme(
      backgroundColor: c.surface,
      foregroundColor: c.textPrimary,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: KotaKuLayout.fontPrimary,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        height: 1.3,
        color: c.textPrimary,
      ),
      shape: Border(bottom: BorderSide(color: c.border, width: 1)),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
        side: BorderSide(color: c.border, width: 1),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: c.border,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surfaceSubtle,
      hintStyle: TextStyle(color: c.textMuted, fontSize: 14),
      labelStyle: TextStyle(color: c.textSecondary, fontSize: 14),
      prefixIconColor: c.textMuted,
      suffixIconColor: c.textMuted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusInput),
        borderSide: BorderSide(color: c.border, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusInput),
        borderSide: BorderSide(color: c.border, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusInput),
        borderSide: BorderSide(color: c.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusInput),
        borderSide: BorderSide(color: c.danger, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusInput),
        borderSide: BorderSide(color: c.danger, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        elevation: 0,
        minimumSize: const Size(KotaKuLayout.minTouchTarget, KotaKuLayout.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
        ),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        elevation: 0,
        foregroundColor: c.textPrimary,
        minimumSize: const Size(KotaKuLayout.minTouchTarget, KotaKuLayout.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        side: BorderSide(color: c.border, width: 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
        ),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.primary,
        minimumSize: const Size(KotaKuLayout.minTouchTarget, KotaKuLayout.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
        ),
        textStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 44)),
        side: WidgetStatePropertyAll(BorderSide(color: c.border, width: 1)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
          ),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return c.primarySoft;
          return c.surface;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return c.primary;
          return c.textSecondary;
        }),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.surfaceSubtle,
      selectedColor: c.primarySoft,
      disabledColor: c.surfaceSubtle,
      side: BorderSide(color: c.border, width: 1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      ),
      labelStyle: TextStyle(
        color: c.textSecondary,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      secondaryLabelStyle: TextStyle(
        color: c.primary,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: c.primarySoft,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      ),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? c.primary : c.textMuted,
          size: 24,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? c.primary : c.textMuted,
        );
      }),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.primary,
      foregroundColor: c.onPrimary,
      elevation: 1,
      highlightElevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
      ),
      extendedTextStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
        side: BorderSide(color: c.border, width: 1),
      ),
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: c.textPrimary,
      ),
      contentTextStyle: TextStyle(
        fontSize: 14,
        height: 1.5,
        color: c.textSecondary,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(KotaKuLayout.radiusCard),
        ),
        side: BorderSide(color: c.border, width: 1),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark ? c.surfaceSubtle : c.textPrimary,
      contentTextStyle: TextStyle(
        color: isDark ? c.textPrimary : Colors.white,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
      ),
    ),
    listTileTheme: ListTileThemeData(
      minTileHeight: 52,
      iconColor: c.textSecondary,
      titleTextStyle: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: c.textPrimary,
      ),
      subtitleTextStyle: TextStyle(
        fontSize: 12,
        color: c.textMuted,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return c.onPrimary;
        return c.textMuted;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return c.primary;
        return c.surfaceSubtle;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.transparent;
        return c.border;
      }),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusCard),
        side: BorderSide(color: c.border, width: 1),
      ),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'fair_colors.dart';
import 'fair_typography.dart';

/// Minimalist black & white Material 3 themes.
///
/// Light mode: pure white surfaces, near-black primary actions.
/// Dark mode: near-black surfaces, near-white primary actions.
///
/// Semantic pastels (success, warning, info, danger) provide the only color
/// accents — no brand hue competes with the clean monochrome chrome.
///
/// Outdoor legibility: all text/background pairings ≥ WCAG AA (4.5:1).
class FairTheme {
  FairTheme._();

  static ThemeData light({bool highContrast = false}) =>
      _build(Brightness.light, highContrast: highContrast);
  static ThemeData dark({bool highContrast = false}) =>
      _build(Brightness.dark, highContrast: highContrast);

  static ThemeData _build(Brightness brightness, {bool highContrast = false}) {
    final isDark = brightness == Brightness.dark;

    // ── Color scheme ────────────────────────────────────────────────────────
    final scheme = ColorScheme(
      brightness: brightness,

      // Primary = near-black / near-white (inverts between modes)
      primary: isDark ? FairColors.brandWhite : FairColors.brandBlack,
      onPrimary: isDark ? FairColors.brandBlack : FairColors.brandWhite,
      primaryContainer: isDark
          ? FairColors.gray800
          : FairColors.gray100,
      onPrimaryContainer: isDark ? FairColors.brandWhite : FairColors.brandBlack,

      // Secondary = medium gray (for less-prominent actions)
      secondary: isDark ? FairColors.gray400 : FairColors.gray600,
      onSecondary: isDark ? FairColors.brandBlack : FairColors.brandWhite,
      secondaryContainer: isDark ? FairColors.gray800 : FairColors.gray100,
      onSecondaryContainer: isDark ? FairColors.gray200 : FairColors.gray700,

      // Tertiary = info blue (for links, highlights)
      tertiary: FairColors.info,
      onTertiary: Colors.white,
      tertiaryContainer: FairColors.infoLight,
      onTertiaryContainer: FairColors.infoDark,

      // Error = danger
      error: FairColors.danger,
      onError: Colors.white,
      errorContainer: FairColors.dangerLight,
      onErrorContainer: FairColors.dangerDark,

      // Surfaces — true white / true near-black
      surface: isDark ? FairColors.nearBlack : FairColors.white,
      onSurface: isDark ? FairColors.inkDark : FairColors.ink,

      surfaceContainerLowest: isDark
          ? const Color(0xFF050505)
          : FairColors.white,
      surfaceContainerLow: isDark
          ? const Color(0xFF111111)
          : FairColors.gray50,
      surfaceContainer: isDark
          ? FairColors.cardDark
          : FairColors.white,
      surfaceContainerHigh: isDark
          ? const Color(0xFF1E1E1E)
          : FairColors.gray100,
      surfaceContainerHighest: isDark
          ? const Color(0xFF242424)
          : FairColors.gray200,

      onSurfaceVariant: highContrast
          ? (isDark ? FairColors.inkDark : FairColors.ink)
          : (isDark ? FairColors.inkDarkSoft : FairColors.inkSoft),

      // Outlines — barely-there in light, subtle in dark
      outline: highContrast
          ? (isDark ? FairColors.inkDark : FairColors.ink)
          : (isDark ? FairColors.gray700 : FairColors.gray300),
      outlineVariant: highContrast
          ? (isDark ? FairColors.inkDark : FairColors.ink)
          : (isDark ? FairColors.lineDark : FairColors.lineLight),

      shadow: FairColors.brandBlack,
      scrim: Colors.black.withValues(alpha: 0.6),

      // Inverse — used by SnackBar
      inverseSurface: isDark ? FairColors.white : FairColors.gray900,
      onInverseSurface: isDark ? FairColors.ink : FairColors.inkDark,
      inversePrimary: isDark ? FairColors.brandBlack : FairColors.brandWhite,
    );

    final textTheme = FairTypography.textTheme(brightness);

    // System UI overlay: dark icons on white, light icons on black
    final systemOverlayStyle = isDark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      splashFactory: InkSparkle.splashFactory,
      materialTapTargetSize: MaterialTapTargetSize.padded,

      // ── App bar ─────────────────────────────────────────────────────────
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: systemOverlayStyle,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        centerTitle: false,
      ),

      // ── Cards — clean white in light, elevated dark in dark ─────────────
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),

      // ── Chips ───────────────────────────────────────────────────────────
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        selectedColor: scheme.primaryContainer,
        labelStyle: textTheme.labelLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w500,
        ),
        side: BorderSide(color: scheme.outlineVariant),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),

      // ── Filled button — solid black / white ─────────────────────────────
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ),

      // ── Outlined button ─────────────────────────────────────────────────
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: BorderSide(color: scheme.outline, width: 1.5),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w500,
            letterSpacing: 0.2,
          ),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(64, 52),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size(48, 48),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
      ),

      // ── Input ───────────────────────────────────────────────────────────
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(
            horizontal: 16, vertical: 14),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),

      // ── Bottom navigation ────────────────────────────────────────────────
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(
          textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
          size: 26,
        )),
        height: 72,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),

      // ── Snack bar ────────────────────────────────────────────────────────
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
      ),
      iconTheme: IconThemeData(color: scheme.onSurface, size: 24),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        contentPadding: const EdgeInsets.symmetric(
            horizontal: 16, vertical: 8),
        minVerticalPadding: 12,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainer,
        showDragHandle: true,
        dragHandleColor: scheme.outlineVariant,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}

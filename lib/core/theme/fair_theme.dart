import 'package:flutter/material.dart';

import 'fair_colors.dart';
import 'fair_typography.dart';

/// Builds the app's light + dark Material 3 themes from the Minnesota palette.
class FairTheme {
  FairTheme._();

  static ThemeData light({bool highContrast = false}) =>
      _build(Brightness.light, highContrast: highContrast);
  static ThemeData dark({bool highContrast = false}) =>
      _build(Brightness.dark, highContrast: highContrast);

  static ThemeData _build(Brightness brightness, {bool highContrast = false}) {
    final isDark = brightness == Brightness.dark;
    // High-contrast: bump body text to pure black/white and tighten the two
    // outline tokens up to onSurface so card edges, dividers, and input
    // borders read crisply against backgrounds.
    final onSurfaceBase = isDark ? Colors.white : FairColors.ink;
    final onSurface = highContrast
        ? (isDark ? Colors.white : Colors.black)
        : onSurfaceBase;
    final outline = highContrast
        ? onSurface
        : (isDark ? FairColors.nightLine : FairColors.hayline);
    final outlineVariant = highContrast
        ? onSurface
        : (isDark ? const Color(0xFF20262E) : const Color(0xFFEAE2CB));

    final scheme = ColorScheme(
      brightness: brightness,
      primary: FairColors.barnRed,
      onPrimary: Colors.white,
      primaryContainer:
          isDark ? FairColors.barnRedDark : FairColors.barnRedLight,
      onPrimaryContainer: isDark ? Colors.white : FairColors.barnRedDark,
      secondary: FairColors.lakeBlue,
      onSecondary: Colors.white,
      secondaryContainer:
          isDark ? FairColors.lakeBlueDark : FairColors.lakeBlueLight,
      onSecondaryContainer: isDark ? Colors.white : FairColors.lakeBlueDark,
      tertiary: FairColors.cornYellow,
      onTertiary: FairColors.ink,
      tertiaryContainer:
          isDark ? FairColors.cornYellowDark : FairColors.cornYellowLight,
      onTertiaryContainer: FairColors.ink,
      error: FairColors.danger,
      onError: Colors.white,
      surface: isDark ? FairColors.nightSky : FairColors.cream,
      onSurface: onSurface,
      surfaceContainerLowest:
          isDark ? const Color(0xFF0B0E12) : FairColors.paper,
      surfaceContainerLow:
          isDark ? const Color(0xFF14181E) : const Color(0xFFFCF8EE),
      surfaceContainer: isDark ? FairColors.nightCard : FairColors.paper,
      surfaceContainerHigh:
          isDark ? const Color(0xFF1F252E) : const Color(0xFFF5EFE0),
      surfaceContainerHighest:
          isDark ? const Color(0xFF263038) : const Color(0xFFEFE6CE),
      onSurfaceVariant: highContrast
          ? onSurface
          : (isDark ? const Color(0xFFCBD3DD) : FairColors.inkSoft),
      outline: outline,
      outlineVariant: outlineVariant,
      shadow: Colors.black,
      scrim: Colors.black54,
      inverseSurface: isDark ? FairColors.cream : FairColors.nightSky,
      onInverseSurface: isDark ? FairColors.ink : Colors.white,
      inversePrimary: FairColors.cornYellow,
    );

    final textTheme = FairTypography.textTheme(brightness);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      splashFactory: InkSparkle.splashFactory,
      // ↓ Accessibility: large hit targets, generous touch padding.
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        titleTextStyle: textTheme.titleLarge,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        selectedColor: scheme.primaryContainer,
        labelStyle:
            textTheme.labelLarge?.copyWith(color: scheme.onSurface),
        side: BorderSide(color: scheme.outlineVariant),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(64, 52),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          side: BorderSide(color: scheme.outline),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: textTheme.bodyMedium
            ?.copyWith(color: scheme.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(
          textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
            size: 28,
          ),
        ),
        height: 76,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle:
            textTheme.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      dividerTheme:
          DividerThemeData(color: scheme.outlineVariant, thickness: 1),
      iconTheme: IconThemeData(color: scheme.onSurface, size: 24),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        textColor: scheme.onSurface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        minVerticalPadding: 12,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainer,
        showDragHandle: true,
        dragHandleColor: scheme.outline,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}

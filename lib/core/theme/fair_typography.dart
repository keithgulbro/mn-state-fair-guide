import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'fair_colors.dart';

/// Typography pairing:
///   - **Display / headlines**: `Fraunces` — a warm, slightly playful serif that
///     evokes vintage Americana / fair signage without being kitschy. Used
///     sparingly for big moments.
///   - **Body / UI**: `Inter` — extremely legible at small sizes, ships with
///     tabular numbers; the workhorse for everything readable.
///
/// All sizes are scaled assuming `MediaQuery.textScaler` is honored upstream,
/// so do not hard-code logical pixels in widgets — use `Theme.of(context)
/// .textTheme.xxx` everywhere.
class FairTypography {
  FairTypography._();

  static TextTheme textTheme(Brightness brightness) {
    final base =
        brightness == Brightness.dark ? Colors.white : FairColors.ink;
    final soft = brightness == Brightness.dark
        ? const Color(0xFFCBD3DD)
        : FairColors.inkSoft;

    final display = GoogleFonts.frauncesTextTheme();
    final body = GoogleFonts.interTextTheme();

    return TextTheme(
      displayLarge: display.displayLarge?.copyWith(
        fontSize: 44,
        fontWeight: FontWeight.w700,
        height: 1.08,
        letterSpacing: -0.5,
        color: base,
      ),
      displayMedium: display.displayMedium?.copyWith(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        height: 1.1,
        letterSpacing: -0.4,
        color: base,
      ),
      displaySmall: display.displaySmall?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 1.15,
        color: base,
      ),
      headlineLarge: display.headlineLarge?.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.2,
        color: base,
      ),
      headlineMedium: display.headlineMedium?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.22,
        color: base,
      ),
      headlineSmall: display.headlineSmall?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: base,
      ),
      titleLarge: body.titleLarge?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: base,
      ),
      titleMedium: body.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: base,
      ),
      titleSmall: body.titleSmall?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: base,
      ),
      bodyLarge: body.bodyLarge?.copyWith(
        fontSize: 17,
        height: 1.45,
        color: base,
      ),
      bodyMedium: body.bodyMedium?.copyWith(
        fontSize: 15,
        height: 1.45,
        color: base,
      ),
      bodySmall: body.bodySmall?.copyWith(
        fontSize: 13,
        height: 1.4,
        color: soft,
      ),
      labelLarge: body.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: base,
      ),
      labelMedium: body.labelMedium?.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: base,
      ),
      labelSmall: body.labelSmall?.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: soft,
      ),
    );
  }
}

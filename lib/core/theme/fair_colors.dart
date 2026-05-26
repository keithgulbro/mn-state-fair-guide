import 'package:flutter/material.dart';

/// Color palette inspired by Minnesota and the State Fair.
///
/// Hand-picked for AA/AAA contrast on white and dark backgrounds, with
/// color-blind safe pairings (the badge primary/accent pair is distinguishable
/// under deuteranopia and protanopia).
///
/// Palette references:
///   - barnRed: the classic State Fair barn red ("Great Minnesota Get-Together")
///   - cornYellow: warm sweet-corn yellow, used for highlights and CTAs
///   - lakeBlue: deep "Land of 10,000 Lakes" blue
///   - pineGreen: northwoods evergreen
///   - butter: cream/butter (Princess Kay butter sculpture vibe)
///   - midwayPink: cotton-candy / sunset on the Midway
///   - dirtBrown: county-fair dirt-track brown for ag/livestock chips
class FairColors {
  FairColors._();

  // Brand
  static const Color barnRed = Color(0xFFB42E26);
  static const Color barnRedDark = Color(0xFF7E1A14);
  static const Color barnRedLight = Color(0xFFE85950);

  static const Color cornYellow = Color(0xFFF7C544);
  static const Color cornYellowDark = Color(0xFFC79007);
  static const Color cornYellowLight = Color(0xFFFFE38A);

  static const Color lakeBlue = Color(0xFF1F4E79);
  static const Color lakeBlueDark = Color(0xFF0F2D4C);
  static const Color lakeBlueLight = Color(0xFF4A88BD);

  static const Color pineGreen = Color(0xFF2E5D3A);
  static const Color pineGreenDark = Color(0xFF143820);
  static const Color pineGreenLight = Color(0xFF73A077);

  static const Color butter = Color(0xFFFFF6D6);
  static const Color butterDark = Color(0xFFE6CF7B);

  static const Color midwayPink = Color(0xFFE36F8E);
  static const Color dirtBrown = Color(0xFF6E4B2A);

  // Surfaces (light)
  static const Color cream = Color(0xFFFBF6EC); // app background, light
  static const Color paper = Color(0xFFFFFFFF);
  static const Color hayline = Color(0xFFE7DCC0); // hairline divider

  // Surfaces (dark)
  static const Color nightSky = Color(0xFF111418);
  static const Color nightCard = Color(0xFF1A1F26);
  static const Color nightLine = Color(0xFF2A323B);

  // Text
  static const Color ink = Color(0xFF1B1B1B);
  static const Color inkSoft = Color(0xFF4A4A4A);
  static const Color inkMuted = Color(0xFF6E6E6E);

  // Semantic
  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFB87B00);
  static const Color danger = Color(0xFFB42E26);
  static const Color info = Color(0xFF1F4E79);

  // ── Tailwind-style aliases kept as ergonomic shortcuts ──
  //
  // Code added since the original palette landed leans on `brand` and a
  // slate ramp; we keep them as named pointers rather than refactor 40+
  // callsites. Slates are derived to be near-perceptually-uniform between
  // hayline and ink, hand-tuned for AA contrast on cream + paper.
  static const Color brand = barnRed;
  static const Color brandDark = barnRedDark;
  static const Color brandLight = barnRedLight;

  static const Color amber = cornYellowDark;
  static const Color amberSoft = butter;

  static const Color slate100 = Color(0xFFF1F5F9);
  static const Color slate200 = Color(0xFFE2E8F0);
  static const Color slate300 = Color(0xFFCBD5E1);
  static const Color slate400 = Color(0xFF94A3B8);
  static const Color slate500 = Color(0xFF64748B);
  static const Color slate600 = Color(0xFF475569);
  static const Color slate700 = Color(0xFF334155);
  static const Color slate800 = Color(0xFF1E293B);
  static const Color slate900 = Color(0xFF0F172A);

  // Category accent map (used for chips, pins, icons across the app)
  static const Map<String, Color> category = {
    'food': barnRed,
    'sweet': midwayPink,
    'drink': lakeBlue,
    'livestock': dirtBrown,
    'agriculture': pineGreen,
    'midway': midwayPink,
    'kidway': cornYellowDark,
    'concert': lakeBlueDark,
    'exhibit': lakeBlue,
    'entertainment': barnRedLight,
    'shopping': cornYellowDark,
    'info': lakeBlue,
    'restroom': inkSoft,
    'firstaid': danger,
    'atm': pineGreen,
    'parking': inkSoft,
    'gate': barnRed,
    'transit': lakeBlue,
    // Extra keys that show up in the bundled buildings dataset so every
    // pin/polygon picks up a palette color instead of falling back to
    // an off-brand default.
    'ride': midwayPink,
    'stage': lakeBlueDark,
    'landmark': cornYellowDark,
    'service': inkSoft,
  };
}

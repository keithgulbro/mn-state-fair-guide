import 'package:flutter/material.dart';

/// Minimalist black & white palette with professional semantic pastels.
///
/// Philosophy:
///   • Brand = pure black in light mode / pure white in dark mode.
///     No gold, no amber, no red as a brand color.
///   • Semantic colors (success, warning, info, danger) use clean professional
///     pastels — high legibility outdoors, subtle luxury feel.
///   • Category accents (map pins, chips) are muted, desaturated versions
///     of recognizable hues — enough color to distinguish, never loud.
///   • Surfaces: true white / true black. Cards lift with shadow, not tint.
///
/// The "outdoor visibility" principle: every foreground/background pairing
/// meets WCAG AA (4.5:1) in both light and dark schemes. Dark mode is the
/// preferred outdoor mode — black bg + white text reads in direct sunlight.
class FairColors {
  FairColors._();

  // ── Official MN State Fair brand colors (kept for reference) ─────────────
  static const Color msfGreen = Color(0xFF02A64F);
  static const Color msfBlue  = Color(0xFF00AEEF);

  // ── Brand: near-black (light) / near-white (dark) ────────────────────────
  // All primary actions, active states, and CTAs use this.
  // In light mode: solid black button, white label.
  // In dark mode: solid white button, black label.
  static const Color brandBlack = Color(0xFF0A0A0A);
  static const Color brandWhite = Color(0xFFF5F5F5);

  // Aliases for callsites using `brand` — resolves to near-black.
  // ThemeData.primary is set to brandBlack; the scheme handles inversion.
  static const Color brand      = brandBlack;
  static const Color brandDark  = Color(0xFF000000);
  static const Color brandLight = Color(0xFF333333);

  // ── Surfaces ─────────────────────────────────────────────────────────────
  // Light mode
  static const Color white     = Color(0xFFFFFFFF);
  static const Color offWhite  = Color(0xFFFAFAFA);   // page background
  static const Color cardLight = Color(0xFFFFFFFF);   // card surface
  static const Color lineLight = Color(0xFFE8E8E8);   // dividers, borders

  // Dark mode
  static const Color black     = Color(0xFF000000);
  static const Color nearBlack = Color(0xFF0A0A0A);   // page background
  static const Color cardDark  = Color(0xFF161616);   // card surface
  static const Color lineDark  = Color(0xFF2A2A2A);   // dividers, borders

  // ── Text ─────────────────────────────────────────────────────────────────
  // Light
  static const Color ink      = Color(0xFF0A0A0A);   // primary
  static const Color inkSoft  = Color(0xFF525252);   // secondary
  static const Color inkMuted = Color(0xFF9E9E9E);   // tertiary / placeholder

  // Dark
  static const Color inkDark      = Color(0xFFF5F5F5);
  static const Color inkDarkSoft  = Color(0xFFABABAB);
  static const Color inkDarkMuted = Color(0xFF666666);

  // ── Semantic pastels — professional, subtle luxury ────────────────────────
  //
  // Designed for outdoor legibility and editorial quality. Each has:
  //   • A full-saturation "chip" color for icons / badges
  //   • A pale background wash for card fills / toasts
  //   • A dark text color for AA contrast on the pale wash

  // Success — clean sage / teal-green (not neon)
  static const Color success      = Color(0xFF1E8A5A);  // icon / badge
  static const Color successLight = Color(0xFFE6F4EE);  // background wash
  static const Color successDark  = Color(0xFF0F5132);  // text on wash

  // Warning — warm honey (single use for warnings, not brand)
  static const Color warning      = Color(0xFFC97B0A);  // icon / badge
  static const Color warningLight = Color(0xFFFFF3DC);  // background wash
  static const Color warningDark  = Color(0xFF7A4800);  // text on wash

  // Info — slate blue (cool, calm, informational)
  static const Color info      = Color(0xFF2B6CB0);  // icon / badge
  static const Color infoLight = Color(0xFFE8F0FB);  // background wash
  static const Color infoDark  = Color(0xFF153E75);  // text on wash

  // Danger — muted crimson (not aggressive, clearly negative)
  static const Color danger      = Color(0xFFC0392B);  // icon / badge
  static const Color dangerLight = Color(0xFFFCECEA);  // background wash
  static const Color dangerDark  = Color(0xFF7B1D15);  // text on wash

  // ── Neutral grays ─────────────────────────────────────────────────────────
  static const Color gray50  = Color(0xFFFAFAFA);
  static const Color gray100 = Color(0xFFF5F5F5);
  static const Color gray200 = Color(0xFFE8E8E8);
  static const Color gray300 = Color(0xFFD4D4D4);
  static const Color gray400 = Color(0xFFA3A3A3);
  static const Color gray500 = Color(0xFF737373);
  static const Color gray600 = Color(0xFF525252);
  static const Color gray700 = Color(0xFF404040);
  static const Color gray800 = Color(0xFF262626);
  static const Color gray900 = Color(0xFF171717);
  static const Color gray950 = Color(0xFF0A0A0A);

  // ── Slim slate ramp (for backward compatibility) ─────────────────────────
  static const Color slate100 = gray100;
  static const Color slate200 = gray200;
  static const Color slate300 = gray300;
  static const Color slate400 = gray400;
  static const Color slate500 = gray500;
  static const Color slate600 = gray600;
  static const Color slate700 = gray700;
  static const Color slate800 = gray800;
  static const Color slate900 = gray900;

  // ── Legacy color aliases — preserved to avoid widespread breakage ─────────
  // These still exist so existing code compiles. Over time, callsites
  // should migrate to the new semantic system above.
  static const Color barnRed          = Color(0xFF9B3A35);   // food category (muted)
  static const Color barnRedDark      = Color(0xFF6B2620);
  static const Color barnRedLight     = Color(0xFFD4706A);
  static const Color harvestAmber     = warning;             // repurposed as warning
  static const Color harvestAmberDark = warningDark;
  static const Color harvestAmberLight= warningLight;
  static const Color cornYellow       = Color(0xFFE8B84B);
  static const Color cornYellowDark   = Color(0xFFC09020);
  static const Color cornYellowLight  = Color(0xFFF5D98A);
  static const Color lakeBlue         = info;
  static const Color lakeBlueDark     = infoDark;
  static const Color lakeBlueLight    = infoLight;
  static const Color pineGreen        = success;
  static const Color pineGreenDark    = successDark;
  static const Color pineGreenLight   = successLight;
  static const Color midwayPink       = Color(0xFFB05578);   // desaturated rose
  static const Color dirtBrown        = Color(0xFF7A6448);   // livestock (warm tan)
  static const Color cream            = gray50;
  static const Color paper            = white;
  static const Color hayline          = lineLight;
  static const Color butter           = Color(0xFFFFF8E8);
  static const Color butterDark       = Color(0xFFDEC88A);
  static const Color warmSurface      = gray50;
  static const Color warmSurfaceCard  = white;
  static const Color nightSky         = nearBlack;
  static const Color nightCard        = cardDark;
  static const Color nightLine        = lineDark;
  static const Color amber            = warning;
  static const Color amberSoft        = warningLight;

  // ── Category accent map ───────────────────────────────────────────────────
  // Muted, desaturated — enough color to distinguish categories without
  // fighting the black/white brand chrome. All pass WCAG AA on white.
  static const Map<String, Color> category = {
    'food':          Color(0xFF9B3A35),  // muted crimson (food = red, always)
    'sweet':         Color(0xFFB05578),  // dusty rose
    'drink':         Color(0xFF2B6CB0),  // slate blue (= info)
    'livestock':     Color(0xFF7A6448),  // warm tan/leather
    'agriculture':   Color(0xFF2E6B45),  // forest green
    'midway':        Color(0xFFB05578),  // dusty rose
    'kidway':        Color(0xFF9B6E20),  // warm ochre
    'concert':       Color(0xFF3D4F6D),  // deep slate
    'exhibit':       Color(0xFF2B6CB0),  // slate blue
    'entertainment': Color(0xFF3D4F6D),  // deep slate
    'shopping':      Color(0xFF5C5C5C),  // neutral dark gray
    'info':          Color(0xFF5C5C5C),  // neutral gray
    'restroom':      Color(0xFF5C5C5C),  // neutral gray
    'firstaid':      Color(0xFFC0392B),  // muted crimson (= danger)
    'atm':           Color(0xFF2E6B45),  // forest green (= cash)
    'parking':       Color(0xFF2B6CB0),  // slate blue
    'gate':          Color(0xFF5C5C5C),  // neutral gray
    'transit':       Color(0xFF2B6CB0),  // slate blue
    'ride':          Color(0xFFB05578),  // dusty rose
    'stage':         Color(0xFF3D4F6D),  // deep slate
    'landmark':      Color(0xFF5C5C5C),  // neutral gray
    'service':       Color(0xFF5C5C5C),  // neutral gray
  };

  /// Dark-mode variants — higher contrast on near-black surfaces.
  static const Map<String, Color> categoryDark = {
    'food':          Color(0xFFE85950),
    'sweet':         Color(0xFFD4698A),
    'drink':         Color(0xFF4A88BD),
    'livestock':     Color(0xFFBE8F5E),
    'agriculture':   Color(0xFF73A077),
    'midway':        Color(0xFFD4698A),
    'kidway':        Color(0xFFCDA040),
    'concert':       Color(0xFF7A8FAA),
    'exhibit':       Color(0xFF4A88BD),
    'entertainment': Color(0xFF7A8FAA),
    'shopping':      Color(0xFF9E9E9E),
    'info':          Color(0xFF9E9E9E),
    'restroom':      Color(0xFF9E9E9E),
    'firstaid':      Color(0xFFE85950),
    'atm':           Color(0xFF73A077),
    'parking':       Color(0xFF4A88BD),
    'gate':          Color(0xFF9E9E9E),
    'transit':       Color(0xFF4A88BD),
    'ride':          Color(0xFFD4698A),
    'stage':         Color(0xFF7A8FAA),
    'landmark':      Color(0xFF9E9E9E),
    'service':       Color(0xFF9E9E9E),
  };

  /// Returns the appropriate category accent color for the current brightness.
  static Color categoryAccent(String key, {required bool isDark}) {
    final map = isDark ? categoryDark : category;
    return map[key] ?? (isDark ? const Color(0xFF9E9E9E) : const Color(0xFF5C5C5C));
  }
}

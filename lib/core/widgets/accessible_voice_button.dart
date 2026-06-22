import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/fair_colors.dart';

/// Circular voice-input button engineered for the assistant.
///
/// Why this widget exists alongside the Ask-screen's local `VoiceButton`:
/// this is the *core* reusable mic surface intended for any future screen
/// that needs a voice entry point (settings, plan-day, etc.). It owns the
/// listening animation, the tap target sizing, and the platform-support
/// affordance so callers just hand it state + a tap handler.
///
/// Accessibility notes:
///   * Tap target is `max(size, 56)` so the button always meets WCAG 2.5.5
///     (Target Size, Level AAA) — it's the primary input on Ask, it earns
///     the extra pixels.
///   * Semantics label flips between "tap to start" and "tap to stop" so a
///     screen-reader user is never guessing what the button does next.
///   * When [supported] is `false`, the button renders disabled with a
///     tooltip — we'd rather show an honest "Voice not supported on this
///     device" than silently swallow taps.
///   * The "listening" pulse is driven by `flutter_animate` for clarity and
///     consistency with the rest of the app's motion system. The halo
///     pulses every 900ms; the inner mic gently breathes every 1100ms.
class AccessibleVoiceButton extends StatelessWidget {
  const AccessibleVoiceButton({
    super.key,
    required this.onTap,
    this.listening = false,
    this.supported = true,
    this.label = 'Ask the fair guide using your voice',
    this.size = 72,
    this.unsupportedTooltip = 'Voice not supported on this device',
  });

  /// Tapped to start or stop listening. Ignored when [supported] is false.
  final VoidCallback onTap;

  /// `true` while the mic is hot. Drives the pulse animation and the
  /// "tap to stop" Semantics hint.
  final bool listening;

  /// `false` on devices where speech recognition isn't available (desktop,
  /// web, headless tests). Surfaces a disabled appearance + tooltip.
  final bool supported;

  /// Primary Semantics label for the button.
  final String label;

  /// Diameter of the visible mic circle. Tap target is widened to at least
  /// [_minTapTarget] regardless of this value.
  final double size;

  /// Tooltip text shown when [supported] is false. Override only for tests
  /// or localized strings.
  final String unsupportedTooltip;

  /// WCAG 2.5.5 minimum — primary inputs deserve a generous target.
  static const double _minTapTarget = 56.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final double tapTarget = size > _minTapTarget ? size : _minTapTarget;

    // Halo padding gives the pulsing ring room to breathe without
    // overflowing the parent layout.
    final double slotSize = tapTarget + 24;

    final Widget core = _MicCircle(
      size: tapTarget,
      listening: listening,
      supported: supported,
      onTap: supported ? onTap : null,
      scheme: scheme,
    );

    final Widget pulsed = listening && supported
        ? Stack(
            alignment: Alignment.center,
            children: [
              // Soft halo that fades + scales on a loop. `flutter_animate`
              // takes care of the controller lifecycle — no vsync to wire.
              Container(
                width: tapTarget,
                height: tapTarget,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: FairColors.barnRed.withValues(alpha: 0.35),
                ),
              )
                  .animate(onPlay: (c) => c.repeat())
                  .scaleXY(
                    begin: 1.0,
                    end: 1.35,
                    duration: 900.ms,
                    curve: Curves.easeOut,
                  )
                  .fadeOut(duration: 900.ms, curve: Curves.easeOut),
              // Inner mic with a subtle breathing scale so the button feels
              // alive even without the halo.
              core
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scaleXY(
                    begin: 1.0,
                    end: 1.06,
                    duration: 1100.ms,
                    curve: Curves.easeInOut,
                  ),
            ],
          )
        : core;

    final String semanticsHint = !supported
        ? 'Voice not supported on this device'
        : listening
            ? 'Listening, tap to stop'
            : 'Tap to start';

    Widget button = Semantics(
      button: true,
      enabled: supported,
      label: label,
      hint: semanticsHint,
      // `excludeSemantics: true` keeps the decorative inner widgets out of
      // the screen-reader output so the user hears a single, clean button.
      excludeSemantics: true,
      child: SizedBox(
        width: slotSize,
        height: slotSize,
        child: Center(child: pulsed),
      ),
    );

    if (!supported) {
      button = Tooltip(
        message: unsupportedTooltip,
        child: button,
      );
    }

    return button;
  }
}

/// The actual circular mic surface. Split out so the pulsing wrapper above
/// can compose it cleanly with `flutter_animate`.
class _MicCircle extends StatelessWidget {
  const _MicCircle({
    required this.size,
    required this.listening,
    required this.supported,
    required this.onTap,
    required this.scheme,
  });

  final double size;
  final bool listening;
  final bool supported;
  final VoidCallback? onTap;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final List<Color> gradient;
    if (!supported) {
      gradient = [
        scheme.surfaceContainerHighest,
        scheme.surfaceContainerHigh,
      ];
    } else if (listening) {
      gradient = const [
        FairColors.barnRedDark,
        FairColors.barnRed,
        FairColors.cornYellow,
      ];
    } else {
      // Warm brand gradient. Avoid scheme.primary here: in dark mode it is
      // near-white, which would leave the white mic icon invisible on the
      // top-left of the gradient. Keep both stops dark enough for white.
      gradient = const [
        FairColors.barnRed,
        FairColors.barnRedLight,
      ];
    }

    final Color iconColor =
        supported ? Colors.white : scheme.onSurfaceVariant;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: supported ? 0.18 : 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Icon(
              !supported
                  ? Symbols.mic_off_rounded
                  : listening
                      ? Symbols.graphic_eq_rounded
                      : Symbols.mic_rounded,
              size: size * 0.42,
              color: iconColor,
            ),
          ),
        ),
      ),
    );
  }
}

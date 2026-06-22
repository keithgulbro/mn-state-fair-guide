import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/fair_colors.dart';
import '../../settings/preferences.dart';

/// What the [VoiceButton] should look like right now.
enum VoiceButtonMode { idle, listening, processing, disabled }

/// A 144dp circular microphone button with subtle press scaling and an
/// animated concentric-ring pulse when listening. Used as the focal point
/// of the assistant screen.
///
/// Kept inside `lib/features/ai_assistant/` (not the shared widgets folder)
/// because it is highly state-coupled — if the design agent later ships a
/// canonical `AccessibleVoiceButton`, the assistant screen will swap to it.
class VoiceButton extends ConsumerStatefulWidget {
  const VoiceButton({
    super.key,
    required this.mode,
    required this.onTap,
    this.size = 144,
    this.semanticLabel = 'Ask the fair guide using your voice',
    this.disabledLabel,
  });

  final VoiceButtonMode mode;
  final VoidCallback onTap;
  final double size;
  final String semanticLabel;

  /// When the button is in [VoiceButtonMode.disabled], the screen reader
  /// announces this instead of [semanticLabel] so the user hears *why* the
  /// mic is unavailable (e.g. "Microphone unavailable — type your question").
  final String? disabledLabel;

  @override
  ConsumerState<VoiceButton> createState() => _VoiceButtonState();
}

class _VoiceButtonState extends ConsumerState<VoiceButton>
    with TickerProviderStateMixin {
  late final AnimationController _pulse;
  late final AnimationController _press;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      lowerBound: 0.0,
      upperBound: 0.08,
    );
    // MediaQuery isn't safe to read in initState, so defer the initial pulse
    // until the first frame, where [_syncPulse] can consult both the
    // reduce-motion preference and MediaQuery.disableAnimations.
    if (widget.mode == VoiceButtonMode.listening) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncPulse();
      });
    }
  }

  /// True when motion should be suppressed (user reduce-motion preference or
  /// the platform's disable-animations accessibility setting).
  bool get _reduceMotion =>
      ref.read(appPreferencesProvider).reduceMotion ||
      MediaQuery.disableAnimationsOf(context);

  /// Start or stop the ring pulse to match the current mode, honoring
  /// reduce-motion. Safe to call from didUpdateWidget / didChangeDependencies
  /// (context is valid there).
  void _syncPulse() {
    final shouldPulse =
        widget.mode == VoiceButtonMode.listening && !_reduceMotion;
    if (shouldPulse && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!shouldPulse && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant VoiceButton old) {
    super.didUpdateWidget(old);
    _syncPulse();
  }

  @override
  void dispose() {
    _pulse.dispose();
    _press.dispose();
    super.dispose();
  }

  Color _fill(BuildContext context) {
    switch (widget.mode) {
      case VoiceButtonMode.listening:
        return Theme.of(context).colorScheme.primary;
      case VoiceButtonMode.processing:
        return FairColors.lakeBlue;
      case VoiceButtonMode.disabled:
        return Theme.of(context).colorScheme.surfaceContainerHigh;
      case VoiceButtonMode.idle:
        return Theme.of(context).colorScheme.primary;
    }
  }

  Color _icon(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    switch (widget.mode) {
      case VoiceButtonMode.disabled:
        return scheme.onSurfaceVariant;
      case VoiceButtonMode.processing:
        // Fill is the fixed lakeBlue; white reads on it in both modes.
        return Colors.white;
      case VoiceButtonMode.idle:
      case VoiceButtonMode.listening:
        // Fill is scheme.primary, which is near-white in dark mode — a flat
        // white icon would be invisible. onPrimary inverts correctly.
        return scheme.onPrimary;
    }
  }

  IconData get _iconData {
    switch (widget.mode) {
      case VoiceButtonMode.listening:
        return Symbols.graphic_eq_rounded;
      case VoiceButtonMode.processing:
        return Symbols.more_horiz_rounded;
      case VoiceButtonMode.disabled:
        return Symbols.mic_off_rounded;
      case VoiceButtonMode.idle:
        return Symbols.mic_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fill = _fill(context);
    final iconColor = _icon(context);
    final disabled = widget.mode == VoiceButtonMode.disabled;
    final size = widget.size;
    final reduceMotion = _reduceMotion;
    final label = (disabled && widget.disabledLabel != null)
        ? widget.disabledLabel!
        : widget.semanticLabel;

    return Semantics(
      button: true,
      enabled: !disabled,
      label: label,
      child: GestureDetector(
        onTapDown: (_) => reduceMotion ? null : _press.forward(),
        onTapUp: (_) => reduceMotion ? null : _press.reverse(),
        onTapCancel: () => reduceMotion ? null : _press.reverse(),
        onTap: disabled ? null : widget.onTap,
        child: AnimatedBuilder(
          animation: Listenable.merge([_pulse, _press]),
          builder: (context, _) {
            final scale = 1.0 - _press.value;
            return SizedBox(
              width: size + 60,
              height: size + 60,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Pulsing concentric rings during listening (suppressed
                  // when the user has reduce-motion / disable-animations on).
                  if (widget.mode == VoiceButtonMode.listening &&
                      !reduceMotion) ...[
                    _ring(size, fill, _pulse.value),
                    _ring(size, fill, (_pulse.value + 0.33) % 1.0),
                    _ring(size, fill, (_pulse.value + 0.66) % 1.0),
                  ],
                  Transform.scale(
                    scale: scale,
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        color: fill,
                        shape: BoxShape.circle,
                        boxShadow: disabled
                            ? const []
                            : [
                                BoxShadow(
                                  color: fill.withValues(alpha: 0.35),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                      ),
                      child: Center(
                        child: widget.mode == VoiceButtonMode.processing
                            ? SizedBox(
                                width: size * 0.42,
                                height: size * 0.42,
                                child: CircularProgressIndicator(
                                  strokeWidth: 4,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    iconColor,
                                  ),
                                ),
                              )
                            : Icon(
                                _iconData,
                                color: iconColor,
                                size: size * 0.42,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _ring(double size, Color color, double t) {
    // t is in [0, 1). Expand from 1.0 to 1.35 and fade out.
    final scale = 1.0 + 0.35 * t;
    final opacity = (1.0 - t).clamp(0.0, 1.0) * 0.4;
    return IgnorePointer(
      child: Container(
        width: size * scale,
        height: size * scale,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: color.withValues(alpha: opacity),
            width: 4,
          ),
        ),
      ),
    );
  }
}

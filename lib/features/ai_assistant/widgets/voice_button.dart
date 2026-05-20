import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/fair_colors.dart';

/// What the [VoiceButton] should look like right now.
enum VoiceButtonMode { idle, listening, processing, disabled }

/// A 144dp circular microphone button with subtle press scaling and an
/// animated concentric-ring pulse when listening. Used as the focal point
/// of the assistant screen.
///
/// Kept inside `lib/features/ai_assistant/` (not the shared widgets folder)
/// because it is highly state-coupled — if the design agent later ships a
/// canonical `AccessibleVoiceButton`, the assistant screen will swap to it.
class VoiceButton extends StatefulWidget {
  const VoiceButton({
    super.key,
    required this.mode,
    required this.onTap,
    this.size = 144,
    this.semanticLabel = 'Ask the fair guide using your voice',
  });

  final VoiceButtonMode mode;
  final VoidCallback onTap;
  final double size;
  final String semanticLabel;

  @override
  State<VoiceButton> createState() => _VoiceButtonState();
}

class _VoiceButtonState extends State<VoiceButton>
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
    if (widget.mode == VoiceButtonMode.listening) {
      _pulse.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant VoiceButton old) {
    super.didUpdateWidget(old);
    if (widget.mode == VoiceButtonMode.listening && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (widget.mode != VoiceButtonMode.listening && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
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
    switch (widget.mode) {
      case VoiceButtonMode.disabled:
        return Theme.of(context).colorScheme.onSurfaceVariant;
      default:
        return Colors.white;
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

    return Semantics(
      button: true,
      enabled: !disabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        onTapDown: (_) => _press.forward(),
        onTapUp: (_) => _press.reverse(),
        onTapCancel: () => _press.reverse(),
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
                  // Pulsing concentric rings during listening.
                  if (widget.mode == VoiceButtonMode.listening) ...[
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

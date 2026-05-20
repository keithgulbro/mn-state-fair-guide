import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/fair_colors.dart';

/// 72dp circular button that acts as the entry point to the AI fair guide.
/// Pulses softly while [listening] is true so users get clear feedback that
/// the mic is hot. Tap target meets 48dp minimum (we exceed at 72dp).
class AccessibleVoiceButton extends StatefulWidget {
  const AccessibleVoiceButton({
    super.key,
    required this.onTap,
    this.listening = false,
    this.label = 'Ask the fair guide using your voice',
    this.size = 72,
  });

  final VoidCallback onTap;
  final bool listening;
  final String label;
  final double size;

  @override
  State<AccessibleVoiceButton> createState() => _AccessibleVoiceButtonState();
}

class _AccessibleVoiceButtonState extends State<AccessibleVoiceButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.listening) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant AccessibleVoiceButton old) {
    super.didUpdateWidget(old);
    if (widget.listening && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.listening && _controller.isAnimating) {
      _controller
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final size = widget.size;

    return Semantics(
      button: true,
      label: widget.label,
      hint: widget.listening ? 'Listening, tap to stop' : 'Tap to start',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_controller.value);
          final pulseScale = widget.listening ? 1.0 + 0.25 * t : 1.0;
          final pulseAlpha = widget.listening ? (1 - t) * 0.45 : 0.0;
          return SizedBox(
            width: size + 24,
            height: size + 24,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Pulsing halo while listening.
                if (widget.listening)
                  Transform.scale(
                    scale: pulseScale,
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: FairColors.barnRed.withValues(alpha: pulseAlpha),
                      ),
                    ),
                  ),
                Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: widget.listening
                          ? const [
                              FairColors.barnRedDark,
                              FairColors.barnRed,
                              FairColors.cornYellow,
                            ]
                          : [
                              scheme.primary,
                              FairColors.barnRedLight,
                            ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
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
                      onTap: widget.onTap,
                      child: Center(
                        child: Icon(
                          widget.listening
                              ? Symbols.graphic_eq_rounded
                              : Symbols.mic_rounded,
                          size: size * 0.42,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

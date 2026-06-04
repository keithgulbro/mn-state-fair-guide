import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/fair_colors.dart';

/// A butter-yellow tipsbar used for "Did you know?" / "Heads up" messages
/// at the top of the home or today screens. Tappable dismiss is optional.
class AnnouncementBanner extends StatelessWidget {
  const AnnouncementBanner({
    super.key,
    required this.message,
    this.icon = Symbols.info_rounded,
    this.onTap,
    this.onDismiss,
    this.semanticLabel,
  });

  final String message;
  final IconData icon;
  final VoidCallback? onTap;

  /// Called when the user taps the close affordance. If null, no close
  /// button is shown.
  final VoidCallback? onDismiss;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark
        ? FairColors.harvestAmber.withValues(alpha: 0.14)
        : FairColors.butter;
    final accent = isDark ? FairColors.harvestAmberLight : FairColors.harvestAmber;
    final fg = scheme.onSurface;

    final body = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: fg,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (onDismiss != null)
            Semantics(
              button: true,
              label: 'Dismiss announcement',
              child: SizedBox(
                height: 40,
                width: 40,
                child: Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onDismiss,
                    child: Icon(
                      Symbols.close_rounded,
                      size: 18,
                      color: fg,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    if (onTap != null) {
      return Semantics(
        button: true,
        label: semanticLabel ?? message,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: body,
          ),
        ),
      );
    }

    return Semantics(
      label: semanticLabel ?? message,
      container: true,
      child: body,
    );
  }
}

import 'package:flutter/material.dart';

/// 2-up "quick action" grid card with a big icon, a title, and a single
/// line of helper text. Used on the home screen to surface the four most
/// common fairgoer intents in oversized, glanceable tiles.
class PersonaQuickAction extends StatelessWidget {
  const PersonaQuickAction({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.color,
    this.semanticLabel,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Accent color used for the icon and the tinted background "puddle".
  /// Defaults to colorScheme.primary so each tile can be a different
  /// category color when needed.
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = color ?? scheme.primary;
    final borderRadius = BorderRadius.circular(22);

    return Semantics(
      button: true,
      label: semanticLabel ?? '$title. $subtitle',
      child: Material(
        color: scheme.surfaceContainer,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          // Wrap in a Stack so the accent puddle and border overlay can be
          // Positioned behind the content. The outer ConstrainedBox enforces a
          // minimum tap-target height; the inner Column uses mainAxisSize.min
          // so it never overflows when the Stack passes loose constraints.
          child: Stack(
            children: [
              // Soft accent puddle behind the icon — keeps things
              // dynamic without resorting to gradients.
              Positioned(
                top: -20,
                right: -20,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              // Outline-style card border.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: borderRadius,
                    border: Border.all(
                      color: scheme.outlineVariant,
                    ),
                  ),
                ),
              ),
              // Content: non-positioned so it naturally sizes the Stack.
              // ConstrainedBox enforces a minimum tap-target height;
              // mainAxisSize.min prevents the Column from expanding to
              // the loose infinite height the Stack provides.
              Padding(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, size: 22, color: accent),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

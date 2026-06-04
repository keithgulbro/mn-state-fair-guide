import 'package:flutter/material.dart';

import '../theme/fair_colors.dart';

/// A rounded card with an optional barn-red top accent and category color
/// stripe. The workhorse "container" of the app — used everywhere a list
/// item or feature panel needs to read as "a thing you can scan or tap".
///
/// Variants:
///   * [FairCard.elevated] — soft drop shadow, used for hero cards.
///   * [FairCard.flat] — no shadow, lives on tinted surfaces or in lists.
///   * [FairCard.tappable] — wraps the card in an ink-well; pass [onTap].
///
/// Visual structure:
///   ┌────────────────────────────┐ ← optional 2px barn-red top accent
///   │ ▌ [icon] Title              │ ← category stripe on the left edge
///   │   Subtitle (optional)       │
///   │   `child`                   │
///   └────────────────────────────┘
class FairCard extends StatelessWidget {
  const FairCard({
    super.key,
    this.title,
    this.subtitle,
    this.leadingIcon,
    this.leadingIconColor,
    this.trailing,
    this.child,
    this.categoryColor,
    this.padding = const EdgeInsets.all(16),
    this.elevated = false,
    this.onTap,
    this.semanticLabel,
    this.showTopAccent = true,
  });

  /// Drop-shadow card (used for hero / "open today" status / featured event).
  const FairCard.elevated({
    Key? key,
    String? title,
    String? subtitle,
    IconData? leadingIcon,
    Color? leadingIconColor,
    Widget? trailing,
    Widget? child,
    Color? categoryColor,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    String? semanticLabel,
    bool showTopAccent = true,
  }) : this(
          key: key,
          title: title,
          subtitle: subtitle,
          leadingIcon: leadingIcon,
          leadingIconColor: leadingIconColor,
          trailing: trailing,
          child: child,
          categoryColor: categoryColor,
          padding: padding,
          elevated: true,
          semanticLabel: semanticLabel,
          showTopAccent: showTopAccent,
        );

  /// Flat card (lives on tinted surfaces or in tight list rows).
  const FairCard.flat({
    Key? key,
    String? title,
    String? subtitle,
    IconData? leadingIcon,
    Color? leadingIconColor,
    Widget? trailing,
    Widget? child,
    Color? categoryColor,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    String? semanticLabel,
    bool showTopAccent = false,
  }) : this(
          key: key,
          title: title,
          subtitle: subtitle,
          leadingIcon: leadingIcon,
          leadingIconColor: leadingIconColor,
          trailing: trailing,
          child: child,
          categoryColor: categoryColor,
          padding: padding,
          elevated: false,
          semanticLabel: semanticLabel,
          showTopAccent: showTopAccent,
        );

  /// Tappable variant. Wraps content in [InkWell] and exposes [onTap].
  const FairCard.tappable({
    Key? key,
    required VoidCallback onTap,
    String? title,
    String? subtitle,
    IconData? leadingIcon,
    Color? leadingIconColor,
    Widget? trailing,
    Widget? child,
    Color? categoryColor,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    bool elevated = false,
    String? semanticLabel,
    bool showTopAccent = true,
  }) : this(
          key: key,
          title: title,
          subtitle: subtitle,
          leadingIcon: leadingIcon,
          leadingIconColor: leadingIconColor,
          trailing: trailing,
          child: child,
          categoryColor: categoryColor,
          padding: padding,
          elevated: elevated,
          onTap: onTap,
          semanticLabel: semanticLabel,
          showTopAccent: showTopAccent,
        );

  final String? title;
  final String? subtitle;
  final IconData? leadingIcon;
  final Color? leadingIconColor;
  final Widget? trailing;
  final Widget? child;

  /// If non-null, draws a 4px vertical color stripe on the leading edge.
  final Color? categoryColor;
  final EdgeInsetsGeometry padding;
  final bool elevated;
  final VoidCallback? onTap;
  final String? semanticLabel;

  /// Draw the 2px barn-red accent at the top of the card.
  final bool showTopAccent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final borderRadius = BorderRadius.circular(20);

    final hasHeader = title != null || leadingIcon != null || trailing != null;

    final header = hasHeader
        ? Padding(
            padding: EdgeInsets.only(bottom: child != null ? 12 : 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (leadingIcon != null) ...[
                  Icon(
                    leadingIcon,
                    size: 24,
                    color: leadingIconColor ??
                        categoryColor ??
                        scheme.primary,
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null)
                        Text(
                          title!,
                          style: theme.textTheme.titleMedium,
                        ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 12),
                  trailing!,
                ],
              ],
            ),
          )
        : const SizedBox.shrink();

    final innerColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasHeader) header,
        ?child,
      ],
    );

    // Layered background: card surface + (optional) top accent + category stripe.
    Widget body = Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: borderRadius,
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: theme.brightness == Brightness.dark
                      ? Colors.black.withValues(alpha: 0.3)
                      : Colors.brown.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : const [],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Stack(
          children: [
            if (showTopAccent)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  height: 2,
                  color: FairColors.barnRed,
                ),
              ),
            if (categoryColor != null)
              Positioned(
                top: 0,
                bottom: 0,
                left: 0,
                child: Container(
                  width: 4,
                  color: categoryColor,
                ),
              ),
            Padding(
              padding: padding,
              child: innerColumn,
            ),
          ],
        ),
      ),
    );

    if (onTap != null) {
      body = Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          // Keep tap target ≥ 48dp regardless of card size.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: body,
          ),
        ),
      );
    }

    if (semanticLabel != null) {
      body = Semantics(
        label: semanticLabel,
        button: onTap != null,
        container: true,
        child: body,
      );
    }

    return body;
  }
}

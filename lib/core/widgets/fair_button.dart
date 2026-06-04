import 'package:flutter/material.dart';

import '../theme/fair_colors.dart';

/// Variants for [FairButton]. The visual chrome differs per variant but the
/// dimensions (56dp tall, 16dp horizontal padding, pill-shape) stay constant
/// so two buttons next to each other always align.
enum FairButtonVariant { primary, secondary, ghost, danger }

/// The standard call-to-action button across the app. 56dp tall, pill-shaped,
/// with an optional leading icon and a built-in loading state.
///
/// Intentionally simple — most of the styling comes from theme tokens so a
/// future redesign can swap colors without touching every call site.
class FairButton extends StatelessWidget {
  const FairButton._({
    super.key,
    required this.label,
    required this.variant,
    this.icon,
    this.onPressed,
    this.loading = false,
    this.expand = true,
    this.semanticLabel,
  });

  /// Default CTA. Filled, harvest-amber, white text.
  factory FairButton.primary({
    Key? key,
    required String label,
    VoidCallback? onPressed,
    IconData? icon,
    bool loading = false,
    bool expand = true,
    String? semanticLabel,
  }) =>
      FairButton._(
        key: key,
        label: label,
        variant: FairButtonVariant.primary,
        onPressed: onPressed,
        icon: icon,
        loading: loading,
        expand: expand,
        semanticLabel: semanticLabel,
      );

  /// Harvest-amber outlined alternate, used as the "second choice" CTA.
  factory FairButton.secondary({
    Key? key,
    required String label,
    VoidCallback? onPressed,
    IconData? icon,
    bool loading = false,
    bool expand = true,
    String? semanticLabel,
  }) =>
      FairButton._(
        key: key,
        label: label,
        variant: FairButtonVariant.secondary,
        onPressed: onPressed,
        icon: icon,
        loading: loading,
        expand: expand,
        semanticLabel: semanticLabel,
      );

  /// Borderless, used for "Cancel" / "Maybe later" affordances.
  factory FairButton.ghost({
    Key? key,
    required String label,
    VoidCallback? onPressed,
    IconData? icon,
    bool loading = false,
    bool expand = true,
    String? semanticLabel,
  }) =>
      FairButton._(
        key: key,
        label: label,
        variant: FairButtonVariant.ghost,
        onPressed: onPressed,
        icon: icon,
        loading: loading,
        expand: expand,
        semanticLabel: semanticLabel,
      );

  /// Destructive action — same red as primary but with a "danger" semantic.
  factory FairButton.danger({
    Key? key,
    required String label,
    VoidCallback? onPressed,
    IconData? icon,
    bool loading = false,
    bool expand = true,
    String? semanticLabel,
  }) =>
      FairButton._(
        key: key,
        label: label,
        variant: FairButtonVariant.danger,
        onPressed: onPressed,
        icon: icon,
        loading: loading,
        expand: expand,
        semanticLabel: semanticLabel,
      );

  final String label;
  final FairButtonVariant variant;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
  final bool expand;
  final String? semanticLabel;

  bool get _enabled => onPressed != null && !loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Color bg;
    Color fg;
    Color? borderColor;

    switch (variant) {
      case FairButtonVariant.primary:
        bg = scheme.primary;
        fg = scheme.onPrimary;
      case FairButtonVariant.secondary:
        // Outlined: transparent fill, harvest-amber stroke and text.
        bg = Colors.transparent;
        fg = FairColors.harvestAmber;
        borderColor = FairColors.harvestAmber;
      case FairButtonVariant.ghost:
        bg = Colors.transparent;
        fg = scheme.onSurface;
        borderColor = scheme.outline;
      case FairButtonVariant.danger:
        bg = FairColors.danger;
        fg = Colors.white;
    }

    if (!_enabled) {
      bg = bg.withValues(alpha: bg.a * 0.6);
      fg = fg.withValues(alpha: fg.a * 0.7);
    }

    final child = loading
        ? SizedBox(
            height: 22,
            width: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          )
        : Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: fg),
                const SizedBox(width: 10),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          );

    return Semantics(
      button: true,
      enabled: _enabled,
      label: semanticLabel ?? label,
      child: SizedBox(
        height: 56,
        width: expand ? double.infinity : null,
        child: Material(
          color: bg,
          borderRadius: borderColor == null ? BorderRadius.circular(999) : null,
          shape: borderColor != null
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: BorderSide(color: borderColor),
                )
              : null,
          child: InkWell(
            onTap: _enabled ? onPressed : null,
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

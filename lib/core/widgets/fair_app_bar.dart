import 'package:flutter/material.dart';

import '../theme/fair_colors.dart';
import 'mn_motif.dart';

/// SliverAppBar with the signature red→yellow gradient used on the home
/// screen and any other "hero" screen. Title is rendered in Fraunces.
///
/// Supply [subtitle] for a small secondary line below the big title, and
/// pass [actions] for trailing icons (settings, help, etc.). When the bar
/// collapses, the gradient fades behind the pinned title for legibility.
class FairAppBar extends StatelessWidget {
  const FairAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.expandedHeight = 200,
    this.actions,
    this.showMotif = true,
  });

  final String title;
  final String? subtitle;
  final double expandedHeight;
  final List<Widget>? actions;

  /// If true, paints a faint wavy "lake" hairline at the bottom of the
  /// expanded header — adds Minnesota character without clutter.
  final bool showMotif;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SliverAppBar(
      pinned: true,
      stretch: true,
      expandedHeight: expandedHeight,
      backgroundColor: FairColors.barnRed,
      foregroundColor: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: null,
      actions: actions,
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [
          StretchMode.zoomBackground,
          StretchMode.fadeTitle,
        ],
        titlePadding: const EdgeInsetsDirectional.only(
          start: 20,
          end: 20,
          bottom: 16,
        ),
        title: Text(
          title,
          style: theme.textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            shadows: const [
              Shadow(
                color: Colors.black26,
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            // Red → orange-amber → yellow vertical-ish gradient.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    FairColors.barnRedDark,
                    FairColors.barnRed,
                    FairColors.cornYellowDark,
                    FairColors.cornYellow,
                  ],
                  stops: [0.0, 0.45, 0.85, 1.0],
                ),
              ),
            ),
            // Subtle bottom-shade for title contrast.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.center,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black26],
                ),
              ),
            ),
            if (showMotif)
              Positioned(
                top: 12,
                right: 12,
                child: SizedBox(
                  width: 80,
                  height: 80,
                  child: MnMotif(
                    variant: MnMotifVariant.pine,
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
              ),
            if (subtitle != null)
              Positioned(
                left: 20,
                right: 20,
                bottom: 56,
                child: Text(
                  subtitle!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.95),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

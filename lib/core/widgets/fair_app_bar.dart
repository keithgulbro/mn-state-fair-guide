import 'package:flutter/material.dart';

import 'fair_photo.dart';
import 'mn_motif.dart';

/// SliverAppBar used on the home screen and any other "hero" screen.
///
/// When [backgroundPhoto] is provided the header shows a full-bleed
/// network photo with a strong bottom scrim — exactly like the Plan
/// screen. When omitted it falls back to the red→yellow gradient with
/// the pine-tree motif.
///
/// Text is positioned entirely inside the [FlexibleSpaceBar.background]
/// Stack so it never collides with [FlexibleSpaceBar.title] during the
/// scroll animation. The collapsed pinned bar shows only [collapsedTitle]
/// (defaults to [title]) at normal appbar size.
class FairAppBar extends StatelessWidget {
  const FairAppBar({
    super.key,
    required this.title,
    this.collapsedTitle,
    this.eyebrow,
    this.expandedHeight = 260,
    this.actions,
    this.showMotif = true,
    this.backgroundPhoto,
  });

  /// Big display text shown in the expanded header.
  final String title;

  /// Short text shown in the pinned collapsed bar. Defaults to [title].
  final String? collapsedTitle;

  /// Optional small uppercase label above [title] (e.g. "AUGUST 27 – SEPT 7").
  final String? eyebrow;

  final double expandedHeight;
  final List<Widget>? actions;

  /// Paints a faint wavy "lake" hairline — only used in gradient mode.
  final bool showMotif;

  /// When set, fills the header background with this photo.
  final FairPhoto? backgroundPhoto;

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      // Not pinned — the header scrolls away completely so there is no
      // awkward half-photo half-text collapsed state.
      pinned: false,
      floating: false,
      stretch: true,
      expandedHeight: expandedHeight,
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: null,
      // No title shown in the bar itself — all text lives in the background.
      title: null,
      titleSpacing: 0,
      actions: actions,
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [
          StretchMode.zoomBackground,
          StretchMode.blurBackground,
        ],
        // Suppress the built-in title — we own ALL text in background.
        titlePadding: EdgeInsets.zero,
        background: backgroundPhoto != null
            ? _PhotoBackground(
                photo: backgroundPhoto!,
                title: title,
                eyebrow: eyebrow,
              )
            : _GradientBackground(
                title: title,
                eyebrow: eyebrow,
                showMotif: showMotif,
              ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Photo background (used when backgroundPhoto is supplied)
// ─────────────────────────────────────────────────────────────────────────────

class _PhotoBackground extends StatelessWidget {
  const _PhotoBackground({
    required this.photo,
    required this.title,
    this.eyebrow,
  });

  final FairPhoto photo;
  final String title;
  final String? eyebrow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Full-bleed photo.
        FairNetworkImage(photo: photo, fit: BoxFit.cover),

        // Top-to-bottom gradient: keeps status bar icons legible.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.center,
              colors: [Color(0x99000000), Colors.transparent],
            ),
          ),
        ),

        // Bottom scrim: enough contrast for white text, photo still visible.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.35, 1.0],
              colors: [Colors.transparent, Color(0xC4071120)],
            ),
          ),
        ),

        // Text block + attribution stacked at the bottom.
        Positioned(
          left: 16,
          right: 16,
          bottom: 14,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (eyebrow != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    eyebrow!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                  fontSize: 22,
                  shadows: const [
                    Shadow(
                      color: Color(0x88000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              // Attribution on its own line, right-aligned, clear of title.
              Align(
                alignment: Alignment.centerRight,
                child: PhotoAttributionChip(photo: photo),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Gradient background (fallback when no photo supplied)
// ─────────────────────────────────────────────────────────────────────────────

class _GradientBackground extends StatelessWidget {
  const _GradientBackground({
    required this.title,
    this.eyebrow,
    this.showMotif = true,
  });

  final String title;
  final String? eyebrow;
  final bool showMotif;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Clean dark gradient: works in both light and dark mode.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0A0A0A),
                Color(0xFF1A1A1A),
                Color(0xFF2A2A2A),
                Color(0xFF3A3A3A),
              ],
              stops: [0.0, 0.40, 0.75, 1.0],
            ),
          ),
        ),

        // Bottom shade for title contrast.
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

        // Text — always at bottom, never overlapping the pinned title.
        Positioned(
          left: 20,
          right: 20,
          bottom: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (eyebrow != null) ...[
                Text(
                  eyebrow!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  shadows: const [
                    Shadow(
                      color: Colors.black26,
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

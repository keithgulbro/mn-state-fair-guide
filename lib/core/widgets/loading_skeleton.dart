import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Low-level skeleton primitive — a rounded shimmering block.
///
/// Combine multiple [LoadingSkeleton]s inside a single [Shimmer] to keep
/// the shimmer animation synchronized across an entire card layout.
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = 8,
  });

  final double? width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

/// Shimmering placeholder shaped like a [FairCard]. Used while data loads.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, this.height = 120});

  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Loading',
      liveRegion: true,
      child: Shimmer.fromColors(
        baseColor: scheme.surfaceContainerHigh,
        highlightColor: scheme.surfaceContainerHighest,
        period: const Duration(milliseconds: 1400),
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                LoadingSkeleton(width: 140, height: 18),
                LoadingSkeleton(width: 220, height: 14),
                LoadingSkeleton(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal row of skeleton pill chips. Used above chip-filter rows.
class SkeletonChipRow extends StatelessWidget {
  const SkeletonChipRow({super.key, this.count = 5});
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Loading filters',
      liveRegion: true,
      child: Shimmer.fromColors(
        baseColor: scheme.surfaceContainerHigh,
        highlightColor: scheme.surfaceContainerHighest,
        period: const Duration(milliseconds: 1400),
        child: SizedBox(
          height: 32,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: count,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => LoadingSkeleton(
              width: 70.0 + (i.isEven ? 24 : 0),
              height: 32,
              borderRadius: 999,
            ),
          ),
        ),
      ),
    );
  }
}

/// Single-line skeleton list item with an avatar circle and two text bars.
class SkeletonListItem extends StatelessWidget {
  const SkeletonListItem({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Loading',
      liveRegion: true,
      child: Shimmer.fromColors(
        baseColor: scheme.surfaceContainerHigh,
        highlightColor: scheme.surfaceContainerHighest,
        period: const Duration(milliseconds: 1400),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  LoadingSkeleton(width: 160, height: 14),
                  SizedBox(height: 8),
                  LoadingSkeleton(width: 90, height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/fair_colors.dart';
import '../../data/models/building.dart';
import '../../data/models/vendor.dart';
import '../../data/repositories/fair_repository.dart';
import 'category_filter.dart';

/// Detail sheet for a tapped [Building]. Built to live inside a
/// [DraggableScrollableSheet] (managed by the map screen) — the outer
/// builder hands us the scroll controller so the list-of-vendors scrolls
/// inside the sheet without fighting the drag gesture.
class BuildingDetailSheet extends ConsumerWidget {
  const BuildingDetailSheet({
    super.key,
    required this.building,
    required this.scrollController,
    this.onClose,
    this.onVendorTap,
  });

  final Building building;
  final ScrollController scrollController;
  final VoidCallback? onClose;
  final ValueChanged<Vendor>? onVendorTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cat = categoryFor(building.category);
    final fairAsync = ref.watch(fairDataProvider);
    final nearby = fairAsync.maybeWhen(
      data: (d) => _nearestVendors(d.vendors, building.location, limit: 5),
      orElse: () => const <Vendor>[],
    );

    return _SheetSurface(
      child: ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CategoryDisc(category: cat, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      building.name,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _Pill(label: cat.label, color: cat.color),
                  ],
                ),
              ),
              if (onClose != null)
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Symbols.close_rounded),
                  onPressed: onClose,
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (building.description.isNotEmpty) ...[
            Text(
              building.description,
              style: theme.textTheme.bodyMedium?.copyWith(
                height: 1.45,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 18),
          ],
          _MetaRow(
            icon: Symbols.accessible_rounded,
            label: building.wheelchairAccessible
                ? 'Wheelchair accessible'
                : 'Limited accessibility',
            tone: building.wheelchairAccessible
                ? _MetaTone.positive
                : _MetaTone.warning,
          ),
          if (building.nursingRoom)
            const _MetaRow(
              icon: Symbols.child_friendly_rounded,
              label: 'Nursing room available',
              tone: _MetaTone.positive,
            ),
          if (building.altNames.isNotEmpty)
            _MetaRow(
              icon: Symbols.label_rounded,
              label: 'Also known as: ${building.altNames.join(', ')}',
            ),
          if (building.amenities.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Amenities', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in building.amenities)
                  _Pill(label: a, color: theme.colorScheme.secondary),
              ],
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => _openDirections(building.location, building.name),
            icon: const Icon(Symbols.directions_rounded),
            label: const Text('Open in directions'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              backgroundColor: cat.color,
              foregroundColor:
                  cat.color.computeLuminance() < 0.5 ? Colors.white : FairColors.ink,
            ),
          ),
          if (nearby.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'Nearby vendors',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ...nearby.map(
              (v) => _VendorRow(
                vendor: v,
                onTap: onVendorTap == null ? null : () => onVendorTap!(v),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static Future<void> _openDirections(LatLng p, String label) async {
    final lat = p.latitude.toStringAsFixed(6);
    final lng = p.longitude.toStringAsFixed(6);
    final encoded = Uri.encodeComponent(label);
    // Apple Maps on iOS, Google Maps elsewhere. Both schemes work in mobile
    // browsers too as a fallback for desktop / web.
    final isApple = !kIsWeb && (Platform.isIOS || Platform.isMacOS);
    final url = isApple
        ? Uri.parse('https://maps.apple.com/?q=$encoded&ll=$lat,$lng')
        : Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Silently swallow — failing to launch shouldn't crash the sheet.
    }
  }
}

/// Compute the 5 closest vendors to a point by haversine distance.
/// Returns vendors with location set; tied distances broken by name for
/// stable rendering.
List<Vendor> _nearestVendors(
  List<Vendor> all,
  LatLng anchor, {
  int limit = 5,
}) {
  if (all.isEmpty) return const [];
  final dist = const Distance();
  final scored = <_Scored<Vendor>>[];
  for (final v in all) {
    scored.add(_Scored(v, dist.as(LengthUnit.Meter, anchor, v.location)));
  }
  scored.sort((a, b) {
    final d = a.score.compareTo(b.score);
    if (d != 0) return d;
    return a.value.name.compareTo(b.value.name);
  });
  return [for (final s in scored.take(limit)) s.value];
}

class _Scored<T> {
  _Scored(this.value, this.score);
  final T value;
  final double score;
}

class _SheetSurface extends StatelessWidget {
  const _SheetSurface({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: theme.colorScheme.outline,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _CategoryDisc extends StatelessWidget {
  const _CategoryDisc({required this.category, this.size = 40});
  final MapCategory category;
  final double size;
  @override
  Widget build(BuildContext context) {
    final onColor = category.color.computeLuminance() < 0.5
        ? Colors.white
        : FairColors.ink;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: category.color,
        boxShadow: [
          BoxShadow(
            color: category.color.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(category.icon, color: onColor, size: size * 0.55),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color.computeLuminance() < 0.45
                  ? color
                  : FairColors.ink,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

enum _MetaTone { neutral, positive, warning }

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.label,
    this.tone = _MetaTone.neutral,
  });
  final IconData icon;
  final String label;
  final _MetaTone tone;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = switch (tone) {
      _MetaTone.positive => FairColors.success,
      _MetaTone.warning => FairColors.warning,
      _MetaTone.neutral => theme.colorScheme.onSurfaceVariant,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: c),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(color: c),
            ),
          ),
        ],
      ),
    );
  }
}

class _VendorRow extends StatelessWidget {
  const _VendorRow({required this.vendor, this.onTap});
  final Vendor vendor;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cat = categoryFor(vendor.category);
    return Semantics(
      button: true,
      label: 'Vendor ${vendor.name}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Row(
              children: [
                _CategoryDisc(category: cat, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vendor.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (vendor.signatureItem != null)
                        Text(
                          vendor.signatureItem!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  Symbols.chevron_right_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/fair_colors.dart';
import '../../data/models/building.dart';
import '../../data/models/livestock_exhibit.dart';
import '../../data/models/vendor.dart';
import '../../data/repositories/fair_repository.dart';
import 'category_filter.dart';

// ---------------------------------------------------------------------------
// Gate data (sourced from assets/data/gates_and_parking.json).
// Kept inline so the sheet has zero extra async work — gates are static data.
// ---------------------------------------------------------------------------
class _Gate {
  const _Gate(this.name, this.lat, this.lng);
  final String name;
  final double lat;
  final double lng;
}

const List<_Gate> _kFairGates = [
  _Gate('North End Gate #2', 44.9810, -93.1720),
  _Gate('Gate #5 (Snelling Ave)', 44.9787, -93.1660),
  _Gate('Gate #7 (Como Ave)', 44.9770, -93.1700),
  _Gate('Loop Gate #9 (Como Ave)', 44.9770, -93.1710),
  _Gate('Gate #16 Transit Hub', 44.9802, -93.1707),
  _Gate('West End Gate', 44.9794, -93.1740),
];

/// Returns the gate whose coordinates are closest to [loc].
_Gate _closestGate(LatLng loc) {
  _Gate best = _kFairGates.first;
  double bestDist = double.infinity;
  for (final g in _kFairGates) {
    final dLat = g.lat - loc.latitude;
    final dLng = g.lng - loc.longitude;
    final d = math.sqrt(dLat * dLat + dLng * dLng);
    if (d < bestDist) {
      bestDist = d;
      best = g;
    }
  }
  return best;
}

/// Returns a rough walking-time string for [meters] (assumes 80 m/min).
String _walkTime(double meters) {
  final mins = (meters / 80).round();
  if (mins < 2) return 'Less than 2 min walk';
  return '$mins min walk';
}

/// Returns the cost string if the building description or amenities mention a
/// dollar amount, otherwise falls back to the fair's standard on-site rate.
String _parkingCostLabel(Building b) {
  // Check amenities for an explicit cost tag like "Cost: $20/day".
  for (final a in b.amenities) {
    final lower = a.toLowerCase();
    if (lower.contains('cost') || lower.contains('\$') || lower.contains('free')) {
      return a;
    }
  }
  // Accessible parking lots typically have same cost as general parking.
  if (b.description.toLowerCase().contains('accessible') ||
      b.description.toLowerCase().contains('ada')) {
    return '\$25 / day (same as standard parking)';
  }
  return '\$25 / day';
}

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
    final isParking = building.category == 'parking';

    // Only load nearby vendors for non-parking buildings.
    final fairAsync = ref.watch(fairDataProvider);
    final nearby = isParking
        ? const <Vendor>[]
        : fairAsync.maybeWhen(
            data: (d) => _nearestVendors(d.vendors, building.location, limit: 5),
            orElse: () => const <Vendor>[],
          );
    // Animal exhibits housed in this barn (breeds + judging schedule), if any.
    final exhibits = isParking
        ? const <LivestockExhibit>[]
        : fairAsync.maybeWhen(
            data: (d) => d.livestockByBuildingId[building.id] ?? const [],
            orElse: () => const <LivestockExhibit>[],
          );

    return _SheetSurface(
      child: ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          // ── Header row ────────────────────────────────────────────────────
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

          if (isParking)
            _buildParkingContent(context, theme, cat)
          else
            _buildStandardContent(context, theme, cat, nearby, exhibits),
        ],
      ),
    );
  }

  // ── Parking-specific layout ───────────────────────────────────────────────

  Widget _buildParkingContent(
    BuildContext context,
    ThemeData theme,
    MapCategory cat,
  ) {
    final gate = _closestGate(building.location);
    // Rough haversine (degree-based) for display; good enough for a label.
    final dist = const Distance();
    final gateLatLng = LatLng(gate.lat, gate.lng);
    final metersToGate =
        dist.as(LengthUnit.Meter, building.location, gateLatLng);
    final costLabel = _parkingCostLabel(building);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Primary action — directions first for a parking lot.
        FilledButton.icon(
          onPressed: () => _openDirections(building.location, building.name),
          icon: const Icon(Symbols.directions_car_rounded),
          label: const Text('Get directions to this lot'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            backgroundColor: cat.color,
            foregroundColor: cat.color.computeLuminance() < 0.5
                ? Colors.white
                : FairColors.ink,
            textStyle: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Description
        if (building.description.isNotEmpty) ...[
          Text(
            building.description,
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.45,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Cost row
        _MetaRow(
          icon: Symbols.payments_rounded,
          label: 'Cost: $costLabel',
          tone: _MetaTone.neutral,
        ),

        // Closest gate row
        _MetaRow(
          icon: Symbols.door_front_rounded,
          label:
              'Closest gate: ${gate.name} (${_walkTime(metersToGate)} once parked)',
          tone: _MetaTone.neutral,
        ),

        // Accessibility
        _MetaRow(
          icon: Symbols.accessible_rounded,
          label: (building.wheelchairAccessible == true)
              ? 'Accessible spaces available'
              : 'Limited accessibility',
          tone: (building.wheelchairAccessible == true)
              ? _MetaTone.positive
              : _MetaTone.warning,
        ),

        if (building.altNames.isNotEmpty)
          _MetaRow(
            icon: Symbols.label_rounded,
            label: 'Also known as: ${building.altNames.join(', ')}',
          ),
      ],
    );
  }

  // ── Standard (non-parking) layout ────────────────────────────────────────

  Widget _buildStandardContent(
    BuildContext context,
    ThemeData theme,
    MapCategory cat,
    List<Vendor> nearby,
    List<LivestockExhibit> exhibits,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
        for (final exhibit in exhibits) ...[
          _LivestockSection(exhibit: exhibit, accent: cat.color),
          const SizedBox(height: 18),
        ],
        _MetaRow(
          icon: Symbols.accessible_rounded,
          label: (building.wheelchairAccessible == true)
              ? 'Wheelchair accessible'
              : 'Limited accessibility',
          tone: (building.wheelchairAccessible == true)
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
          label: const Text('Get directions'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: cat.color,
            foregroundColor: cat.color.computeLuminance() < 0.5
                ? Colors.white
                : FairColors.ink,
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
                  : Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

/// "Animals here" panel shown on a barn's detail sheet — surfaces the breeds,
/// judging/show schedule, and a fun fact from livestock.json (which was
/// previously loaded by nothing).
class _LivestockSection extends StatelessWidget {
  const _LivestockSection({required this.exhibit, required this.accent});
  final LivestockExhibit exhibit;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Symbols.pets_rounded, size: 18, color: accent),
              const SizedBox(width: 8),
              Text(_title(exhibit.animalType),
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
          if (exhibit.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(exhibit.description,
                style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant, height: 1.4)),
          ],
          if (exhibit.breeds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Breeds you\'ll see',
                style: theme.textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final b in exhibit.breeds.take(12))
                  _Pill(label: b, color: accent),
              ],
            ),
          ],
          if (exhibit.judgingSchedule.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Judging & shows',
                style: theme.textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final j in exhibit.judgingSchedule)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Symbols.event_rounded, size: 14, color: accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('${j.eventName}${_dateRange(j.dates)}',
                          style: theme.textTheme.bodySmall),
                    ),
                  ],
                ),
              ),
          ],
          if (exhibit.funFacts.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Symbols.lightbulb_rounded,
                    size: 14, color: FairColors.cornYellowDark),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(exhibit.funFacts.first,
                      style: theme.textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: theme.colorScheme.onSurfaceVariant)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// A friendly panel title from the animal_type, e.g. "dairy cattle" ->
  /// "Dairy Cattle", "chicken" -> "Chickens".
  String _title(String animalType) {
    if (animalType.isEmpty) return 'Animals here';
    const display = {
      'dairy cattle': 'Dairy Cattle',
      'beef cattle': 'Beef Cattle',
      'horse': 'Horses',
      'sheep': 'Sheep',
      'swine': 'Swine (Pigs)',
      'dairy goat': 'Dairy Goats',
      'goat': 'Meat & Fiber Goats',
      'chicken': 'Chickens',
      'waterfowl': 'Ducks & Geese',
      'turkey': 'Turkeys',
      'rabbit': 'Rabbits',
      'pigeon': 'Pigeons & Doves',
      'llama': 'Llamas & Alpacas',
      'newborn': 'Newborn Animals',
      'pets': 'Pets & Critters',
    };
    final key = animalType.toLowerCase();
    if (display.containsKey(key)) return display[key]!;
    // Title-case fallback for any unmapped type.
    return key
        .split(' ')
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  static const _mon = [
    '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _dateRange(List<DateTime> dates) {
    if (dates.isEmpty) return '';
    final sorted = [...dates]..sort();
    final a = sorted.first, b = sorted.last;
    if (sorted.length == 1) return ' · ${_mon[a.month]} ${a.day}';
    if (a.month == b.month) return ' · ${_mon[a.month]} ${a.day}–${b.day}';
    return ' · ${_mon[a.month]} ${a.day} – ${_mon[b.month]} ${b.day}';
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

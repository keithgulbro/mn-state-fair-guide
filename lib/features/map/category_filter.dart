import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/fair_colors.dart';

/// Every category we know how to render on the map. Order matters — it's
/// the display order in the filter sheet.
///
/// We include both the strict [FairColors.category] keys and a few extras
/// that show up in the scraped buildings (e.g. 'landmark', 'ride', 'stage',
/// 'service'). Anything unknown still works — the marker just falls back to
/// a default color.
const List<MapCategory> kMapCategories = <MapCategory>[
  MapCategory('food', 'Food', Symbols.restaurant_rounded),
  MapCategory('drink', 'Drinks', Symbols.local_cafe_rounded),
  MapCategory('sweet', 'Sweets', Symbols.icecream_rounded),
  MapCategory('livestock', 'Livestock', Symbols.pets_rounded),
  MapCategory('agriculture', 'Agriculture', Symbols.eco_rounded),
  MapCategory('exhibit', 'Exhibits', Symbols.museum_rounded),
  MapCategory('entertainment', 'Entertainment', Symbols.theater_comedy_rounded),
  MapCategory('concert', 'Concerts', Symbols.music_note_rounded),
  MapCategory('stage', 'Stages', Symbols.mic_external_on_rounded),
  MapCategory('midway', 'Midway', Symbols.celebration_rounded),
  MapCategory('kidway', 'Kidway', Symbols.child_care_rounded),
  MapCategory('ride', 'Rides', Symbols.attractions_rounded),
  MapCategory('shopping', 'Shopping', Symbols.shopping_bag_rounded),
  MapCategory('landmark', 'Landmarks', Symbols.tour_rounded),
  MapCategory('info', 'Info', Symbols.info_rounded),
  MapCategory('restroom', 'Restrooms', Symbols.wc_rounded),
  MapCategory('firstaid', 'First Aid', Symbols.medical_services_rounded),
  MapCategory('atm', 'ATMs', Symbols.local_atm_rounded),
  MapCategory('service', 'Services', Symbols.support_agent_rounded),
  MapCategory('parking', 'Parking', Symbols.local_parking_rounded),
  MapCategory('gate', 'Gates', Symbols.door_front_rounded),
  MapCategory('transit', 'Transit', Symbols.directions_bus_rounded),
];

/// Bundle of (key, label, icon) used by the filter chip row & legend.
@immutable
class MapCategory {
  const MapCategory(this.key, this.label, this.icon);
  final String key;
  final String label;
  final IconData icon;

  Color get color =>
      FairColors.category[key] ?? FairColors.inkSoft;
}

/// Lookup helper. Returns the fallback if the key isn't in [kMapCategories].
MapCategory categoryFor(String key) {
  for (final c in kMapCategories) {
    if (c.key == key) return c;
  }
  // Synthetic fallback so unknown categories still render.
  return MapCategory(key, _titleCase(key), Symbols.place_rounded);
}

String _titleCase(String s) {
  if (s.isEmpty) return s;
  return s[0].toUpperCase() + s.substring(1);
}

/// Riverpod [StateNotifier] holding the currently *visible* category keys.
/// Default state: everything visible. A category not in the set is filtered
/// out of polygons and markers on the map.
class CategoryFilter extends StateNotifier<Set<String>> {
  CategoryFilter() : super(_all());

  static Set<String> _all() =>
      {for (final c in kMapCategories) c.key};

  /// Toggle a single category on/off.
  void toggle(String key) {
    final next = Set<String>.from(state);
    if (next.contains(key)) {
      next.remove(key);
    } else {
      next.add(key);
    }
    state = next;
  }

  /// Reveal every known category. Same as "Show all".
  void showAll() => state = _all();

  /// Hide every category — used by the "None" button. Map will be empty of
  /// pins, but tiles + you-are-here remain. Useful for "show me only the
  /// underlying streets" workflows.
  void clear() => state = const <String>{};

  /// Replace state with a custom set (used when restoring from prefs).
  void setAll(Iterable<String> keys) => state = Set<String>.from(keys);
}

final categoryFilterProvider =
    StateNotifierProvider<CategoryFilter, Set<String>>((ref) {
  return CategoryFilter();
});

/// Bottom-sheet UI for toggling category visibility. Pure presentation —
/// reads/writes via [categoryFilterProvider].
class CategoryFilterSheet extends ConsumerWidget {
  const CategoryFilterSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final selected = ref.watch(categoryFilterProvider);
    final notifier = ref.read(categoryFilterProvider.notifier);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'Show on map',
                  style: theme.textTheme.titleLarge,
                ),
                const Spacer(),
                TextButton(
                  onPressed: notifier.showAll,
                  child: const Text('All'),
                ),
                TextButton(
                  onPressed: notifier.clear,
                  child: const Text('None'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Toggle categories to declutter the map.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in kMapCategories)
                  _FilterChip(
                    category: c,
                    selected: selected.contains(c.key),
                    onTap: () => notifier.toggle(c.key),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final MapCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = category.color;
    final bg = selected
        ? accent
        : Color.alphaBlend(
            accent.withValues(alpha: 0.10),
            theme.colorScheme.surfaceContainerHigh,
          );
    final fg = selected
        ? (accent.computeLuminance() < 0.5 ? Colors.white : FairColors.ink)
        : theme.colorScheme.onSurface;

    return Semantics(
      button: true,
      selected: selected,
      label: '${category.label}, ${selected ? 'shown' : 'hidden'}',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(category.icon, size: 18, color: fg),
                const SizedBox(width: 8),
                Text(
                  category.label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

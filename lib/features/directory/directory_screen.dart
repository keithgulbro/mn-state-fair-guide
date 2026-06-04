import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/constants/fair_constants.dart';
import '../../core/theme/fair_colors.dart';
import '../../core/widgets/category_chip.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/fair_card.dart';
import '../../core/widgets/search_bar_field.dart';
import '../../core/widgets/section_header.dart';
import '../../data/models/building.dart';
import '../../data/models/event.dart';
import '../../data/models/new_food.dart';
import '../../data/models/vendor.dart';
import '../../data/repositories/fair_repository.dart';
import '../../services/location_service.dart';
import '../personas/persona_notifier.dart';
import '../search/popular_searches.dart';
import '../search/quick_filters.dart';
import '../search/recent_searches.dart';
import '../search/search_index.dart';
import 'detail_screen.dart';
import '../map/map_focus.dart';
import 'favorites.dart';

/// How the result list is ordered.
///
/// [DirectorySort.relevance] — the search-index's blended fuzzy score.
/// [DirectorySort.nearMe]    — ascending haversine distance from the
///                              live GPS fix (see [currentPositionProvider]).
///                              Only selectable when a fix is available;
///                              otherwise the menu surfaces it with a
///                              tooltip and a disabled state.
enum DirectorySort { relevance, nearMe }

/// State of the directory screen — query string + selected quick filter id
/// + sort mode. Kept in a tiny StateProvider so the search bar, filter row,
/// and result list can all listen without prop-drilling.
class _DirectoryUiState {
  const _DirectoryUiState({
    this.query = '',
    this.filterId,
    this.sort = DirectorySort.relevance,
  });
  final String query;
  final String? filterId;
  final DirectorySort sort;

  _DirectoryUiState copyWith({
    String? query,
    Object? filterId = _sentinel,
    DirectorySort? sort,
  }) =>
      _DirectoryUiState(
        query: query ?? this.query,
        filterId:
            identical(filterId, _sentinel) ? this.filterId : filterId as String?,
        sort: sort ?? this.sort,
      );

  static const Object _sentinel = Object();

  bool get isIdle => query.trim().isEmpty && filterId == null;
}

final _directoryUiProvider =
    StateProvider<_DirectoryUiState>((ref) => const _DirectoryUiState());

/// Searchable, filterable, browsable directory. The second-most-used
/// screen after the map.
class DirectoryScreen extends ConsumerStatefulWidget {
  const DirectoryScreen({super.key});

  @override
  ConsumerState<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends ConsumerState<DirectoryScreen> {
  late final TextEditingController _controller;
  int _lastAnnouncedCount = -1;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    ref.read(_directoryUiProvider.notifier).update(
          (s) => s.copyWith(query: value),
        );
  }

  void _onSearchSubmit(String value) {
    final v = value.trim();
    if (v.isNotEmpty) {
      ref.read(recentSearchesProvider.notifier).add(v);
    }
  }

  void _runRecent(String query) {
    _controller.text = query;
    _controller.selection =
        TextSelection.collapsed(offset: query.length);
    ref
        .read(_directoryUiProvider.notifier)
        .update((s) => s.copyWith(query: query));
  }

  void _toggleFilter(QuickFilter f) {
    final ui = ref.read(_directoryUiProvider);
    if (ui.filterId == f.id) {
      ref
          .read(_directoryUiProvider.notifier)
          .update((s) => s.copyWith(filterId: null));
    } else {
      ref
          .read(_directoryUiProvider.notifier)
          .update((s) => s.copyWith(filterId: f.id));
      // Record the filter label as a recent so it's easy to come back to.
      ref.read(recentSearchesProvider.notifier).add(f.label);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ui = ref.watch(_directoryUiProvider);
    final dataAsync = ref.watch(fairDataProvider);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              floating: true,
              backgroundColor: theme.colorScheme.surface,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              title: Text(
                'Directory',
                style: theme.textTheme.titleLarge,
              ),
              toolbarHeight: 56,
              actions: [
                _SortMenuButton(
                  current: ui.sort,
                  onChanged: (next) => ref
                      .read(_directoryUiProvider.notifier)
                      .update((s) => s.copyWith(sort: next)),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Explore 300+ vendors, buildings, and events.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SearchBarField(
                      controller: _controller,
                      hintText: 'Try "cheese curds", "4-H", "on a stick"...',
                      onChanged: _onSearchChanged,
                      onSubmit: _onSearchSubmit,
                      onClear: () => _onSearchChanged(''),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _QuickFilterRow(
                selectedId: ui.filterId,
                onTap: _toggleFilter,
              ),
            ),
            ...dataAsync.when(
              loading: () => [
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (e, _) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Symbols.error_rounded,
                    title: 'Could not load the directory',
                    message: 'Pull down to try again. ($e)',
                  ),
                ),
              ],
              data: (data) => _buildBody(context, ui, data),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody(
    BuildContext context,
    _DirectoryUiState ui,
    FairData data,
  ) {
    final index = ref.watch(searchIndexProvider);
    if (index == null) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    if (ui.isIdle) {
      return _buildIdleSlivers(context);
    }

    // Active search / filter — show results.
    final filter = ui.filterId == null
        ? null
        : kQuickFilters.firstWhere(
            (f) => f.id == ui.filterId,
            orElse: () => kQuickFilters.first,
          );
    final query = ui.query.trim().isNotEmpty
        ? ui.query.trim()
        : (filter?.query ?? '');
    final kinds = filter?.kinds;
    final indexHits = index.search(query, kinds: kinds, limit: 60);
    // Some chips ("Rides", "New in 2026") OR-merge categorical/tag
    // matches on top of the fuzzy index so they never return an empty
    // page when the index alone falls short. _mergeHits dedupes by id.
    final auxHits = filter != null && filter.usesAuxiliaryScan
        ? _auxiliaryHits(filter, data)
        : const <SearchHit>[];
    final merged = _mergeHits(indexHits, auxHits);
    // Apply sort. Auto-promote to "Near me" when user is inside the fairgrounds
    // and hasn't manually chosen a sort — proximity is the most useful default
    // when you're physically walking the grounds.
    final userPos = ref.watch(currentPositionProvider).valueOrNull;
    final autoNearMe = ui.sort == DirectorySort.relevance &&
        userPos != null &&
        _isInsideFairBounds(userPos);
    final effectiveSort = autoNearMe ? DirectorySort.nearMe : ui.sort;
    final results = _applySort(merged, effectiveSort, data, userPos);

    // Announce result-count changes for screen readers (Semantics liveRegion).
    final countText = _resultCountText(results.length, query);
    if (results.length != _lastAnnouncedCount) {
      _lastAnnouncedCount = results.length;
    }

    if (results.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Semantics(
            liveRegion: true,
            child: Text(
              countText,
              style: const TextStyle(fontSize: 0.01, color: Colors.transparent),
            ),
          ),
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            icon: Symbols.search_off_rounded,
            title: 'Nothing found for that.',
            message:
                'Try a simpler word, or tap one of the quick picks above.',
          ),
        ),
      ];
    }

    return [
      SliverToBoxAdapter(
        child: Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Text(
              countText,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        sliver: SliverList.separated(
          itemCount: results.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final hit = results[i];
            return _ResultRow(
              hit: hit,
              onTap: () => _openDetail(context, hit),
            );
          },
        ),
      ),
    ];
  }

  String _resultCountText(int n, String query) {
    if (n == 0) return 'No results for "$query".';
    final word = n == 1 ? 'result' : 'results';
    return '$n $word for "$query"';
  }

  List<Widget> _buildIdleSlivers(BuildContext context) {
    final recent = ref.watch(recentSearchesProvider);
    final persona = ref.watch(personaProvider);
    // Persona-aware "Most asked" — falls back to the universal trending
    // list when no persona is picked yet (first-run state).
    final popular = PopularSearches.forPersona(persona);
    final popularSubtitle = persona == null
        ? 'What other fairgoers are looking for.'
        : 'Tuned to your "${persona.label}" lens.';
    return [
      if (recent.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: SectionHeader(
            title: 'Recent searches',
            actionLabel: 'Clear',
            onActionTap: () =>
                ref.read(recentSearchesProvider.notifier).clear(),
          ),
        ),
        SliverToBoxAdapter(
          child: _RecentChips(
            recent: recent,
            onTap: _runRecent,
            onRemove: (q) =>
                ref.read(recentSearchesProvider.notifier).remove(q),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 8)),
      ],
      SliverToBoxAdapter(
        child: SectionHeader(
          title: 'Most asked',
          subtitle: popularSubtitle,
        ),
      ),
      SliverToBoxAdapter(
        child: _PopularChips(
          items: popular,
          onTap: _runRecent,
        ),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 8)),
      const SliverToBoxAdapter(
        child: SectionHeader(
          title: 'Browse by category',
          subtitle: 'Tap any tile to see everything in one place.',
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        sliver: SliverGrid.count(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.1,
          children: _kCategoryTiles
              .map((t) => _CategoryTile(
                    tile: t,
                    onTap: () {
                      _controller.text = t.query;
                      _controller.selection =
                          TextSelection.collapsed(offset: t.query.length);
                      ref
                          .read(_directoryUiProvider.notifier)
                          .update((s) => s.copyWith(query: t.query));
                    },
                  ))
              .toList(growable: false),
        ),
      ),
    ];
  }

  void _openDetail(BuildContext context, SearchHit hit) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailScreen(hit: hit),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Quick-filter row
// ---------------------------------------------------------------------------

class _QuickFilterRow extends StatelessWidget {
  const _QuickFilterRow({required this.selectedId, required this.onTap});
  final String? selectedId;
  final void Function(QuickFilter) onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: kQuickFilters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final f = kQuickFilters[i];
          return CategoryChip.selectable(
            label: f.labelWithEmoji,
            selected: selectedId == f.id,
            category: _categoryForFilter(f),
            icon: null,
            onTap: () => onTap(f),
          );
        },
      ),
    );
  }

  String? _categoryForFilter(QuickFilter f) {
    switch (f.id) {
      case 'on-a-stick':
      case 'cheese-curds':
      case 'mini-donuts':
      case 'sweet':
      case 'vegetarian':
      case 'gluten-free':
        return 'food';
      case 'free-events':
      case 'kids':
        return 'kidway';
      case 'concerts-tonight':
        return 'concert';
      case 'animals':
        return 'livestock';
      case 'rides':
        return 'midway';
      case 'drinks':
        return 'drink';
      case 'restrooms':
        return 'restroom';
      case 'new-2026':
        return 'sweet';
      default:
        return null;
    }
  }
}

// ---------------------------------------------------------------------------
// Recent searches
// ---------------------------------------------------------------------------

class _RecentChips extends StatelessWidget {
  const _RecentChips({
    required this.recent,
    required this.onTap,
    required this.onRemove,
  });
  final List<String> recent;
  final void Function(String) onTap;
  final void Function(String) onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final q in recent)
            Semantics(
              button: true,
              label: 'Search again for $q',
              child: Material(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onTap(q),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Symbols.history_rounded, size: 16),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Text(
                            q,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Semantics(
                          button: true,
                          label: 'Remove "$q" from recent searches',
                          child: SizedBox(
                            width: 36,
                            height: 36,
                            child: InkResponse(
                              radius: 22,
                              onTap: () => onRemove(q),
                              child: const Icon(
                                Symbols.close_rounded,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Category browse tiles
// ---------------------------------------------------------------------------

class _CategoryTileSpec {
  const _CategoryTileSpec({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.fg,
    required this.query,
  });
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color fg;
  final String query;
}

const List<_CategoryTileSpec> _kCategoryTiles = [
  _CategoryTileSpec(
    label: 'Food',
    subtitle: 'Stands, signature bites',
    icon: Symbols.restaurant_rounded,
    color: FairColors.barnRed,
    fg: Colors.white,
    query: 'food',
  ),
  _CategoryTileSpec(
    label: 'Livestock',
    subtitle: 'Barns, shows, animals',
    icon: Symbols.pets_rounded,
    color: FairColors.dirtBrown,
    fg: Colors.white,
    query: 'livestock barn animals',
  ),
  _CategoryTileSpec(
    label: 'Events',
    subtitle: 'Today\'s schedule',
    icon: Symbols.event_rounded,
    color: FairColors.lakeBlue,
    fg: Colors.white,
    query: 'event',
  ),
  _CategoryTileSpec(
    label: 'New foods',
    subtitle: 'This year\'s debut menu',
    icon: Symbols.auto_awesome_rounded,
    color: FairColors.cornYellow,
    fg: FairColors.ink,
    query: 'new',
  ),
  _CategoryTileSpec(
    label: 'Concerts',
    subtitle: 'Grandstand & stages',
    icon: Symbols.music_note_rounded,
    color: FairColors.lakeBlueDark,
    fg: Colors.white,
    query: 'concert',
  ),
  _CategoryTileSpec(
    label: 'Kids & family',
    subtitle: 'Activities for little ones',
    icon: Symbols.child_care_rounded,
    color: FairColors.midwayPink,
    fg: Colors.white,
    query: 'kids family',
  ),
  _CategoryTileSpec(
    label: 'Free things',
    subtitle: 'No ticket needed',
    icon: Symbols.local_activity_rounded,
    color: FairColors.pineGreen,
    fg: Colors.white,
    query: 'free',
  ),
  _CategoryTileSpec(
    label: 'Drinks',
    subtitle: 'Beer, wine, coffee',
    icon: Symbols.local_cafe_rounded,
    color: FairColors.lakeBlue,
    fg: Colors.white,
    query: 'beer drinks bar',
  ),
];

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.tile, required this.onTap});
  final _CategoryTileSpec tile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '${tile.label}. ${tile.subtitle}',
      child: Material(
        color: tile.color,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: tile.fg.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(tile.icon, color: tile.fg, size: 24),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tile.label,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: tile.fg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tile.subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: tile.fg.withValues(alpha: 0.88),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Result row
// ---------------------------------------------------------------------------

class _ResultRow extends ConsumerWidget {
  const _ResultRow({required this.hit, required this.onTap});
  final SearchHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = _colorFor(hit.categoryKey, scheme);
    final favorited = ref.watch(favoritesProvider).contains(hit.id);
    final userPos = ref.watch(currentPositionProvider).valueOrNull;
    final fairData = ref.watch(fairDataProvider).valueOrNull;

    // Compute walking distance to this result if user location is available.
    String? distanceLabel;
    if (userPos != null && fairData != null) {
      LatLng? targetPos;
      final p = hit.payload;
      if (p is Vendor) targetPos = p.location;
      if (p is Building) targetPos = p.location;
      if (p is MenuItem && hit.vendorId != null) {
        targetPos = fairData.vendorById[hit.vendorId!]?.location;
      }
      if (p is NewFood) targetPos = fairData.vendorById[p.vendorId]?.location;
      if (targetPos != null) {
        final meters = const Distance().as(LengthUnit.Meter, userPos, targetPos);
        if (meters < 50) {
          distanceLabel = 'Right here';
        } else if (meters < 120) {
          distanceLabel = '< 1 min walk';
        } else {
          final mins = (meters / 1.3 / 60).round().clamp(1, 99);
          distanceLabel = '~$mins min walk';
        }
      }
    }

    return FairCard.tappable(
      onTap: onTap,
      categoryColor: color,
      showTopAccent: false,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Icon(_iconFor(hit), color: color, size: 22),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        hit.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    if (favorited) ...[
                      const SizedBox(width: 6),
                      const Icon(Symbols.star_rounded,
                          size: 16, color: FairColors.cornYellowDark),
                    ],
                  ],
                ),
                if (hit.subtitle != null && hit.subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    hit.subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                // Walking distance — only shown when user location is known.
                if (distanceLabel != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Symbols.directions_walk_rounded,
                        size: 12,
                        color: FairColors.pineGreen,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        distanceLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: FairColors.pineGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Show on map',
            child: InkResponse(
              radius: 22,
              onTap: () => _showOnMap(context, ref, hit),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  Symbols.pin_drop_rounded,
                  size: 22,
                  color: FairColors.lakeBlue,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(SearchHit h) {
    switch (h.kind) {
      case SearchHitKind.building:
        switch (h.categoryKey) {
          case 'food':
            return Symbols.restaurant_rounded;
          case 'livestock':
            return Symbols.pets_rounded;
          case 'agriculture':
            return Symbols.eco_rounded;
          case 'entertainment':
            return Symbols.theater_comedy_rounded;
          case 'shopping':
            return Symbols.shopping_bag_rounded;
          case 'restroom':
            return Symbols.wc_rounded;
          case 'concert':
            return Symbols.music_note_rounded;
          default:
            return Symbols.location_on_rounded;
        }
      case SearchHitKind.vendor:
        return h.categoryKey == 'drink'
            ? Symbols.local_cafe_rounded
            : Symbols.restaurant_rounded;
      case SearchHitKind.event:
        return h.categoryKey == 'concert'
            ? Symbols.music_note_rounded
            : Symbols.event_rounded;
      case SearchHitKind.newFood:
        return Symbols.auto_awesome_rounded;
      case SearchHitKind.menuItem:
        return Symbols.lunch_dining_rounded;
    }
  }

  Color _colorFor(String? key, ColorScheme scheme) {
    if (key == null) return scheme.primary;
    return FairColors.category[key] ?? scheme.primary;
  }

  void _showOnMap(BuildContext context, WidgetRef ref, SearchHit hit) {
    final data = ref.read(fairDataProvider).valueOrNull;
    if (data != null) {
      switch (hit.kind) {
        case SearchHitKind.vendor:
          final v = hit.payload is Vendor
              ? hit.payload as Vendor
              : (hit.vendorId != null ? data.vendorById[hit.vendorId!] : null);
          if (v != null) ref.read(mapFocusProvider.notifier).focusVendor(v);
        case SearchHitKind.building:
          if (hit.payload is Building) {
            ref.read(mapFocusProvider.notifier).focusBuilding(hit.payload as Building);
          }
        case SearchHitKind.menuItem:
        case SearchHitKind.newFood:
          final vendorId = hit.vendorId ??
              (hit.payload is NewFood ? (hit.payload as NewFood).vendorId : null);
          if (vendorId != null) {
            final v = data.vendorById[vendorId];
            if (v != null) ref.read(mapFocusProvider.notifier).focusVendor(v);
          }
        default:
          break;
      }
    }
    GoRouter.of(context).go('/map');
  }
}

// ---------------------------------------------------------------------------
// Popular searches (persona-aware "trending" strip)
// ---------------------------------------------------------------------------

class _PopularChips extends StatelessWidget {
  const _PopularChips({required this.items, required this.onTap});
  final List<PopularSearch> items;
  final void Function(String query) onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final s in items)
            Tooltip(
              message: s.why,
              child: Semantics(
                button: true,
                label: 'Search for ${s.phrase}',
                child: Material(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => onTap(s.phrase),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.trending_up_rounded,
                            size: 14,
                            color: FairColors.brand,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            s.phrase,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: FairColors.slate900,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sort menu — relevance / near me
// ---------------------------------------------------------------------------

class _SortMenuButton extends ConsumerWidget {
  const _SortMenuButton({required this.current, required this.onChanged});
  final DirectorySort current;
  final ValueChanged<DirectorySort> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // We watch the live position so the menu can grey out "Near me" the
    // moment GPS goes away (e.g. user revokes permission mid-session).
    final posAsync = ref.watch(currentPositionProvider);
    final hasFix = posAsync.valueOrNull != null;
    final scheme = Theme.of(context).colorScheme;
    final disabledColor = scheme.onSurfaceVariant.withValues(alpha: 0.45);

    return PopupMenuButton<DirectorySort>(
      tooltip: 'Sort results',
      icon: Icon(
        Symbols.sort_rounded,
        semanticLabel:
            'Sort: ${current == DirectorySort.nearMe ? 'Near me' : 'Relevance'}',
      ),
      onSelected: (next) {
        // Guard the disabled state in onSelected too — PopupMenuItem with
        // enabled:false already blocks taps, but defence in depth.
        if (next == DirectorySort.nearMe && !hasFix) return;
        onChanged(next);
      },
      itemBuilder: (context) => [
        CheckedPopupMenuItem(
          value: DirectorySort.relevance,
          checked: current == DirectorySort.relevance,
          child: const Text('Relevance'),
        ),
        PopupMenuItem(
          value: DirectorySort.nearMe,
          enabled: hasFix,
          child: Tooltip(
            message: hasFix
                ? 'Closest to you first'
                : "Turn on location to sort by distance.",
            child: Row(
              children: [
                Icon(
                  current == DirectorySort.nearMe
                      ? Symbols.check_rounded
                      : Symbols.near_me_rounded,
                  size: 18,
                  color: hasFix ? null : disabledColor,
                ),
                const SizedBox(width: 12),
                Text(
                  'Near me',
                  style: TextStyle(color: hasFix ? null : disabledColor),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Auxiliary scan + sort helpers
// ---------------------------------------------------------------------------

/// Scans the raw data set for buildings/vendors/menu items that match the
/// chip's category/tag filters. Synthesises [SearchHit]s for each match so
/// the merge step can dedupe with the fuzzy-index results by hit id.
///
/// Used by chips like "Rides" and "New in 2026" where the search index
/// alone can't express the desired OR-of-categories filter.
List<SearchHit> _auxiliaryHits(QuickFilter filter, FairData data) {
  final out = <SearchHit>[];

  final buildingCats = filter.buildingCategoryAny;
  if (buildingCats != null) {
    for (final b in data.buildings) {
      if (buildingCats.contains(b.category)) {
        out.add(_buildingHit(b));
      }
    }
  }

  final vendorCats = filter.vendorCategoryAny;
  final nearBldgs = filter.vendorNearestBuildingAny;
  if (vendorCats != null || nearBldgs != null) {
    for (final v in data.vendors) {
      final byCat = vendorCats != null && vendorCats.contains(v.category);
      final byNear = nearBldgs != null &&
          v.nearestBuildingId != null &&
          nearBldgs.contains(v.nearestBuildingId);
      if (byCat || byNear) out.add(_vendorHit(v));
    }
  }

  final tagAny = filter.menuItemTagAny;
  if (tagAny != null) {
    for (final v in data.vendors) {
      for (final m in v.menu) {
        if (m.tags.any(tagAny.contains)) {
          out.add(_menuHit(v, m));
        }
      }
    }
  }

  return out;
}

/// Dedupes by hit id, preserving the order of [primary] first so the
/// fuzzy index's score-ranked top hits stay on top.
List<SearchHit> _mergeHits(List<SearchHit> primary, List<SearchHit> extras) {
  if (extras.isEmpty) return primary;
  final seen = <String>{for (final h in primary) h.id};
  final out = <SearchHit>[...primary];
  for (final h in extras) {
    if (seen.add(h.id)) out.add(h);
  }
  return out;
}

/// Applies the user-selected sort to [hits]. Falls back silently to
/// relevance order when "Near me" is selected but no fix is available
/// — the menu prevents that state, but defence in depth.
List<SearchHit> _applySort(
  List<SearchHit> hits,
  DirectorySort sort,
  FairData data,
  LatLng? userPos,
) {
  if (sort != DirectorySort.nearMe || userPos == null) return hits;
  final dist = const Distance();
  // Locatable hits sort by haversine distance; un-locatable (e.g. a menu
  // item with no anchor vendor) sink to the bottom in their original
  // relative order.
  final indexed = <_RankedHit>[];
  for (var i = 0; i < hits.length; i++) {
    final h = hits[i];
    final pos = _positionFor(h, data);
    indexed.add(_RankedHit(
      hit: h,
      origIndex: i,
      distanceMeters: pos == null ? null : dist.as(LengthUnit.Meter, userPos, pos),
    ));
  }
  indexed.sort((a, b) {
    final da = a.distanceMeters;
    final db = b.distanceMeters;
    if (da == null && db == null) return a.origIndex.compareTo(b.origIndex);
    if (da == null) return 1;
    if (db == null) return -1;
    return da.compareTo(db);
  });
  return indexed.map((r) => r.hit).toList(growable: false);
}

/// Resolves a hit to a fairgrounds anchor point. Walks the payload type
/// graph — events may resolve via their `buildingId`, new-foods and menu
/// items via their vendor.
LatLng? _positionFor(SearchHit h, FairData data) {
  final p = h.payload;
  if (p is Building) return p.location;
  if (p is Vendor) return p.location;
  if (p is FairEvent) {
    if (p.location != null) return p.location;
    final b = p.buildingId == null ? null : data.buildingById[p.buildingId];
    return b?.location;
  }
  if (p is NewFood) {
    final v = data.vendorById[p.vendorId];
    return v?.location;
  }
  if (p is MenuItem) {
    final vid = h.vendorId;
    if (vid == null) return null;
    return data.vendorById[vid]?.location;
  }
  return null;
}

class _RankedHit {
  _RankedHit({
    required this.hit,
    required this.origIndex,
    required this.distanceMeters,
  });
  final SearchHit hit;
  final int origIndex;
  final double? distanceMeters;
}

// --- ad-hoc SearchHit factories used by the auxiliary scan ---------------

SearchHit _buildingHit(Building b) {
  return SearchHit(
    id: 'building:${b.id}',
    kind: SearchHitKind.building,
    title: b.name,
    subtitle: b.description.isEmpty
        ? _humanCategoryFallback(b.category)
        : '${_humanCategoryFallback(b.category)} — ${b.description.split(RegExp(r'(?<=\.)\s')).first}',
    categoryKey: b.category,
    score: 0,
    payload: b,
  );
}

SearchHit _vendorHit(Vendor v) {
  final parts = <String>[];
  if (v.signatureItem != null && v.signatureItem!.isNotEmpty) {
    parts.add('Try the ${v.signatureItem}');
  }
  if (v.locationDescription.isNotEmpty) parts.add(v.locationDescription);
  return SearchHit(
    id: 'vendor:${v.id}',
    kind: SearchHitKind.vendor,
    title: v.name,
    subtitle: parts.isEmpty ? null : parts.join(' • '),
    categoryKey: v.category == 'drink' ? 'drink' : 'food',
    score: 0,
    payload: v,
    vendorId: v.id,
  );
}

SearchHit _menuHit(Vendor v, MenuItem m) {
  final slug = m.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
  return SearchHit(
    id: 'menu:${v.id}:$slug',
    kind: SearchHitKind.menuItem,
    title: m.name,
    subtitle: 'at ${v.name}'
        '${v.locationDescription.isNotEmpty ? ' — ${v.locationDescription}' : ''}',
    categoryKey: v.category == 'drink' ? 'drink' : 'food',
    score: 0,
    payload: m,
    vendorId: v.id,
  );
}

String _humanCategoryFallback(String key) {
  if (key.isEmpty) return '';
  return key[0].toUpperCase() + key.substring(1);
}

/// True when [p] is inside the fairgrounds bounding box.
/// Mirrors the identical helper in map_screen.dart.
bool _isInsideFairBounds(LatLng p) {
  const sw = FairConstants.fairSouthWest;
  const ne = FairConstants.fairNorthEast;
  return p.latitude >= sw.latitude &&
      p.latitude <= ne.latitude &&
      p.longitude >= sw.longitude &&
      p.longitude <= ne.longitude;
}

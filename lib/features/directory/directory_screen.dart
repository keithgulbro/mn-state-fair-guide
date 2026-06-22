import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/fair_colors.dart';
import '../../core/widgets/category_chip.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/fair_card.dart';
import '../../core/widgets/loading_skeleton.dart';
import '../../core/widgets/search_bar_field.dart';
import '../../core/widgets/section_header.dart';
import '../../data/models/building.dart';
import '../../data/models/event.dart';
import '../../data/models/new_food.dart';
import '../../data/models/vendor.dart';
import '../../data/repositories/fair_repository.dart';
import '../search/quick_filters.dart';
import '../search/recent_searches.dart';
import '../search/search_index.dart';
import 'detail_screen.dart';
import 'favorites.dart';

/// State of the directory screen — query string + selected quick filter id.
/// Kept in a tiny StateProvider so the search bar, filter row, and result
/// list can all listen without prop-drilling.
class _DirectoryUiState {
  const _DirectoryUiState({this.query = '', this.filterId});
  final String query;
  final String? filterId;

  _DirectoryUiState copyWith({String? query, Object? filterId = _sentinel}) =>
      _DirectoryUiState(
        query: query ?? this.query,
        filterId:
            identical(filterId, _sentinel) ? this.filterId : filterId as String?,
      );

  static const Object _sentinel = Object();

  bool get isIdle => query.trim().isEmpty && filterId == null;
}

final _directoryUiProvider =
    StateProvider<_DirectoryUiState>((ref) => const _DirectoryUiState());

/// Searchable, filterable, browsable directory. The second-most-used
/// screen after the map.
class DirectoryScreen extends ConsumerStatefulWidget {
  const DirectoryScreen({super.key, this.initialQuery, this.initialVendorId});

  /// Seeds the search box from a deep link, e.g. `/directory?q=new` (the
  /// "New foods → See all" CTA on Home).
  final String? initialQuery;

  /// A vendor id from a deep link, e.g. `/directory?vendor=<id>` (the Ask
  /// assistant's "open menu" hand-off). Resolved to the vendor's name and
  /// dropped into the search box once data loads.
  final String? initialVendorId;

  @override
  ConsumerState<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends ConsumerState<DirectoryScreen> {
  late final TextEditingController _controller;
  int _lastAnnouncedCount = -1;
  bool _appliedVendor = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery ?? '');
    final q = widget.initialQuery?.trim();
    if (q != null && q.isNotEmpty) {
      // Provider state can't be mutated during the build that follows
      // initState; seed it on the next frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(_directoryUiProvider.notifier).update(
                (s) => s.copyWith(query: q),
              );
        }
      });
    }
  }

  /// Resolve `?vendor=<id>` to the vendor's name and seed the search box. Runs
  /// from build once the async fair data is available (the id alone is a poor
  /// search term).
  void _maybeApplyVendorDeepLink(FairData data) {
    if (_appliedVendor) return;
    final id = widget.initialVendorId;
    if (id == null || id.isEmpty) return;
    _appliedVendor = true;
    final match = data.vendors.where((v) => v.id == id);
    if (match.isEmpty) return;
    final name = match.first.name;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.text = name;
      _controller.selection = TextSelection.collapsed(offset: name.length);
      ref.read(_directoryUiProvider.notifier).update(
            (s) => s.copyWith(query: name),
          );
    });
  }

  @override
  void didUpdateWidget(DirectoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // GoRouter reuses this screen across branch re-navigation, so a second
    // /directory?q=... (or ?vendor=...) updates widget params without re-running
    // initState. Re-seed when they change.
    final q = widget.initialQuery?.trim();
    if (q != null && q.isNotEmpty && q != oldWidget.initialQuery?.trim()) {
      _controller.text = q;
      _controller.selection = TextSelection.collapsed(offset: q.length);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(_directoryUiProvider.notifier).update(
                (s) => s.copyWith(query: q),
              );
        }
      });
    }
    if (widget.initialVendorId != oldWidget.initialVendorId) {
      _appliedVendor = false; // allow the new vendor deep link to apply
    }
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
    final loaded = dataAsync.valueOrNull;
    if (loaded != null) _maybeApplyVendorDeepLink(loaded);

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
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Find food, places, and events.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SearchBarField(
                      controller: _controller,
                      hintText: 'Try "parking", "4-H", "on a stick"...',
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
              loading: () => const [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _LoadingState(),
                ),
              ],
              error: (e, _) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Symbols.error_rounded,
                    title: "Couldn't load the directory",
                    message: 'Pull down to try again.',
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
    final isMySaved = ui.filterId == 'my-saved';
    final List<SearchHit> results;
    if (isMySaved) {
      // "My saved" enumerates the favorited items directly rather than the
      // (empty) filter query, then keeps only ids that are still favorited.
      final favorites = ref.watch(favoritesProvider);
      results = _savedHits(data, favorites);
    } else {
      final kinds = filter?.kinds;
      results = index.search(query, kinds: kinds, limit: 60);
    }

    // Announce result-count changes for screen readers (Semantics liveRegion).
    final countText = isMySaved
        ? 'You have ${results.length} saved items'
        : _resultCountText(results.length, query);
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
          child: isMySaved
              ? EmptyState(
                  icon: Symbols.star_outline_rounded,
                  title: 'Nothing saved yet',
                  message:
                      'Tap the star on any food, place, or event to keep it here.',
                )
              : EmptyState(
                  icon: Symbols.search_off_rounded,
                  title: 'No matches yet',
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
    return '$n $word';
  }

  /// Build the "My saved" result list. The search index only emits hits for a
  /// non-empty query, so we can't simply post-filter `index.search('')`.
  /// Instead we enumerate the loaded data and keep anything whose index id is
  /// in [favorites], reconstructing each hit with the same id scheme the index
  /// uses (`building:`, `vendor:`, `menu:`, `event:`, `newfood:`).
  List<SearchHit> _savedHits(FairData data, Set<String> favorites) {
    if (favorites.isEmpty) return const [];
    String slug(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    final out = <SearchHit>[];

    for (final b in data.buildings) {
      final id = 'building:${b.id}';
      if (!favorites.contains(id)) continue;
      out.add(SearchHit(
        id: id,
        kind: SearchHitKind.building,
        title: b.name,
        subtitle: b.description.isNotEmpty ? b.description : null,
        categoryKey: b.category,
        score: 0,
        payload: b,
      ));
    }

    for (final v in data.vendors) {
      final id = 'vendor:${v.id}';
      if (favorites.contains(id)) {
        out.add(SearchHit(
          id: id,
          kind: SearchHitKind.vendor,
          title: v.name,
          subtitle:
              v.locationDescription.isNotEmpty ? v.locationDescription : null,
          categoryKey: v.category == 'drink' ? 'drink' : 'food',
          score: 0,
          payload: v,
          vendorId: v.id,
        ));
      }
      for (final m in v.menu) {
        final mid = 'menu:${v.id}:${slug(m.name)}';
        if (!favorites.contains(mid)) continue;
        out.add(SearchHit(
          id: mid,
          kind: SearchHitKind.menuItem,
          title: m.name,
          subtitle: 'at ${v.name}',
          categoryKey: v.category == 'drink' ? 'drink' : 'food',
          score: 0,
          payload: m,
          vendorId: v.id,
        ));
      }
    }

    for (final e in data.events) {
      final id = 'event:${e.id}';
      if (!favorites.contains(id)) continue;
      out.add(SearchHit(
        id: id,
        kind: SearchHitKind.event,
        title: e.name,
        subtitle: e.locationDescription,
        categoryKey: e.category == 'concert' ? 'concert' : null,
        score: 0,
        payload: e,
        vendorId: e.buildingId,
      ));
    }

    for (final nf in data.newFoods) {
      final id = 'newfood:${nf.id}';
      if (!favorites.contains(id)) continue;
      final vendor = data.vendorById[nf.vendorId];
      out.add(SearchHit(
        id: id,
        kind: SearchHitKind.newFood,
        title: nf.name,
        subtitle: vendor != null ? 'New — ${vendor.name}' : 'New',
        categoryKey: 'sweet',
        score: 0,
        payload: nf,
        vendorId: nf.vendorId,
      ));
    }

    return out;
  }

  List<Widget> _buildIdleSlivers(BuildContext context) {
    final recent = ref.watch(recentSearchesProvider);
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
// Loading state
// ---------------------------------------------------------------------------

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: const [
          SkeletonCard(height: 88),
          SizedBox(height: 12),
          SkeletonCard(height: 88),
          SizedBox(height: 12),
          SkeletonCard(height: 88),
          SizedBox(height: 12),
          SkeletonCard(height: 88),
        ],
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
          // Center the natural-height pill in the row; a horizontal ListView
          // top-aligns items in its cross axis, which left the chip label
          // looking vertically off-center.
          return Center(
            child: CategoryChip.selectable(
              label: f.labelWithEmoji,
              selected: selectedId == f.id,
              category: _categoryForFilter(f),
              icon: null,
              onTap: () => onTap(f),
            ),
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
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final scaledMaxWidth = (180 / textScale).clamp(120.0, 180.0);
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
                          constraints: BoxConstraints(maxWidth: scaledMaxWidth),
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
    required this.categoryKey,
    required this.color,
    required this.fg,
    required this.query,
  });
  final String label;
  final String subtitle;
  final IconData icon;
  /// Category key used to look up the dark-mode accent via [FairColors.categoryAccent].
  final String categoryKey;
  final Color color;
  final Color fg;
  final String query;
}

const List<_CategoryTileSpec> _kCategoryTiles = [
  _CategoryTileSpec(
    label: 'Food',
    subtitle: 'Stands, signature bites',
    icon: Symbols.restaurant_rounded,
    categoryKey: 'food',
    color: FairColors.barnRed,
    fg: Colors.white,
    query: 'food',
  ),
  _CategoryTileSpec(
    label: 'Livestock',
    subtitle: 'Barns, shows, animals',
    icon: Symbols.pets_rounded,
    categoryKey: 'livestock',
    color: FairColors.dirtBrown,
    fg: Colors.white,
    query: 'livestock barn animals',
  ),
  _CategoryTileSpec(
    label: 'Events',
    subtitle: 'Today\'s schedule',
    icon: Symbols.event_rounded,
    categoryKey: 'exhibit',
    color: FairColors.lakeBlue,
    fg: Colors.white,
    query: 'event',
  ),
  _CategoryTileSpec(
    label: 'New foods',
    subtitle: 'The latest debut menu',
    icon: Symbols.auto_awesome_rounded,
    categoryKey: 'sweet',
    color: FairColors.cornYellow,
    fg: FairColors.ink,
    query: 'new',
  ),
  _CategoryTileSpec(
    label: 'Concerts',
    subtitle: 'Grandstand & stages',
    icon: Symbols.music_note_rounded,
    categoryKey: 'concert',
    color: FairColors.lakeBlueDark,
    fg: Colors.white,
    query: 'concert',
  ),
  _CategoryTileSpec(
    label: 'Kids & family',
    subtitle: 'Activities for little ones',
    icon: Symbols.child_care_rounded,
    categoryKey: 'kidway',
    color: FairColors.midwayPink,
    fg: Colors.white,
    query: 'kids family',
  ),
  _CategoryTileSpec(
    label: 'Free things',
    subtitle: 'No ticket needed',
    icon: Symbols.local_activity_rounded,
    categoryKey: 'agriculture',
    color: FairColors.pineGreen,
    fg: Colors.white,
    query: 'free',
  ),
  _CategoryTileSpec(
    label: 'Drinks',
    subtitle: 'Beer, wine, coffee',
    icon: Symbols.local_cafe_rounded,
    categoryKey: 'drink',
    color: FairColors.lakeBlue,
    fg: Colors.white,
    query: 'beer drinks bar',
  ),
  _CategoryTileSpec(
    label: '4-H',
    subtitle: 'Youth exhibits & livestock',
    icon: Symbols.emoji_events_rounded,
    categoryKey: 'livestock',
    color: Color(0xFF2E6B45),
    fg: Colors.white,
    query: '4-H youth livestock purple ribbon exhibit',
  ),
  _CategoryTileSpec(
    label: 'Parking',
    subtitle: 'Lots, gates, accessible spots',
    icon: Symbols.local_parking_rounded,
    categoryKey: 'parking',
    color: FairColors.info,
    fg: Colors.white,
    query: 'parking lot gate entrance',
  ),
];

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.tile, required this.onTap});
  final _CategoryTileSpec tile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    // In dark mode, use a lighter accent so the tile background has
    // sufficient contrast on the near-black surface; keep the original
    // saturated brand color in light mode.
    final tileColor = isDark
        ? FairColors.categoryAccent(tile.categoryKey, isDark: true)
            .withValues(alpha: 0.22)
        : tile.color;
    final iconColor = isDark
        ? FairColors.categoryAccent(tile.categoryKey, isDark: true)
        : tile.fg;
    final textColor = isDark ? theme.colorScheme.onSurface : tile.fg;
    return Semantics(
      button: true,
      label: '${tile.label}. ${tile.subtitle}',
      child: Material(
        color: tileColor,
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
                    color: iconColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(tile.icon, color: iconColor, size: 24),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tile.label,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tile.subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: textColor.withValues(alpha: 0.75),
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
    final isDark = theme.brightness == Brightness.dark;
    final color = _colorFor(hit.categoryKey, scheme, isDark: isDark);
    final favorited = ref.watch(favoritesProvider).contains(hit.id);

    return FairCard.tappable(
      onTap: onTap,
      categoryColor: color,
      showTopAccent: false,
      padding: const EdgeInsets.all(14),
      semanticLabel:
          '${hit.title}${favorited ? ', added to favorites' : ''}.',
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
                      Tooltip(
                        message: 'Remove from favorites',
                        child: Semantics(
                          label: 'Added to favorites',
                          child: InkResponse(
                            radius: 18,
                            onTap: () =>
                                ref.read(favoritesProvider.notifier).toggle(hit.id),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Symbols.star_rounded,
                                  size: 16, color: FairColors.cornYellowDark),
                            ),
                          ),
                        ),
                      ),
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
              ],
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Find on map',
            child: Semantics(
              button: true,
              label: 'Find on map',
              child: InkResponse(
                radius: 22,
                onTap: () => _showOnMap(context, hit),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(Symbols.map_rounded,
                      size: 22, color: scheme.onSurfaceVariant),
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

  Color _colorFor(String? key, ColorScheme scheme, {required bool isDark}) {
    if (key == null) return scheme.primary;
    return FairColors.categoryAccent(key, isDark: isDark);
  }

  void _showOnMap(BuildContext context, SearchHit hit) {
    final focusId = _focusIdFor(hit);
    GoRouter.of(context).push(
      focusId == null ? '/map' : '/map?focus=$focusId',
    );
  }

  /// Resolve a search hit to the building/vendor id the map can spotlight.
  /// Menu items and new foods point at their vendor; events point at their
  /// building. Anything unlocatable falls back to the full map.
  String? _focusIdFor(SearchHit hit) {
    final p = hit.payload;
    if (p is Building) return p.id;
    if (p is Vendor) return p.id;
    if (p is MenuItem) return hit.vendorId;
    if (p is NewFood) return p.vendorId;
    if (p is FairEvent) return p.buildingId;
    return hit.vendorId;
  }
}

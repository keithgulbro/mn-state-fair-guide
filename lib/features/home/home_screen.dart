import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/constants/fair_constants.dart';
import '../../core/theme/fair_colors.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/event.dart';
import '../../data/models/new_food.dart';
import '../../data/models/vendor.dart';
import '../../data/repositories/fair_repository.dart';
import '../map/map_focus.dart';
import '../personas/persona.dart';
import '../personas/persona_notifier.dart';

/// The home screen — the first thing fairgoers see when they open the app.
///
/// Intentionally low-density, high-contrast, and Minnesota-warm. Layout:
///   1. Red→yellow gradient sliver header with a pine-tree motif tucked
///      into the corner and the tagline in Fraunces.
///   2. A "status" card that flips between "Open today 9 AM – 10 PM" and
///      "Opens in N days" depending on the current date.
///   3. A 2×2 grid of oversized PersonaQuickAction tiles.
///   4. "New foods of 2026" horizontal carousel (skeleton until the
///      data agent ships `new_foods_2026.json`).
///   5. "Don't miss today" event preview.
///   6. Soft footer with a loon motif + signature.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _announcementVisible = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();
    final status = _FairStatus.compute(now);

    return Scaffold(
      backgroundColor: scheme.surface,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          FairAppBar(
            title: FairConstants.appTagline,
            subtitle: status.heroSubtitle,
            expandedHeight: 220,
            actions: [
              IconButton(
                tooltip: 'Fair news',
                icon: const Icon(
                  Symbols.newspaper_rounded,
                  color: Colors.white,
                ),
                onPressed: () => context.go('/news'),
              ),
              IconButton(
                tooltip: 'Settings and help',
                icon: const Icon(
                  Symbols.settings_rounded,
                  color: Colors.white,
                ),
                onPressed: () => context.go('/settings'),
              ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            sliver: SliverList.list(
              children: [
                _StatusCard(status: status),
                if (_announcementVisible) ...[
                  const SizedBox(height: 12),
                  AnnouncementBanner(
                    icon: Symbols.tips_and_updates_rounded,
                    message: status.bannerCopy,
                    onDismiss: () =>
                        setState(() => _announcementVisible = false),
                  ),
                ],
                const _TonightAtGrandstandTile(),
                const SizedBox(height: 24),
                Text(
                  'What can I help you with?',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pick a shortcut — or just ask.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                _QuickActionsGrid(),
                const SizedBox(height: 28),
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'New foods of 2026',
              subtitle: 'Fresh on the menu this year.',
              actionLabel: 'See all',
              onActionTap: () => context.go('/directory'),
            ),
          ),
          const SliverToBoxAdapter(child: _NewFoodsCarousel()),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
          SliverToBoxAdapter(
            child: SectionHeader(
              title: status.duringFair ? 'Don\'t miss today' : 'Coming up',
              subtitle: status.duringFair
                  ? 'Hand-picked highlights.'
                  : 'Mark your calendar.',
              actionLabel: 'See all',
              onActionTap: () => context.go('/today'),
            ),
          ),
          const _EventsList(),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
          const SliverToBoxAdapter(child: _HomeFooter()),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tonight at the Grandstand tile
// ---------------------------------------------------------------------------

/// Surfaces the next/today Grandstand concert near the top of the home feed.
///
/// Why this exists: the music persona reported the Grandstand-photo hero
/// route to parking, and tonight's headliner was buried under New Foods.
/// This tile pulls tonight's concert (or the next upcoming one) to the top
/// for personas that explicitly want it — music, first-time fairgoers, and
/// the default (no-persona) state. Other personas (foodie, family, teen,
/// livestock, accessibility) deliberately don't see it, to keep their home
/// digest on-topic.
///
/// Selection rule:
///   1. The next concert that is happening *today* and hasn't ended yet
///      (`now` is before `end`), OR
///   2. If nothing today qualifies, the soonest upcoming concert.
/// Hides entirely if neither is found.
class _TonightAtGrandstandTile extends ConsumerWidget {
  const _TonightAtGrandstandTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final persona = ref.watch(personaProvider);
    if (!_isRelevantPersona(persona)) return const SizedBox.shrink();

    final dataAsync = ref.watch(fairDataProvider);
    final data = dataAsync.valueOrNull;
    if (data == null) return const SizedBox.shrink();

    final now = DateTime.now();
    final pick = _pickConcert(data.events, now);
    if (pick == null) return const SizedBox.shrink();

    final isToday = pick.start.year == now.year &&
        pick.start.month == now.month &&
        pick.start.day == now.day;
    final eyebrow = isToday ? 'TONIGHT' : 'COMING UP';

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = FairColors.lakeBlueDark;

    final timeLabel = isToday
        ? DateFormat.jm().format(pick.start)
        : '${DateFormat.MMMd().format(pick.start)} · '
            '${DateFormat.jm().format(pick.start)}';

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: FairCard.tappable(
        onTap: () => _focusGrandstand(context, ref, data),
        categoryColor: accent,
        semanticLabel:
            '$eyebrow at the Grandstand: ${pick.name}, $timeLabel. '
            'Tap to find the Grandstand on the map.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Symbols.music_note_rounded,
                    size: 24,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$eyebrow AT THE GRANDSTAND',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        pick.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                InfoPill(
                  icon: Symbols.schedule_rounded,
                  label: timeLabel,
                  color: accent,
                ),
                if (pick.priceRange != null && pick.priceRange!.isNotEmpty)
                  InfoPill(
                    icon: Symbols.confirmation_number_rounded,
                    label: pick.priceRange!,
                    color: FairColors.barnRed,
                  )
                else if (!pick.ticketed)
                  const InfoPill(
                    icon: Symbols.celebration_rounded,
                    label: 'Free',
                    color: FairColors.pineGreen,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Symbols.directions_walk_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  'Find the Grandstand',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Icon(
                  Symbols.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Tile is shown only to personas that explicitly care about Grandstand
  /// concerts: music lovers, first-time fairgoers, and the unset (default)
  /// persona. Foodie/family/teen/livestock/accessibility skip it.
  static bool _isRelevantPersona(Persona? p) {
    if (p == null) return true;
    return p.id == Persona.music.id || p.id == Persona.explorer.id;
  }

  /// Picks the concert to spotlight:
  ///   1. The earliest concert that is happening today and hasn't ended.
  ///   2. Otherwise, the soonest upcoming concert.
  static FairEvent? _pickConcert(List<FairEvent> events, DateTime now) {
    final concerts = events.where((e) => e.category == 'concert').toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    if (concerts.isEmpty) return null;

    final todayPick = concerts.firstWhere(
      (e) =>
          e.start.year == now.year &&
          e.start.month == now.month &&
          e.start.day == now.day &&
          now.isBefore(e.end),
      orElse: () => _sentinel,
    );
    if (!identical(todayPick, _sentinel)) return todayPick;

    final upcoming = concerts.firstWhere(
      (e) => e.start.isAfter(now),
      orElse: () => _sentinel,
    );
    if (!identical(upcoming, _sentinel)) return upcoming;
    return null;
  }

  static void _focusGrandstand(
      BuildContext context, WidgetRef ref, FairData data) {
    final grandstand = data.buildingById['grandstand'];
    if (grandstand != null) {
      ref.read(mapFocusProvider.notifier).focusBuilding(grandstand);
    }
    context.go('/map');
  }
}

/// Sentinel used by `firstWhere` to distinguish "no match" from a real
/// FairEvent without resorting to nullable iterables.
final FairEvent _sentinel = FairEvent(
  id: '__none__',
  name: '',
  category: '',
  start: DateTime.fromMillisecondsSinceEpoch(0),
  end: DateTime.fromMillisecondsSinceEpoch(0),
  description: '',
);

// ---------------------------------------------------------------------------
// Status card
// ---------------------------------------------------------------------------

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status});
  final _FairStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = status.duringFair ? FairColors.success : FairColors.lakeBlue;

    return FairCard.elevated(
      categoryColor: accent,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              status.duringFair
                  ? Symbols.celebration_rounded
                  : Symbols.calendar_month_rounded,
              size: 30,
              color: accent,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status.headline,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  status.subline,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    InfoPill(
                      icon: Symbols.location_on_rounded,
                      label: 'Falcon Heights',
                      color: FairColors.lakeBlue,
                    ),
                    InfoPill(
                      icon: Symbols.confirmation_number_rounded,
                      label: status.duringFair ? 'Buy at gate' : 'Tickets soon',
                      color: FairColors.barnRed,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Quick actions grid (2×2)
// ---------------------------------------------------------------------------

class _QuickActionsGrid extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final persona = ref.watch(personaProvider);
    final actions = _actionsForPersona(persona);

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;
        final tileWidth = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final a in actions)
              SizedBox(
                width: tileWidth,
                child: PersonaQuickAction(
                  icon: a.icon,
                  title: a.title,
                  subtitle: a.subtitle,
                  color: a.color,
                  // /plan, /news, /persona, /settings are non-tab screens —
                  // push so the back button has somewhere to pop to. Tabs
                  // get .go so re-tapping doesn't grow the stack.
                  onTap: () => _isStackedRoute(a.route)
                      ? context.push(a.route)
                      : context.go(a.route),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Persona-shaped shortcuts. Same 5 baseline actions for everyone, but the
/// ORDER + which 4 surface at the top of the wrap pivots so each persona
/// sees the relevant tile first. Personas don't HIDE actions — they just
/// promote the right ones; the rest still scroll into view.
List<_QuickActionData> _actionsForPersona(Persona? persona) {
  final findFood = _QuickActionData(
    icon: Symbols.restaurant_rounded,
    title: 'Find food',
    subtitle: 'Cheese curds, mini donuts, scotch eggs — all of it.',
    color: FairColors.barnRed,
    route: '/directory',
  );
  final openMap = _QuickActionData(
    icon: Symbols.map_rounded,
    title: 'Open the map',
    subtitle: 'See where you are and what\'s nearby.',
    color: FairColors.lakeBlue,
    route: '/map',
  );
  final today = _QuickActionData(
    icon: Symbols.event_rounded,
    title: 'What\'s happening',
    subtitle: 'Concerts, parades, and animal judging today.',
    color: FairColors.pineGreen,
    route: '/today',
  );
  final ask = _QuickActionData(
    icon: Symbols.assistant_rounded,
    title: 'Ask the guide',
    subtitle: 'Type or say what you\'re looking for.',
    color: FairColors.cornYellowDark,
    route: '/ask',
  );
  final plan = _QuickActionData(
    icon: Symbols.travel_explore_rounded,
    title: 'Plan your visit',
    subtitle: 'Tickets, parking, transit, gates, & directions.',
    color: FairColors.midwayPink,
    route: '/plan',
  );
  // Persona-tuned slots replace `findFood` / `today` in the lead-off pair
  // so the first thing a Family / Music / Livestock visitor sees is the
  // thing they came for.
  switch (persona?.id) {
    case 'family':
      // Parents care about logistics first.
      return [
        _QuickActionData(
          icon: Symbols.wc_rounded,
          title: 'Nearest essentials',
          subtitle: 'Restrooms, nursing rooms, first aid.',
          color: FairColors.midwayPink,
          route: '/map',
        ),
        today,
        ask,
        findFood,
        plan,
      ];
    case 'foodie':
      return [findFood, openMap, ask, today, plan];
    case 'music':
      return [today, openMap, ask, findFood, plan];
    case 'livestock':
      return [today, openMap, findFood, ask, plan];
    case 'accessibility':
      return [
        plan,
        _QuickActionData(
          icon: Symbols.accessible_rounded,
          title: 'Accessible map',
          subtitle: 'Routes, accessible parking, quiet rooms.',
          color: FairColors.pineGreen,
          route: '/map',
        ),
        ask,
        today,
        findFood,
      ];
    case 'teen':
      return [openMap, ask, findFood, today, plan];
    default:
      return [findFood, openMap, today, ask, plan];
  }
}

/// Routes that are NOT in the bottom-nav tab stack — they need `push` so
/// the Material back button knows what to pop to.
bool _isStackedRoute(String r) =>
    r == '/plan' || r == '/news' || r == '/settings' || r == '/persona';

class _QuickActionData {
  const _QuickActionData({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.route,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final String route;
}

// ---------------------------------------------------------------------------
// New foods carousel
// ---------------------------------------------------------------------------

class _NewFoodsCarousel extends ConsumerWidget {
  const _NewFoodsCarousel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataAsync = ref.watch(fairDataProvider);
    final persona = ref.watch(personaProvider);

    return SizedBox(
      height: 200,
      child: dataAsync.when(
        loading: _skeleton,
        error: (_, _) => _skeleton(),
        data: (data) {
          final foods = _selectFoods(data.newFoods, persona);
          if (foods.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: EmptyState(
                icon: Symbols.restaurant_menu_rounded,
                title: 'Coming soon',
                message:
                    'The 2026 new-foods list lands later this summer. Check back.',
                padding: EdgeInsets.zero,
              ),
            );
          }
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: foods.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final f = foods[i];
              final vendor = data.vendorById[f.vendorId];
              return _NewFoodCard(food: f, vendor: vendor);
            },
          );
        },
      ),
    );
  }

  Widget _skeleton() => ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: 4,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, _) => const SizedBox(width: 240, child: SkeletonCard()),
      );

  /// Up to 8 new foods, with persona-driven biasing. Foodie sees everything;
  /// family deprioritizes alcohol-tagged items; teen prefers on-a-stick +
  /// sweet; livestock persona sees just a couple so the section stays brief.
  static List<NewFood> _selectFoods(List<NewFood> all, Persona? persona) {
    if (all.isEmpty) return const [];
    Iterable<NewFood> ranked = all;
    final tagsAvoid = <String>{};
    final tagsBoost = <String>{};
    var limit = 8;
    switch (persona?.id) {
      case 'family':
        tagsAvoid.add('alcohol');
        break;
      case 'teen':
        tagsBoost.addAll({'on_a_stick', 'sweet', 'new_2025', 'iconic'});
        break;
      case 'livestock':
        limit = 4;
        break;
      case 'accessibility':
        tagsAvoid.add('alcohol');
        limit = 6;
        break;
      default:
        break;
    }
    if (tagsAvoid.isNotEmpty) {
      ranked = ranked.where(
          (f) => !f.tags.any(tagsAvoid.contains));
    }
    final list = ranked.toList();
    if (tagsBoost.isNotEmpty) {
      list.sort((a, b) {
        final aHit = a.tags.any(tagsBoost.contains) ? 1 : 0;
        final bHit = b.tags.any(tagsBoost.contains) ? 1 : 0;
        return bHit - aHit;
      });
    }
    return list.take(limit).toList(growable: false);
  }
}

class _NewFoodCard extends StatelessWidget {
  const _NewFoodCard({required this.food, required this.vendor});
  final NewFood food;
  final Vendor? vendor;

  static const _icons = <String, IconData>{
    'on_a_stick': Symbols.kebab_dining_rounded,
    'sweet': Symbols.icecream_rounded,
    'fried': Symbols.outdoor_grill_rounded,
    'dairy': Symbols.local_drink_rounded,
    'spicy': Symbols.local_fire_department_rounded,
    'cheese': Symbols.local_pizza_rounded,
  };

  IconData get _icon {
    for (final t in food.tags) {
      if (_icons.containsKey(t)) return _icons[t]!;
    }
    return Symbols.restaurant_rounded;
  }

  Color get _color {
    if (food.tags.contains('sweet')) return FairColors.midwayPink;
    if (food.tags.contains('on_a_stick')) return FairColors.cornYellowDark;
    if (food.tags.contains('cheese')) return FairColors.cornYellow;
    if (food.tags.contains('dairy')) return FairColors.lakeBlue;
    return FairColors.barnRed;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final vendorName = vendor?.name ?? 'See the menu';
    return SizedBox(
      width: 240,
      child: FairCard.tappable(
        onTap: () => context.go('/directory'),
        categoryColor: _color,
        semanticLabel:
            '${food.name} from $vendorName${food.priceCents != null ? ', ${food.formattedPrice}' : ''}. Tap to browse new foods.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 52,
              width: 52,
              decoration: BoxDecoration(
                color: _color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(_icon, size: 28, color: _color),
            ),
            const SizedBox(height: 10),
            Text(
              food.name,
              style: theme.textTheme.titleMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              vendorName,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (food.priceCents != null)
                  InfoPill(
                    icon: Symbols.attach_money_rounded,
                    label: food.formattedPrice,
                    color: FairColors.pineGreen,
                  ),
                InfoPill(
                  icon: Symbols.new_releases_rounded,
                  label: 'New ${food.year}',
                  color: FairColors.barnRed,
                ),
                if (food.tags.contains('on_a_stick'))
                  const InfoPill(
                    icon: Symbols.kebab_dining_rounded,
                    label: 'On a stick',
                    color: FairColors.cornYellowDark,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Don't miss today / Coming up
// ---------------------------------------------------------------------------

class _EventsList extends ConsumerWidget {
  const _EventsList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataAsync = ref.watch(fairDataProvider);
    final persona = ref.watch(personaProvider);
    return dataAsync.when(
      loading: () => const SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverToBoxAdapter(
          child: Column(
            children: [
              SkeletonListItem(),
              SizedBox(height: 10),
              SkeletonListItem(),
            ],
          ),
        ),
      ),
      error: (_, _) => const SliverToBoxAdapter(child: SizedBox.shrink()),
      data: (data) {
        final events = _selectEvents(data, persona);
        if (events.isEmpty) {
          return SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(
              child: EmptyState(
                icon: Symbols.event_rounded,
                title: 'No events to highlight yet',
                message: 'Once the 2026 schedule fills in, picks land here.',
                padding: EdgeInsets.zero,
              ),
            ),
          );
        }
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList.separated(
            itemCount: events.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final e = events[i];
              final building = e.buildingId == null
                  ? null
                  : data.buildingById[e.buildingId];
              return _EventRow(event: e, locationLabel: building?.name);
            },
          ),
        );
      },
    );
  }

  /// Selects up to 3 upcoming events to highlight on the home digest.
  ///
  /// Order:
  ///   1. Anything happening today (during the fair).
  ///   2. Soonest events in the future.
  /// Persona biasing: pin one persona-aligned event to the top when
  /// possible (e.g. livestock persona sees a judging event first).
  static List<FairEvent> _selectEvents(FairData data, Persona? persona) {
    final now = DateTime.now();
    final upcoming = data.events.where((e) => !e.end.isBefore(now)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    if (upcoming.isEmpty) return const [];

    if (persona == null) return upcoming.take(3).toList(growable: false);

    final featured = persona.featuredCategories.toSet();
    final skip = persona.skipsByDefault.toSet();
    final filtered =
        upcoming.where((e) => !skip.contains(e.category)).toList();

    // Promote one persona-aligned event to the top if we have one.
    final headlineIdx =
        filtered.indexWhere((e) => featured.contains(e.category));
    if (headlineIdx > 0) {
      final headline = filtered.removeAt(headlineIdx);
      filtered.insert(0, headline);
    }
    return filtered.take(3).toList(growable: false);
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, this.locationLabel});
  final FairEvent event;
  final String? locationLabel;

  static const _categoryIcons = <String, IconData>{
    'concert': Symbols.music_note_rounded,
    'livestock': Symbols.pets_rounded,
    'judging': Symbols.workspace_premium_rounded,
    'competition': Symbols.workspace_premium_rounded,
    'parade': Symbols.celebration_rounded,
    'demo': Symbols.school_rounded,
    'special_day': Symbols.calendar_today_rounded,
    'kids': Symbols.child_care_rounded,
    'food': Symbols.restaurant_rounded,
    'agriculture': Symbols.eco_rounded,
    'exhibit': Symbols.museum_rounded,
  };

  IconData get _icon =>
      _categoryIcons[event.category] ?? Symbols.event_rounded;

  Color get _color =>
      FairColors.category[event.category] ?? FairColors.lakeBlue;

  String get _whenLabel {
    final now = DateTime.now();
    final isToday = event.start.year == now.year &&
        event.start.month == now.month &&
        event.start.day == now.day;
    final dateLabel = isToday ? 'Today' : DateFormat.MMMd().format(event.start);
    final timeLabel = DateFormat.jm().format(event.start);
    return '$dateLabel · $timeLabel';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FairCard.tappable(
      onTap: () => context.go('/today'),
      leadingIcon: _icon,
      leadingIconColor: _color,
      categoryColor: _color,
      title: event.name,
      subtitle: locationLabel == null
          ? _whenLabel
          : '$locationLabel • $_whenLabel',
      trailing: Icon(
        Symbols.chevron_right_rounded,
        color: scheme.onSurfaceVariant,
      ),
      semanticLabel:
          '${event.name}, ${locationLabel ?? "fairgrounds"}, $_whenLabel.',
    );
  }
}


// ---------------------------------------------------------------------------
// Footer
// ---------------------------------------------------------------------------

class _HomeFooter extends StatelessWidget {
  const _HomeFooter();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            height: 28,
            child: MnMotif(
              variant: MnMotifVariant.lake,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
              size: const Size(220, 28),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 56,
            child: MnMotif(
              variant: MnMotifVariant.loon,
              color: FairColors.lakeBlue,
              size: const Size(86, 56),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Made for fairgoers, with love from Minnesota.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Status computation
// ---------------------------------------------------------------------------

class _FairStatus {
  const _FairStatus({
    required this.duringFair,
    required this.daysUntil,
    required this.headline,
    required this.subline,
    required this.heroSubtitle,
    required this.bannerCopy,
  });

  final bool duringFair;
  final int daysUntil;
  final String headline;
  final String subline;
  final String heroSubtitle;
  final String bannerCopy;

  factory _FairStatus.compute(DateTime now) {
    final start = FairConstants.fairStart2026;
    final end = FairConstants.fairEnd2026;
    final today = DateTime(now.year, now.month, now.day);

    if (today.isBefore(start)) {
      final days = start.difference(today).inDays;
      return _FairStatus(
        duringFair: false,
        daysUntil: days,
        headline: days == 1 ? 'Opens tomorrow' : 'Opens in $days days',
        subline: 'August 27 – September 7, 2026',
        heroSubtitle: 'Counting down to the Great Minnesota Get-Together.',
        bannerCopy: days > 30
            ? 'Save the dates — the 2026 Fair runs Aug 27 through Labor Day.'
            : 'The fair is almost here! Pack sunscreen and a sweet tooth.',
      );
    }
    if (today.isAfter(end)) {
      return const _FairStatus(
        duringFair: false,
        daysUntil: 0,
        headline: 'See you next year!',
        subline: 'The 2026 fair has ended.',
        heroSubtitle: 'Thanks for coming to the Great Minnesota Get-Together.',
        bannerCopy:
            'Missed something? Browse the directory to see what we had this year.',
      );
    }
    // During fair. Per assets/data/fair_info.json: general admission is
    // 7 AM – 9 PM; most buildings open 9 AM – 9 PM; fairgrounds stay
    // open until 11 PM. The 10 PM headline was a fact-bug.
    return const _FairStatus(
      duringFair: true,
      daysUntil: 0,
      headline: 'Open today',
      subline: '7:00 AM – 9:00 PM  ·  Buildings 9 AM – 9 PM',
      heroSubtitle: 'Today at the Great Minnesota Get-Together.',
      bannerCopy:
          'Heads up: the Skyride closes 30 minutes before park close.',
    );
  }
}

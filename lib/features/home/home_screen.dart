import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/constants/fair_constants.dart';
import '../../core/widgets/fair_photo.dart';
import '../../core/theme/fair_colors.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/event.dart';
import '../../data/models/new_food.dart';
import '../../data/models/vendor.dart';
import '../../data/repositories/fair_repository.dart';
import '../directory/detail_screen.dart';
import '../personas/persona.dart';
import '../personas/persona_notifier.dart';

/// The home screen — the first thing fairgoers see when they open the app.
///
/// Intentionally low-density, high-contrast, and Minnesota-warm. Layout:
///   1. Red→yellow gradient sliver header with a pine-tree motif tucked
///      into the corner and the tagline in Fraunces.
///   2. A "status" card that flips between "Open today 7 AM – 9 PM" and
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
    final persona = ref.watch(personaProvider);

    return Scaffold(
      backgroundColor: scheme.surface,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          FairAppBar(
            title: 'The Great MN Get-Together',
            collapsedTitle: 'MN State Fair',
            eyebrow: status.duringFair
                ? 'OPEN TODAY  ·  AUG 27 – SEP 7'
                : status.daysUntil > 0
                    ? 'OPENS IN ${status.daysUntil} DAYS  ·  AUG 27 – SEP 7'
                    : 'AUG 27 – SEP 7, 2026',
            backgroundPhoto: FairPhotos.crowdsGrandstand,
            expandedHeight: 158,
            actions: [
              IconButton(
                tooltip: 'Fair news',
                icon: const Icon(
                  Symbols.newspaper_rounded,
                  color: Colors.white,
                ),
                onPressed: () => context.push('/news'),
              ),
              IconButton(
                tooltip: 'Settings and help',
                icon: const Icon(
                  Symbols.settings_rounded,
                  color: Colors.white,
                ),
                onPressed: () => context.push('/settings'),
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
                    icon: Symbols.campaign_rounded,
                    message: status.bannerCopy,
                    onDismiss: () =>
                        setState(() => _announcementVisible = false),
                  ),
                ],
                if (persona == null) ...[
                  const SizedBox(height: 12),
                  const _PersonaPromptCard(),
                ],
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
              // Year-agnostic: the carousel shows the prior year's list until
              // the current year's new foods publish (the subtitle says so).
              title: 'New foods',
              subtitle:
                  "2025 fan favorites — the 2026 list drops this summer.",
              actionLabel: 'See all →',
              onActionTap: () => context.go('/directory?q=new'),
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
// Status card
// ---------------------------------------------------------------------------

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status});
  final _FairStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // During the fair: green celebration. Counting down: warm amber — feels
    // anticipatory rather than the cool blue that read as "informational."
    final accent =
        status.duringFair ? FairColors.success : FairColors.harvestAmber;

    return FairCard.elevated(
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
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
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
                    Semantics(
                      button: true,
                      excludeSemantics: true,
                      label: 'St. Paul, Minnesota. Tap to plan your visit.',
                      child: GestureDetector(
                        onTap: () => context.push('/plan'),
                        child: const InfoPill(
                          icon: Symbols.location_on_rounded,
                          label: 'St. Paul, MN',
                          color: FairColors.lakeBlue,
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      excludeSemantics: true,
                      label: status.duringFair
                          ? 'Tickets: buy at gate. Tap to plan your visit.'
                          : 'Tickets: save \$3, buy now. Tap to plan your visit.',
                      child: GestureDetector(
                        onTap: () => context.push('/plan'),
                        child: InfoPill(
                          icon: Symbols.confirmation_number_rounded,
                          label: status.duringFair ? 'Buy at gate' : 'Save \$3 — buy now',
                          color: FairColors.barnRed,
                        ),
                      ),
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

class _QuickActionsGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final actions = <_QuickActionData>[
      _QuickActionData(
        icon: Symbols.restaurant_rounded,
        title: 'Find food',
        subtitle: 'Cheese curds, mini donuts, scotch eggs — all of it.',
        color: FairColors.barnRed,
        route: '/directory',
      ),
      _QuickActionData(
        icon: Symbols.map_rounded,
        title: 'Open the map',
        subtitle: 'See where you are and what\'s nearby.',
        color: FairColors.lakeBlue,
        route: '/map',
      ),
      _QuickActionData(
        icon: Symbols.event_rounded,
        title: 'What\'s happening',
        subtitle: 'Concerts, parades, and animal judging today.',
        color: FairColors.pineGreen,
        route: '/today',
      ),
      _QuickActionData(
        icon: Symbols.assistant_rounded,
        title: 'Ask the guide',
        subtitle: 'Type or say what you\'re looking for.',
        color: FairColors.cornYellowDark,
        route: '/ask',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 10.0;
        const tileHeight = 158.0;
        final tileWidth = (constraints.maxWidth - spacing) / 2;

        final rows = <Widget>[];
        for (var i = 0; i < actions.length; i += 2) {
          final left = actions[i];
          final right = i + 1 < actions.length ? actions[i + 1] : null;
          rows.add(Row(
            children: [
              SizedBox(
                width: tileWidth,
                height: tileHeight,
                child: PersonaQuickAction(
                  icon: left.icon,
                  title: left.title,
                  subtitle: left.subtitle,
                  color: left.color,
                  onTap: () {
                    // Non-tab routes use push() so the system back button
                    // returns to Home with history intact; tab routes use go().
                    const stacked = {'/plan', '/news', '/settings', '/persona'};
                    stacked.contains(left.route)
                        ? context.push(left.route)
                        : context.go(left.route);
                  },
                ),
              ),
              if (right != null) ...[
                const SizedBox(width: spacing),
                SizedBox(
                  width: tileWidth,
                  height: tileHeight,
                  child: PersonaQuickAction(
                    icon: right.icon,
                    title: right.title,
                    subtitle: right.subtitle,
                    color: right.color,
                    onTap: () {
                      const stacked = {'/plan', '/news', '/settings', '/persona'};
                      stacked.contains(right.route)
                          ? context.push(right.route)
                          : context.go(right.route);
                    },
                  ),
                ),
              ],
            ],
          ));
          if (i + 2 < actions.length) rows.add(const SizedBox(height: spacing));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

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
        error: (_, _) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: EmptyState(
            icon: Symbols.error_rounded,
            title: "Couldn't load new foods",
            message: 'Check your connection and try again.',
            padding: EdgeInsets.zero,
          ),
        ),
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
      error: (_, _) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverToBoxAdapter(
          child: EmptyState(
            icon: Symbols.error_rounded,
            title: "Couldn't load events",
            message: 'Check your connection and try again.',
            padding: EdgeInsets.zero,
          ),
        ),
      ),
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
  /// Personas describe interests in a logistics-flavored vocabulary
  /// (`entertainment`, `kidway`, `food`, ...) that does not match the event
  /// taxonomy in events.json (`concert`, `free_entertainment`, `exhibit`, ...).
  /// This bridges the two so persona biasing actually fires. Personas that map
  /// to nothing here (driver, transit, accessibility) simply don't bias events.
  static const _personaCatToEventCats = <String, List<String>>{
    'entertainment': ['concert', 'free_entertainment', 'parade', 'special_event'],
    'music': ['concert', 'free_entertainment'],
    'concert': ['concert'],
    'food': ['demo'],
    'kidway': ['kids'],
    'kids': ['kids'],
    'midway': ['kids'],
    'livestock': ['competition', 'exhibit'],
    'agriculture': ['exhibit', 'demo'],
  };

  static Set<String> _toEventCategories(List<String> personaCats) {
    final out = <String>{};
    for (final c in personaCats) {
      out.add(c); // allow a persona cat that is already an event category
      out.addAll(_personaCatToEventCats[c] ?? const []);
    }
    return out;
  }

  static List<FairEvent> _selectEvents(FairData data, Persona? persona) {
    final now = DateTime.now();
    final upcoming = data.events.where((e) => !e.end.isBefore(now)).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    if (upcoming.isEmpty) return const [];

    if (persona == null) return upcoming.take(3).toList(growable: false);

    final featured = _toEventCategories(persona.featuredCategories);
    // On a conflict (a category both featured and skipped after mapping),
    // showing wins — don't filter out something the persona also likes.
    final skip = _toEventCategories(persona.skipsByDefault).difference(featured);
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
    'free_entertainment': Symbols.theater_comedy_rounded,
    'special_event': Symbols.star_rounded,
  };

  IconData get _icon =>
      _categoryIcons[event.category] ?? Symbols.event_rounded;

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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Use the brightness-aware category accent so the leading icon stays
    // legible on the near-black dark-mode card surface.
    final color = FairColors.categoryAccent(
      event.category,
      isDark: theme.brightness == Brightness.dark,
    );
    final whenLabel = _whenLabel;
    return FairCard.tappable(
      // Opens the event's detail screen. The shared /detail GoRoute isn't
      // wired up yet, so push DetailScreen directly with the event payload —
      // same pattern the directory uses to open details.
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DetailScreen(payload: event),
        ),
      ),
      leadingIcon: _icon,
      leadingIconColor: color,
      title: event.name,
      subtitle: locationLabel == null
          ? whenLabel
          : '$locationLabel • $whenLabel',
      trailing: Icon(
        Symbols.chevron_right_rounded,
        color: scheme.onSurfaceVariant,
      ),
      semanticLabel:
          '${event.name}, ${locationLabel ?? "fairgrounds"}, $whenLabel.',
    );
  }
}


// ---------------------------------------------------------------------------
// Persona discovery prompt
// ---------------------------------------------------------------------------

/// Shown on Home only while no persona is set. Tapping opens the persona
/// picker so we can bubble the most relevant food, shows, and places to the
/// top of the experience.
class _PersonaPromptCard extends StatelessWidget {
  const _PersonaPromptCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FairCard.tappable(
      onTap: () => context.push('/persona'),
      leadingIcon: Symbols.tune_rounded,
      leadingIconColor: FairColors.lakeBlue,
      title: 'How are you experiencing the fair?',
      subtitle:
          "We'll bubble the most relevant food, shows, and places to the top",
      trailing: Icon(
        Symbols.chevron_right_rounded,
        color: scheme.onSurfaceVariant,
      ),
      semanticLabel:
          "How are you experiencing the fair? We'll bubble the most relevant food, shows, and places to the top. Tap to choose.",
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
        subline: 'Daily 7 AM – 9 PM · Buy tickets online, save \$3',
        heroSubtitle: 'Counting down to the Great Minnesota Get-Together.',
        bannerCopy: days > 30
            ? 'Tip: Online tickets are \$17 — save \$3 vs. the gate. Free Park & Ride from 33 metro lots.'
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
    // During fair.
    return const _FairStatus(
      duringFair: true,
      daysUntil: 0,
      headline: 'Open today',
      subline: '7:00 AM – 9:00 PM',
      heroSubtitle: 'Today at the Great Minnesota Get-Together.',
      bannerCopy:
          'Heads up: the Skyride closes 30 minutes before park close.',
    );
  }
}

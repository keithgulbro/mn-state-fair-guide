import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/constants/fair_constants.dart';
import '../../core/theme/fair_colors.dart';
import '../../core/widgets/widgets.dart';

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
                  onTap: () => context.go(a.route),
                ),
              ),
          ],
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

class _NewFoodsCarousel extends StatelessWidget {
  const _NewFoodsCarousel();

  static const _foods = <_NewFoodPreview>[
    _NewFoodPreview(
      name: 'Walleye Mac Bites',
      vendor: 'Giggles\' Campfire Grill',
      price: '\$9',
      onAStick: false,
      icon: Symbols.set_meal_rounded,
      color: FairColors.lakeBlue,
    ),
    _NewFoodPreview(
      name: 'Honey-Lavender Lemonade',
      vendor: 'Minnesota Honey Producers',
      price: '\$7',
      onAStick: false,
      icon: Symbols.local_drink_rounded,
      color: FairColors.cornYellowDark,
    ),
    _NewFoodPreview(
      name: 'Mini Donut Sundae',
      vendor: 'Mini Donut Family',
      price: '\$10',
      onAStick: false,
      icon: Symbols.icecream_rounded,
      color: FairColors.midwayPink,
    ),
    _NewFoodPreview(
      name: 'Bison Brat on a Stick',
      vendor: 'Giggles\' Campfire Grill',
      price: '\$11',
      onAStick: true,
      icon: Symbols.outdoor_grill_rounded,
      color: FairColors.barnRed,
    ),
    _NewFoodPreview(
      name: 'Sweet Corn Tamale',
      vendor: 'Tejas Express',
      price: '\$8',
      onAStick: false,
      icon: Symbols.local_pizza_rounded,
      color: FairColors.pineGreen,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 188,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: _foods.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final f = _foods[i];
          return SizedBox(
            width: 240,
            child: FairCard.tappable(
              onTap: () => context.go('/directory'),
              categoryColor: f.color,
              semanticLabel:
                  '${f.name} from ${f.vendor}, ${f.price}${f.onAStick ? ', on a stick' : ''}. Tap to browse new foods.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 56,
                    width: 56,
                    decoration: BoxDecoration(
                      color: f.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(f.icon, size: 32, color: f.color),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    f.name,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    f.vendor,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      InfoPill(
                        icon: Symbols.attach_money_rounded,
                        label: f.price,
                        color: FairColors.pineGreen,
                      ),
                      const InfoPill(
                        icon: Symbols.new_releases_rounded,
                        label: 'New 2026',
                        color: FairColors.barnRed,
                      ),
                      if (f.onAStick)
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
        },
      ),
    );
  }
}

class _NewFoodPreview {
  const _NewFoodPreview({
    required this.name,
    required this.vendor,
    required this.price,
    required this.onAStick,
    required this.icon,
    required this.color,
  });
  final String name;
  final String vendor;
  final String price;
  final bool onAStick;
  final IconData icon;
  final Color color;
}

// ---------------------------------------------------------------------------
// Don't miss today / Coming up
// ---------------------------------------------------------------------------

class _EventsList extends StatelessWidget {
  const _EventsList();

  static const _events = <_EventPreview>[
    _EventPreview(
      title: 'Bonnie Raitt: Live 2026',
      where: 'Grandstand',
      when: 'Aug 27 · 7:00 PM',
      category: 'concert',
      icon: Symbols.music_note_rounded,
    ),
    _EventPreview(
      title: 'Llama & Alpaca Costume Contest',
      where: 'Compeer Arena',
      when: 'Sep 1 · 1:00 PM',
      category: 'livestock',
      icon: Symbols.pets_rounded,
    ),
    _EventPreview(
      title: 'CHS Miracle of Birth Center',
      where: 'Lee & Rose Warner Coliseum',
      when: 'Daily · 9 AM – 9 PM',
      category: 'exhibit',
      icon: Symbols.cruelty_free_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverList.separated(
        itemCount: _events.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final e = _events[i];
          final color =
              FairColors.category[e.category] ?? FairColors.barnRed;
          return FairCard.tappable(
            onTap: () => context.go('/today'),
            leadingIcon: e.icon,
            leadingIconColor: color,
            categoryColor: color,
            title: e.title,
            subtitle: '${e.where} • ${e.when}',
            trailing: Icon(
              Symbols.chevron_right_rounded,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            semanticLabel:
                '${e.title}, ${e.where}, ${e.when}. Double tap for details.',
          );
        },
      ),
    );
  }
}

class _EventPreview {
  const _EventPreview({
    required this.title,
    required this.where,
    required this.when,
    required this.category,
    required this.icon,
  });
  final String title;
  final String where;
  final String when;
  final String category;
  final IconData icon;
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
    // During fair.
    return const _FairStatus(
      duringFair: true,
      daysUntil: 0,
      headline: 'Open today',
      subline: '9:00 AM – 10:00 PM',
      heroSubtitle: 'Today at the Great Minnesota Get-Together.',
      bannerCopy:
          'Heads up: the Skyride closes 30 minutes before park close.',
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/fair_constants.dart';
import '../../core/theme/fair_colors.dart';
import '../../core/widgets/fair_photo.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/building.dart';
import '../../data/models/event.dart';
import '../../data/repositories/fair_repository.dart';
import '../../services/news_service.dart';
import '../directory/detail_screen.dart';
import '../map/map_focus.dart';
import '../personas/persona.dart';
import '../personas/persona_notifier.dart';

// ---------------------------------------------------------------------------
// Fair phase — drives the entire Today tab layout.
// ---------------------------------------------------------------------------

enum _FairPhase { preFair, duringFair, postFair }

_FairPhase _fairPhaseFor(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final start = FairConstants.fairStart2026;
  final end = FairConstants.fairEnd2026;
  if (today.isBefore(start)) return _FairPhase.preFair;
  if (today.isAfter(end)) return _FairPhase.postFair;
  return _FairPhase.duringFair;
}

// ---------------------------------------------------------------------------
// Root widget — branches on fair phase before touching any data.
// ---------------------------------------------------------------------------

/// The "Today" tab.
///
/// **Three distinct modes — hard-branched on fair phase:**
///
/// • Pre-fair  → live countdown + news feed + get-ready actions.
///               Day-picker and schedule are intentionally hidden —
///               they're useless and confusing before the fair opens.
///
/// • During    → full time-bucketed schedule with day-picker and
///               category filters (unchanged from the original design).
///
/// • Post-fair → wrap-up card + highlights + "see you next year".
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final phase = _fairPhaseFor(now);
    final theme = Theme.of(context);

    // Pre-fair and post-fair don't need event data to render usefully.
    // Load it in the background anyway so it's warm when the fair opens.
    final dataAsync = ref.watch(fairDataProvider);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        backgroundColor: theme.colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          switch (phase) {
            _FairPhase.preFair => 'Countdown',
            _FairPhase.duringFair => 'Today',
            _FairPhase.postFair => 'Wrap-up',
          },
        ),
      ),
      body: switch (phase) {
        _FairPhase.preFair => _PreFairTab(dataAsync: dataAsync),
        _FairPhase.postFair => _PostFairTab(dataAsync: dataAsync),
        _FairPhase.duringFair => dataAsync.when(
            loading: () => const _LoadingState(),
            error: (e, _) => EmptyState(
              icon: Symbols.error_outline_rounded,
              title: 'Couldn\'t load today',
              message: 'Something went sideways loading the schedule. Pull down to try again.',
            ),
            data: (data) => _TodayBody(data: data),
          ),
      },
    );
  }
}

// ---------------------------------------------------------------------------
// PRE-FAIR TAB
// ---------------------------------------------------------------------------

class _PreFairTab extends ConsumerWidget {
  const _PreFairTab({required this.dataAsync});
  final AsyncValue<FairData> dataAsync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final newsAsync = ref.watch(newsFeedProvider);
    final data = dataAsync.valueOrNull;

    // Pre-compute announced events, split into concerts + other.
    // Concerts get their own section so they're never buried under
    // judging and exhib events. Both lists: future-only, sorted ascending.
    final now = DateTime.now();
    final allUpcoming = data == null
        ? <FairEvent>[]
        : (data.events
                .where((ev) => ev.start.isAfter(now))
                .toList()
              ..sort((a, b) => a.start.compareTo(b.start)));
    final concerts = allUpcoming
        .where((ev) => ev.category == 'concert')
        .take(8)
        .toList(growable: false);
    final upcoming = allUpcoming
        .where((ev) => ev.category != 'concert')
        .take(6)
        .toList(growable: false);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        // ── Live countdown ────────────────────────────────────────────
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
          sliver: SliverToBoxAdapter(child: _LiveCountdown()),
        ),

        // ── Get ready quick actions ───────────────────────────────────
        const SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
          sliver: SliverToBoxAdapter(child: _GetReadyStrip()),
        ),

        // ── Grandstand concerts ───────────────────────────────────────
        if (concerts.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Grandstand concerts',
              subtitle: 'The 2026 lineup — tap any show for tickets.',
              actionLabel: 'All dates',
              onActionTap: () => GoRouter.of(context).go('/today'),
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            sliver: SliverList.separated(
              itemCount: concerts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) =>
                  _AnnouncedEventRow(event: concerts[i]),
            ),
          ),
        ],

        // ── Other announced events ────────────────────────────────────
        if (upcoming.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Also announced',
              subtitle: 'Confirmed for 2026 — schedule fills in closer to opening.',
              actionLabel: 'See all',
              onActionTap: () => GoRouter.of(context).go('/today'),
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            sliver: SliverList.separated(
              itemCount: upcoming.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) =>
                  _AnnouncedEventRow(event: upcoming[i]),
            ),
          ),
        ],

        // ── News feed ─────────────────────────────────────────────────
        SliverToBoxAdapter(
          child: SectionHeader(
            title: 'Fair news',
            subtitle: 'Official updates and announcements.',
            actionLabel: 'All news',
            onActionTap: () => GoRouter.of(context).go('/news'),
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          sliver: newsAsync.when(
            loading: () => SliverList.list(children: const [
              SkeletonCard(),
              SizedBox(height: 10),
              SkeletonCard(),
            ]),
            error: (_, _) => const SliverToBoxAdapter(
              child: _NewsErrorCard(),
            ),
            data: (items) {
              if (items.isEmpty) {
                return const SliverToBoxAdapter(child: _NoNewsYetCard());
              }
              return SliverList.separated(
                itemCount: items.take(6).length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) =>
                    _PreFairNewsCard(item: items[i]),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ── Live ticking countdown ────────────────────────────────────────────────

class _LiveCountdown extends StatefulWidget {
  const _LiveCountdown();
  @override
  State<_LiveCountdown> createState() => _LiveCountdownState();
}

class _LiveCountdownState extends State<_LiveCountdown> {
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = _calc();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _remaining = _calc());
    });
  }

  Duration _calc() {
    final target = FairConstants.fairStart2026;
    final now = DateTime.now();
    if (now.isAfter(target)) return Duration.zero;
    return target.difference(now);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = _remaining.inDays;
    final hours = _remaining.inHours.remainder(24);
    final minutes = _remaining.inMinutes.remainder(60);
    final seconds = _remaining.inSeconds.remainder(60);

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A1A1A),
            Color(0xFF0A0A0A),
            Color(0xFFAB6C00),  // lighter end — stays golden, not muddy
          ],
          stops: [0.0, 0.55, 1.0],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                    width: 0.5,
                  ),
                ),
                child: Text(
                  'THE FAIR OPENS',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'August 27 – September 7, 2026',
            style: theme.textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),
          // Countdown units grid.
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _CountUnit(value: days, label: days == 1 ? 'Day' : 'Days'),
              _CountDivider(),
              _CountUnit(value: hours, label: 'Hrs'),
              _CountDivider(),
              _CountUnit(value: minutes, label: 'Min'),
              _CountDivider(),
              _CountUnit(value: seconds, label: 'Sec'),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'St. Paul, MN  ·  The Great Minnesota Get-Together',
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountUnit extends StatelessWidget {
  const _CountUnit({required this.value, required this.label});
  final int value;
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value.toString().padLeft(2, '0'),
          style: theme.textTheme.displayMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            height: 1.0,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label.toUpperCase(),
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.80),
            letterSpacing: 1.0,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _CountDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text(
        ':',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.4),
          fontSize: 28,
          fontWeight: FontWeight.w300,
          height: 1.1,
        ),
      );
}

// ── Get-ready action strip ────────────────────────────────────────────────

class _GetReadyStrip extends StatelessWidget {
  const _GetReadyStrip();

  static const _actions = [
    (
      icon: Symbols.confirmation_number_rounded,
      label: 'Buy tickets',
      sub: 'Save \$3 before Aug 26',
      color: FairColors.warning,
      url: 'https://www.mnstatefair.org/tickets/admission-tickets',
      route: '',
    ),
    (
      icon: Symbols.directions_car_rounded,
      label: 'Plan your trip',
      sub: 'Parking, gates & transit',
      color: FairColors.lakeBlue,
      url: '',
      route: '/plan',
    ),
    (
      icon: Symbols.restaurant_rounded,
      label: 'Browse food',
      sub: 'All 1,600+ menu items',
      color: FairColors.barnRed,
      url: '',
      route: '/directory',
    ),
    (
      icon: Symbols.local_parking_rounded,
      label: 'Find parking',
      sub: 'Lots on all 4 sides',
      color: FairColors.info,
      url: '',
      route: '/plan',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Get ready',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final tileWidth = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < _actions.length; i++)
                  SizedBox(
                    width: tileWidth,
                    child: _GetReadyTile(action: _actions[i]),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _GetReadyTile extends StatelessWidget {
  const _GetReadyTile({required this.action});
  final ({
    IconData icon,
    String label,
    String sub,
    Color color,
    String url,
    String route,
  }) action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          if (action.url.isNotEmpty) {
            await launchUrl(Uri.parse(action.url),
                mode: LaunchMode.externalApplication);
          } else if (action.route.isNotEmpty) {
            GoRouter.of(context).go(action.route);
          }
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: scheme.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: action.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(action.icon, size: 20, color: action.color),
              ),
              const SizedBox(height: 8),
              Text(
                action.label,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                action.sub,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Announced event row ───────────────────────────────────────────────────

/// A tappable event row. For concerts, shows the artist's Wikimedia-verified
/// CC-licensed portrait as a thumbnail. Falls back to a category icon disc
/// when no verified photo is available (e.g. HARDY fallback to Grandstand).
/// Ticket prices not shown — scraped data is unverified.
class _AnnouncedEventRow extends StatelessWidget {
  const _AnnouncedEventRow({required this.event});
  final FairEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = _colorFor(event.category);
    final icon = _iconFor(event.category);
    final dateStr = DateFormat.MMMEd().format(event.start);
    final timeStr = DateFormat.jm().format(event.start);
    // Artist photo — only for concerts with a verified CC-licensed image.
    final artistPhoto = FairPhotos.byConcertEventId[event.id];

    return Semantics(
      button: true,
      label: '${event.name}, $dateStr at $timeStr, '
          '${event.ticketed ? "ticketed" : "free"}. Tap to see details.',
      child: Material(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => DetailScreen(payload: event),
          )),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              children: [
                // Artist photo when available; icon disc fallback.
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: artistPhoto != null
                        ? FairNetworkImage(
                            photo: artistPhoto,
                            fit: BoxFit.cover,
                          )
                        : Container(
                            color: color.withValues(alpha: 0.12),
                            child: Icon(icon, size: 22, color: color),
                          ),
                  ),
                ),
                const SizedBox(width: 12),

                // Event name + date/time.
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(Symbols.schedule_rounded,
                              size: 13, color: scheme.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '$dateStr · $timeStr',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // "Ticketed" or "Free" — never a price range.
                      // Price data is unverified; only confirmed info shown.
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: event.ticketed
                              ? FairColors.barnRed.withValues(alpha: 0.10)
                              : FairColors.pineGreen.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: event.ticketed
                                ? FairColors.barnRed.withValues(alpha: 0.25)
                                : FairColors.pineGreen.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Text(
                          event.ticketed ? 'Ticketed' : 'Free',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: event.ticketed
                                ? FairColors.barnRed
                                : FairColors.pineGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Chevron — communicates tappability.
                Icon(
                  Symbols.chevron_right_rounded,
                  size: 20,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── News cards (pre-fair context) ─────────────────────────────────────────

class _PreFairNewsCard extends StatelessWidget {
  const _PreFairNewsCard({required this.item});
  final NewsItem item;

  Color get _accent =>
      item.tag == 'official' ? FairColors.harvestAmber : FairColors.lakeBlue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isOfficial = item.tag == 'official';

    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: item.url == null
            ? null
            : () => launchUrl(Uri.parse(item.url!),
                mode: LaunchMode.externalApplication),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isOfficial
                  ? FairColors.harvestAmber.withValues(alpha: 0.25)
                  : scheme.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    item.tag == 'official'
                        ? Symbols.verified_rounded
                        : Symbols.newspaper_rounded,
                    size: 15,
                    color: _accent,
                  ),
                  const SizedBox(width: 5),
                  Text(item.source,
                      style: theme.textTheme.labelSmall?.copyWith(
                          color: _accent, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Text(
                    DateFormat.MMMd().format(item.publishedAt),
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(item.title,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600)),
              if (item.summary.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(item.summary,
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ],
              if (item.url != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text('Read more',
                        style: theme.textTheme.labelMedium
                            ?.copyWith(color: _accent)),
                    const SizedBox(width: 3),
                    Icon(Symbols.arrow_outward_rounded,
                        size: 14, color: _accent),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NewsErrorCard extends StatelessWidget {
  const _NewsErrorCard();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Symbols.cloud_off_rounded,
              size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'News unavailable — check back later.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoNewsYetCard extends StatelessWidget {
  const _NoNewsYetCard();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Symbols.newspaper_rounded,
              size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'No announcements yet — check back as the fair approaches.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// POST-FAIR TAB
// ---------------------------------------------------------------------------

class _PostFairTab extends ConsumerWidget {
  const _PostFairTab({required this.dataAsync});
  final AsyncValue<FairData> dataAsync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = dataAsync.valueOrNull;
    final totalEvents = data?.events.length ?? 0;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          sliver: SliverList.list(children: [
            // ── Wrap-up hero ────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [FairColors.lakeBlueDark, FairColors.lakeBlue],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Symbols.celebration_rounded,
                      color: Colors.white, size: 32),
                  const SizedBox(height: 12),
                  Text(
                    'That\'s a wrap.',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'The 2026 Minnesota State Fair has ended. '
                    'Thanks for being part of the Great Get-Together.',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Stats row ───────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _StatUnit(value: '12', label: 'Days'),
                  _StatDivider(),
                  _StatUnit(
                    value: totalEvents > 0 ? '$totalEvents+' : '—',
                    label: 'Events',
                  ),
                  _StatDivider(),
                  _StatUnit(value: '1,600+', label: 'Menu items'),
                  _StatDivider(),
                  _StatUnit(value: '322', label: 'Acres'),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── See you next year ────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: FairColors.barnRed.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Symbols.calendar_month_rounded,
                        color: FairColors.barnRed, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'See you next summer',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'The ${DateTime.now().year + 1} fair dates will be announced in early spring.',
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Browse this year's directory ─────────────────────────
            FairButton.secondary(
              label: 'Browse the full directory',
              icon: Symbols.travel_explore_rounded,
              onPressed: () => GoRouter.of(context).go('/directory'),
            ),

            const SizedBox(height: 32),
          ]),
        ),
      ],
    );
  }
}

class _StatUnit extends StatelessWidget {
  const _StatUnit({required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(value,
            style: theme.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800)),
        Text(label,
            style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 36,
        color: Theme.of(context).colorScheme.outlineVariant,
      );
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: const [
          SkeletonCard(),
          SizedBox(height: 12),
          SkeletonListItem(),
          SkeletonListItem(),
          SkeletonListItem(),
        ],
      );
}

// ---------------------------------------------------------------------------
// Body — owns selected day + category filter state.
// ---------------------------------------------------------------------------

/// Display-order for the category filter Wrap. We render chips for these
/// categories only when the selected day's event set actually contains them
/// (computed at build time).
const List<String> _filterableCategories = <String>[
  'concert',
  'livestock',
  'judging',
  'competition',
  'parade',
  'demo',
  'special_day',
  'kids',
  'food',
  'agriculture',
  'exhibit',
];

/// Human labels for filter chips. Matches the category strings used in
/// events.json so a single source of truth governs both filtering and copy.
const Map<String, String> _categoryLabels = <String, String>{
  'concert': 'Concerts',
  'livestock': 'Livestock',
  'judging': 'Judging',
  'competition': 'Competitions',
  'parade': 'Parade',
  'demo': 'Demos',
  'special_day': 'Special days',
  'kids': 'Kids',
  'food': 'Food',
  'agriculture': 'Ag',
  'exhibit': 'Exhibits',
};

/// Material-symbol mapping for event categories — kept private to this
/// screen so the home screen's row icons stay independent.
const Map<String, IconData> _categoryIcons = <String, IconData>{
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

IconData _iconFor(String category) =>
    _categoryIcons[category] ?? Symbols.event_rounded;

Color _colorFor(String category) =>
    FairColors.category[category] ?? FairColors.lakeBlue;

class _TodayBody extends ConsumerStatefulWidget {
  const _TodayBody({required this.data});
  final FairData data;

  @override
  ConsumerState<_TodayBody> createState() => _TodayBodyState();
}

class _TodayBodyState extends ConsumerState<_TodayBody> {
  /// Day currently being viewed (midnight-normalised). Defaults to today when
  /// the fair is on, otherwise the first fair day.
  late DateTime _selectedDay;

  /// Categories the user has explicitly toggled OFF. Anything not in this
  /// set is shown. We store off-state (rather than on-state) so the default
  /// is "everything visible" without enumerating categories up-front.
  final Set<String> _hiddenCategories = <String>{};

  @override
  void initState() {
    super.initState();
    _selectedDay = _defaultDay();
  }

  DateTime _defaultDay() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = widget.data.info.start;
    final end = widget.data.info.end;
    if (today.isBefore(start)) return start;
    if (today.isAfter(end)) return start; // off-season → pin to first day
    return today;
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get _isToday => _isSameDay(_selectedDay, DateTime.now());

  void _toggleCategory(String category) {
    setState(() {
      if (_hiddenCategories.contains(category)) {
        _hiddenCategories.remove(category);
      } else {
        _hiddenCategories.add(category);
      }
    });
  }

  void _clearFilters() {
    if (_hiddenCategories.isEmpty) return;
    setState(_hiddenCategories.clear);
  }

  void _openOnMap(Building? building) {
    if (building != null) {
      ref.read(mapFocusProvider.notifier).focusBuilding(building);
    }
    context.go('/map');
  }

  /// All events that occur on [_selectedDay], sorted chronologically. The
  /// filter step is *separate* so the chip Wrap can render its chip set from
  /// the unfiltered day list (chips need to know what categories EXIST
  /// today, regardless of toggle state).
  List<FairEvent> _eventsForDay() {
    final events = widget.data.eventsOn(_selectedDay).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return events;
  }

  /// Persona-aware soft re-rank applied per-bucket. Featured categories
  /// float, skipped categories sink, everything else keeps its original
  /// chronological order (stable-sort by `(rank, chronological index)`).
  List<FairEvent> _personaSort(List<FairEvent> events, Persona? persona) {
    if (persona == null || events.isEmpty) return events;
    final featured = persona.featuredCategories.toSet();
    final skip = persona.skipsByDefault.toSet();
    final indexed = <(int, FairEvent)>[];
    for (var i = 0; i < events.length; i++) {
      indexed.add((i, events[i]));
    }
    int rank(FairEvent e) {
      if (featured.contains(e.category)) return -1;
      if (skip.contains(e.category)) return 1;
      return 0;
    }
    indexed.sort((a, b) {
      final r = rank(a.$2).compareTo(rank(b.$2));
      if (r != 0) return r;
      return a.$1.compareTo(b.$1);
    });
    return [for (final p in indexed) p.$2];
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final persona = ref.watch(personaProvider);
    final now = DateTime.now();

    final dayEvents = _eventsForDay();
    final categoriesPresent = <String>{for (final e in dayEvents) e.category};
    final visibleChipCategories = _filterableCategories
        .where(categoriesPresent.contains)
        .toList(growable: false);

    final filtered = dayEvents
        .where((e) => !_hiddenCategories.contains(e.category))
        .toList();

    final buckets = _isToday
        ? _bucketize(filtered, now)
        : _BucketSet(later: filtered);

    final hasAnyVisibleEvent = filtered.isNotEmpty;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          sliver: SliverList.list(
            children: [
              _DateHeader(day: _selectedDay, isToday: _isToday),
              const SizedBox(height: 12),
              _StatusCard(data: data, day: _selectedDay, isToday: _isToday),
              const SizedBox(height: 20),
            ],
          ),
        ),

        // Day jumper — Aug 27 → Sep 7 pill row.
        SliverToBoxAdapter(
          child: _DayJumper(
            start: data.info.start,
            end: data.info.end,
            selected: _selectedDay,
            onSelect: (d) => setState(() => _selectedDay = d),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),

        // Category filters — only render the section if there are events on
        // this day with one of the filterable categories.
        if (visibleChipCategories.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            sliver: SliverToBoxAdapter(
              child: _CategoryFilterBar(
                categories: visibleChipCategories,
                hidden: _hiddenCategories,
                onToggle: _toggleCategory,
                onClear: _clearFilters,
              ),
            ),
          ),

        if (!hasAnyVisibleEvent)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _NoEventsState(
                hasFilters: _hiddenCategories.isNotEmpty,
                hasDayEvents: dayEvents.isNotEmpty,
                day: _selectedDay,
                onClearFilters: _clearFilters,
                fairYear: data.info.year,
              ),
            ),
          )
        else
          ..._buildBucketSlivers(buckets, persona, data),

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: TextButton.icon(
                onPressed: () => context.go('/directory'),
                icon: const Icon(Symbols.travel_explore_rounded),
                label: const Text('Browse everything happening'),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildBucketSlivers(
    _BucketSet buckets,
    Persona? persona,
    FairData data,
  ) {
    final out = <Widget>[];
    void addBucket(String title, List<FairEvent> events, {String? subtitle}) {
      if (events.isEmpty) return;
      final ranked = _personaSort(events, persona);
      out.add(SliverToBoxAdapter(
        child: SectionHeader(title: title, subtitle: subtitle),
      ));
      out.add(SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        sliver: SliverList.separated(
          itemCount: ranked.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final e = ranked[i];
            final building = e.buildingId == null
                ? null
                : data.buildingById[e.buildingId];
            return _EventRow(
              event: e,
              building: building,
              now: DateTime.now(),
              isToday: _isToday,
              isLive: title == _kHappeningNow,
              onTap: () => _openOnMap(building),
            );
          },
        ),
      ));
      out.add(const SliverToBoxAdapter(child: SizedBox(height: 16)));
    }

    addBucket(
      _kHappeningNow,
      buckets.live,
      subtitle: 'Going on right now — head over.',
    );
    addBucket(
      _kNextUp,
      buckets.next,
      subtitle: 'Starting within the next 90 minutes.',
    );
    addBucket(
      _kLaterToday,
      buckets.later,
      subtitle: _isToday ? 'Coming up later.' : null,
    );
    addBucket(
      _kEarlierToday,
      buckets.earlier,
      subtitle: 'Already wrapped — for reference.',
    );
    return out;
  }
}

// ---------------------------------------------------------------------------
// Bucketing
// ---------------------------------------------------------------------------

const String _kHappeningNow = 'Happening now';
const String _kNextUp = 'Next up';
const String _kLaterToday = 'Later today';
const String _kEarlierToday = 'Earlier today';

class _BucketSet {
  const _BucketSet({
    this.live = const [],
    this.next = const [],
    this.later = const [],
    this.earlier = const [],
  });

  final List<FairEvent> live;
  final List<FairEvent> next;
  final List<FairEvent> later;
  final List<FairEvent> earlier;
}

/// Slot each event into one of four buckets based on `now` vs the event
/// window. Anything in the next 90 minutes gets "Next up" energy; further
/// out is "Later today". Past events surface in "Earlier today" so the day
/// still feels coherent (vs. silently vanishing as time advances).
_BucketSet _bucketize(List<FairEvent> events, DateTime now) {
  final live = <FairEvent>[];
  final next = <FairEvent>[];
  final later = <FairEvent>[];
  final earlier = <FairEvent>[];
  const nextWindow = Duration(minutes: 90);
  for (final e in events) {
    if (e.isLiveAt(now)) {
      live.add(e);
    } else if (e.end.isBefore(now) || e.end.isAtSameMomentAs(now)) {
      earlier.add(e);
    } else if (e.start.difference(now) <= nextWindow) {
      next.add(e);
    } else {
      later.add(e);
    }
  }
  return _BucketSet(
    live: live,
    next: next,
    later: later,
    earlier: earlier,
  );
}

// ---------------------------------------------------------------------------
// Date header + status card
// ---------------------------------------------------------------------------

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.day, required this.isToday});
  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prefix = isToday ? 'Today · ' : '';
    return Text(
      '$prefix${DateFormat.yMMMMEEEEd().format(day)}',
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Top-of-screen card. Three modes:
///   * Selected day is today, fair is open right now → "Open now".
///   * Selected day is today, fair hasn't started → countdown.
///   * Selected day is today, fair has ended → wrap-up card.
///   * Selected day is some other fair day → preview header for that day.
class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.data,
    required this.day,
    required this.isToday,
  });

  final FairData data;
  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final fairStart = data.info.start;
    final fairEnd = data.info.end;
    final dayMidnight = DateTime(day.year, day.month, day.day);

    if (isToday && !now.isBefore(fairStart) && !now.isAfter(fairEnd)) {
      return _OpenStatusCard(data: data);
    }
    if (isToday && now.isBefore(fairStart)) {
      return _Countdown(target: fairStart);
    }
    if (isToday && now.isAfter(fairEnd)) {
      return const _SeeYouNextYear();
    }
    // Viewing a non-today fair day → quick preview card.
    return _DayPreviewCard(day: dayMidnight, isUpcoming: dayMidnight.isAfter(
      DateTime(now.year, now.month, now.day),
    ));
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.target});
  final DateTime target;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final daysOut = target
        .difference(DateTime(now.year, now.month, now.day))
        .inDays
        .clamp(0, 999);
    final theme = Theme.of(context);
    return FairCard.elevated(
      categoryColor: FairColors.cornYellow,
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: FairColors.cornYellow.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Center(
              child: Icon(
                Symbols.calendar_today_rounded,
                color: FairColors.cornYellowDark,
                size: 30,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$daysOut ${daysOut == 1 ? 'day' : 'days'} to go',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'The Fair opens ${DateFormat.MMMMd().format(target)}.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OpenStatusCard extends StatelessWidget {
  const _OpenStatusCard({required this.data});
  final FairData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final open = data.info.dailyHours.isOpenAt(now);
    final accent = open ? FairColors.success : FairColors.lakeBlue;
    final h = data.info.dailyHours;
    final openTime = TimeOfDay(hour: h.openHour, minute: 0).format(context);
    final closeTime = TimeOfDay(hour: h.closeHour, minute: 0).format(context);
    return FairCard.elevated(
      categoryColor: accent,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Icon(
                open ? Symbols.celebration_rounded : Symbols.schedule_rounded,
                color: accent,
                size: 30,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  open ? 'Open now' : 'Closed right now',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  open
                      ? 'Open until $closeTime tonight.'
                      : 'Doors open $openTime tomorrow.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SeeYouNextYear extends StatelessWidget {
  const _SeeYouNextYear();
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FairCard.elevated(
      categoryColor: FairColors.lakeBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('That\'s a wrap.', style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Thanks for being part of the Great Minnesota Get-Together. We\'ll see you again next August at the Fairgrounds in St. Paul.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          InfoPill(
            icon: Symbols.location_on_rounded,
            label: '${FairConstants.appName} • ${DateTime.now().year + 1}',
            color: FairColors.lakeBlue,
          ),
        ],
      ),
    );
  }
}

/// Compact card for "you're previewing Sep 3" — not today, but a fair day
/// the user jumped to via the pill row.
class _DayPreviewCard extends StatelessWidget {
  const _DayPreviewCard({required this.day, required this.isUpcoming});

  final DateTime day;
  final bool isUpcoming;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = isUpcoming ? FairColors.lakeBlue : FairColors.dirtBrown;
    final label = isUpcoming ? 'Looking ahead' : 'Looking back';
    final dateLabel = DateFormat.MMMMEEEEd().format(day);
    return FairCard.elevated(
      categoryColor: accent,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Icon(
                isUpcoming
                    ? Symbols.event_upcoming_rounded
                    : Symbols.history_rounded,
                color: accent,
                size: 28,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.titleLarge),
                const SizedBox(height: 2),
                Text(
                  dateLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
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
// Day jumper (private widget — pill row of fair days)
// ---------------------------------------------------------------------------

class _DayJumper extends StatefulWidget {
  const _DayJumper({
    required this.start,
    required this.end,
    required this.selected,
    required this.onSelect,
  });

  final DateTime start;
  final DateTime end;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  State<_DayJumper> createState() => _DayJumperState();
}

class _DayJumperState extends State<_DayJumper> {
  final ScrollController _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  @override
  void didUpdateWidget(covariant _DayJumper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
    }
  }

  void _scrollToSelected() {
    if (!_controller.hasClients) return;
    final days = _days();
    final idx = days.indexWhere((d) =>
        d.year == widget.selected.year &&
        d.month == widget.selected.month &&
        d.day == widget.selected.day);
    if (idx < 0) return;
    // Each pill is ~72px wide w/ 8px gaps; offset to keep selection ~1 pill
    // from the leading edge so the user can see what's before and after.
    const pillExtent = 80.0;
    final target = (idx * pillExtent - 24).clamp(
      0.0,
      _controller.position.maxScrollExtent,
    );
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  List<DateTime> _days() {
    final start = DateTime(widget.start.year, widget.start.month, widget.start.day);
    final end = DateTime(widget.end.year, widget.end.month, widget.end.day);
    final out = <DateTime>[];
    var d = start;
    while (!d.isAfter(end)) {
      out.add(d);
      d = d.add(const Duration(days: 1));
    }
    return out;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final days = _days();
    final now = DateTime.now();
    return SizedBox(
      height: 72,
      child: ListView.separated(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final d = days[i];
          final isSelected = d.year == widget.selected.year &&
              d.month == widget.selected.month &&
              d.day == widget.selected.day;
          final isToday =
              d.year == now.year && d.month == now.month && d.day == now.day;
          return _DayPill(
            day: d,
            isSelected: isSelected,
            isToday: isToday,
            onTap: () => widget.onSelect(d),
          );
        },
      ),
    );
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({
    required this.day,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  final DateTime day;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = FairColors.harvestAmber;
    final bg = isSelected
        ? accent
        : Color.alphaBlend(
            accent.withValues(alpha: 0.08),
            scheme.surfaceContainerLow,
          );
    final fg = isSelected ? Colors.white : scheme.onSurface;
    final dow = DateFormat.E().format(day).toUpperCase();
    final dayNum = DateFormat.d().format(day);

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${DateFormat.MMMMEEEEd().format(day)}'
          '${isToday ? ', today' : ''}'
          '${isSelected ? ', selected' : ''}',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 64,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? accent : accent.withValues(alpha: 0.18),
                width: 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  dow,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: fg.withValues(alpha: 0.85),
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  dayNum,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (isToday)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.white : accent,
                      shape: BoxShape.circle,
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

// ---------------------------------------------------------------------------
// Category filter bar
// ---------------------------------------------------------------------------

class _CategoryFilterBar extends StatelessWidget {
  const _CategoryFilterBar({
    required this.categories,
    required this.hidden,
    required this.onToggle,
    required this.onClear,
  });

  final List<String> categories;
  final Set<String> hidden;
  final ValueChanged<String> onToggle;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final anyHidden = categories.any(hidden.contains);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Filter by category',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (anyHidden)
              Semantics(
                button: true,
                label: 'Clear category filters',
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    onTap: onClear,
                    borderRadius: BorderRadius.circular(999),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 36),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Text(
                          'Clear',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in categories)
              CategoryChip.selectable(
                label: _categoryLabels[c] ?? c,
                icon: _iconFor(c),
                color: _colorFor(c),
                selected: !hidden.contains(c),
                onTap: () => onToggle(c),
                dense: true,
              ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Event row
// ---------------------------------------------------------------------------

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.event,
    required this.building,
    required this.now,
    required this.isToday,
    required this.isLive,
    required this.onTap,
  });

  final FairEvent event;
  final Building? building;
  final DateTime now;
  final bool isToday;
  final bool isLive;
  final VoidCallback onTap;

  /// Human "when" string. Today + live → "Now → 4:15 PM".
  /// Today + starts in <60 min → "In 25 min" (or "Starts at 3:30 PM"
  /// when farther out). Other day → "3:30 PM".
  String get _whenLabel {
    final timeFmt = DateFormat.jm();
    if (isLive) return 'Now → ${timeFmt.format(event.end)}';
    if (!isToday) {
      return '${timeFmt.format(event.start)} – ${timeFmt.format(event.end)}';
    }
    final delta = event.start.difference(now);
    if (delta.isNegative) return timeFmt.format(event.start);
    if (delta.inMinutes < 1) return 'Starting now';
    if (delta.inMinutes < 60) return 'In ${delta.inMinutes} min';
    return timeFmt.format(event.start);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = _colorFor(event.category);
    final icon = _iconFor(event.category);
    final locationLabel = building?.name ?? event.locationDescription;

    return FairCard.tappable(
      onTap: onTap,
      categoryColor: accent,
      semanticLabel:
          '${event.name}, ${locationLabel ?? "location to be announced"}, '
          '$_whenLabel${isLive ? ", live now" : ""}. Tap to open on the map.',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 24, color: accent),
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
                        event.name,
                        style: theme.textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isLive) ...[
                      const SizedBox(width: 8),
                      const _LivePill(),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _whenLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isLive ? FairColors.success : scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (locationLabel != null) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        Symbols.location_on_rounded,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          locationLabel,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                if (event.sensoryTags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _SensoryTagPills(tags: event.sensoryTags),
                ],
                if (event.ticketed) ...[
                  const SizedBox(height: 8),
                  const InfoPill(
                    icon: Symbols.confirmation_number_rounded,
                    label: 'Ticketed',
                    color: FairColors.barnRed,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Symbols.chevron_right_rounded,
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _LivePill extends StatelessWidget {
  const _LivePill();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: 'Live now',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: FairColors.success,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'LIVE',
              style: theme.textTheme.labelSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sensory-load preview pills
// ---------------------------------------------------------------------------

/// Small "Loud / Strobe lights / Big crowd" preview pills rendered on
/// event rows so accessibility-minded fairgoers can skip the 2 PM parade
/// before they walk five blocks to it.
///
/// Visual tone: muted slate background, not alarming red. The goal is to
/// _inform_ — anyone who needs the data already self-identifies; nobody
/// benefits from a scary banner on every concert.
class _SensoryTagPills extends StatelessWidget {
  const _SensoryTagPills({required this.tags});

  final List<String> tags;

  static const Map<String, ({String label, IconData icon})> _spec = {
    'noise': (label: 'Loud', icon: Symbols.volume_up_rounded),
    'strobe': (label: 'Strobe lights', icon: Symbols.flare_rounded),
    'crowd': (label: 'Big crowd', icon: Symbols.groups_rounded),
    'smoke': (label: 'Smoke effects', icon: Symbols.cloud_rounded),
    'pyro': (label: 'Pyrotechnics', icon: Symbols.local_fire_department_rounded),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Slate tone derived from onSurfaceVariant — sits quiet on the card,
    // never competes with a LIVE pill or a ticket price.
    final bg = scheme.onSurfaceVariant.withValues(alpha: 0.12);
    final fg = scheme.onSurfaceVariant;
    return Semantics(
      label: 'Heads up: '
          '${tags.map((t) => _spec[t]?.label ?? t).join(', ')}.',
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final t in tags)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _spec[t]?.icon ?? Symbols.info_rounded,
                    size: 12,
                    color: fg,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _spec[t]?.label ?? t,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w600,
                    ),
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
// Empty / no-results state
// ---------------------------------------------------------------------------

/// Renders the right "nothing to show" copy for one of three scenarios:
///   1. Filters hid every event → friendly "no matches" + reset action.
///   2. Day genuinely has no events scheduled (e.g. data still landing).
///   3. Selected day is outside of any fair → "see you next year" hint.
class _NoEventsState extends StatelessWidget {
  const _NoEventsState({
    required this.hasFilters,
    required this.hasDayEvents,
    required this.day,
    required this.onClearFilters,
    required this.fairYear,
  });

  final bool hasFilters;
  final bool hasDayEvents;
  final DateTime day;
  final VoidCallback onClearFilters;
  final int fairYear;

  @override
  Widget build(BuildContext context) {
    if (hasFilters && hasDayEvents) {
      return EmptyState(
        icon: Symbols.filter_list_off_rounded,
        title: 'Nothing matches your filters',
        message:
            'Your category filters hid everything on ${DateFormat.MMMd().format(day)}. '
            'Loosen up a bit and we\'ll show you what\'s on.',
        actionLabel: 'Show all categories',
        onAction: onClearFilters,
      );
    }
    return EmptyState(
      icon: Symbols.event_busy_rounded,
      title: 'No events scheduled',
      message:
          'Nothing\'s on the books for ${DateFormat.MMMMd().format(day)} yet — '
          'the full $fairYear schedule will keep filling in as the fair approaches.',
    );
  }
}

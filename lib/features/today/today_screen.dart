import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/fair_constants.dart';
import '../../core/theme/fair_colors.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/event.dart';
import '../../data/repositories/fair_repository.dart';

/// The "Today" tab — shows the date-aware day-of view.
///
/// When the fair is happening: today's hours, the next 5 events, and a
/// "happening right now" highlight. When the fair hasn't started yet: a
/// countdown and the headline events from opening week. After Labor Day:
/// a thank-you card and a link to next year's dates when known.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataAsync = ref.watch(fairDataProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Today'),
        backgroundColor: theme.colorScheme.surface,
      ),
      body: RefreshIndicator(
        color: theme.colorScheme.primary,
        onRefresh: () async {
          ref.invalidate(fairDataProvider);
          await ref.read(fairDataProvider.future);
        },
        child: dataAsync.when(
          loading: () => const _LoadingState(),
          error: (e, _) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            children: [
              EmptyState(
                icon: Symbols.error_rounded,
                title: 'Couldn\'t load today',
                message:
                    'Something went sideways loading the schedule. Pull down to try again.',
              ),
            ],
          ),
          data: (data) => _TodayBody(data: data),
        ),
      ),
    );
  }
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

class _TodayBody extends StatelessWidget {
  const _TodayBody({required this.data});
  final FairData data;

  // The fair window is inclusive of the entire final day (Labor Day): the
  // `end` DateTime is local midnight of the last day, so a plain
  // `!now.isAfter(end)` would treat the whole closing day as "after the fair".
  bool get _isDuringFair => data.info.coversDate(DateTime.now());

  bool get _isBeforeFair {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startDay =
        DateTime(data.info.start.year, data.info.start.month, data.info.start.day);
    return today.isBefore(startDay);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    // Pick the events list to show:
    //   - During the fair: today's events
    //   - Before the fair: opening-day events
    //   - After the fair: empty (we'll show a thank-you message)
    final List<FairEvent> events;
    final String eventsHeader;
    if (_isDuringFair) {
      events = data.eventsOn(now).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      eventsHeader = 'On the schedule today';
    } else if (_isBeforeFair) {
      events = data.eventsOn(data.info.start).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      eventsHeader = 'Opening day highlights';
    } else {
      events = const [];
      eventsHeader = 'See you next year';
    }

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          sliver: SliverList.list(
            children: [
              _DateHeader(),
              const SizedBox(height: 12),
              if (_isBeforeFair) _Countdown(target: data.info.start),
              if (_isDuringFair) _OpenStatusCard(data: data),
              if (!_isDuringFair && !_isBeforeFair) _SeeYouNextYear(),
              if (_isBeforeFair) ...[
                const SizedBox(height: 12),
                const _PreFairWeatherTip(),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
        // Weather context tip — during the fair only.
        if (_isDuringFair)
          const SliverToBoxAdapter(child: _WeatherContextTip()),

        SliverToBoxAdapter(
          child: SectionHeader(
            title: eventsHeader,
            subtitle: _isDuringFair
                ? 'Hand-picked highlights for ${DateFormat.MMMd().format(now)}.'
                : null,
          ),
        ),
        if (events.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: EmptyState(
                icon: Symbols.event_busy_rounded,
                title: 'No events scheduled',
                message:
                    'The full ${data.info.year + 1} schedule will arrive next summer.',
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverList.separated(
              itemCount: events.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final e = events[i];
                final building = e.buildingId == null
                    ? null
                    : data.buildingById[e.buildingId];
                return _EventCard(event: e, locationLabel: building?.name);
              },
            ),
          ),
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
}

class _DateHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Text(
      DateFormat.yMMMMEEEEd().format(now),
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
    );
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
    final h = data.info.hoursOn(now);
    final open = h.isOpenAt(now);
    final accent = open ? FairColors.success : FairColors.lakeBlue;
    final openTime = TimeOfDay(hour: h.openHour, minute: 0).format(context);
    final closeTime = TimeOfDay(hour: h.closeHour, minute: 0).format(context);
    // Closed message: before opening it's "today"; after closing it's
    // "tomorrow" — unless this is the final fair day, when there is no
    // tomorrow at the fair.
    final isLastDay = data.info.isLastDay(now);
    final String closedMsg;
    if (now.hour < h.openHour) {
      closedMsg = 'Doors open $openTime today.';
    } else if (isLastDay) {
      closedMsg = 'That\'s a wrap for this year\'s fair.';
    } else {
      closedMsg = 'Doors open $openTime tomorrow.';
    }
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
                  open ? 'Open until $closeTime tonight.' : closedMsg,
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
            'Thanks for being part of the Great Minnesota Get-Together. We\'ll see you again next August at the Fairgrounds in Falcon Heights.',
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

// ---------------------------------------------------------------------------
// Weather context widgets (no API — calendar-aware static tips)
// ---------------------------------------------------------------------------

/// Shown during the fair: a nudge to check the NWS forecast before heading
/// out. No API key required — taps through to forecast.weather.gov.
class _WeatherContextTip extends StatelessWidget {
  const _WeatherContextTip();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Symbols.wb_sunny_rounded, color: FairColors.warning, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Twin Cities weather: tap to check the forecast before heading out.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          TextButton(
            onPressed: () => launchUrl(
              Uri.parse(
                'https://forecast.weather.gov/MapClick.php?CityName=Falcon+Heights&state=MN',
              ),
              mode: LaunchMode.externalApplication,
            ),
            child: const Text('Forecast'),
          ),
        ],
      ),
    );
  }
}

/// Shown in the pre-fair countdown: static seasonal weather context so
/// attendees can pack appropriately without needing a live forecast.
class _PreFairWeatherTip extends StatelessWidget {
  const _PreFairWeatherTip();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.wb_cloudy_rounded,
              color: FairColors.lakeBlue, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Twin Cities in late August: expect 65–85°F, occasional afternoon storms. Bring layers for evening concerts.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, this.locationLabel});
  final FairEvent event;
  final String? locationLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Brightness-aware category accent: the muted light-mode category colors
    // (used for the stripe + pill) lack contrast on the near-black dark surface.
    final accent = FairColors.categoryAccent(
      event.category,
      isDark: theme.brightness == Brightness.dark,
    );
    final timeFmt = DateFormat.jm();
    return FairCard(
      onTap: () => context.push('/detail', extra: event),
      categoryColor: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(event.name, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              InfoPill(
                icon: Symbols.schedule_rounded,
                label: '${timeFmt.format(event.start)} – ${timeFmt.format(event.end)}',
                color: accent,
              ),
              if (locationLabel != null)
                InfoPill(
                  icon: Symbols.location_on_rounded,
                  label: locationLabel!,
                  color: FairColors.lakeBlue,
                ),
              if (event.ticketed)
                InfoPill(
                  icon: Symbols.confirmation_number_rounded,
                  label: event.priceRange ?? 'Ticketed',
                  color: FairColors.barnRed,
                ),
            ],
          ),
          if (event.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              event.description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (event.ticketed &&
              event.ticketUrl != null &&
              event.ticketUrl!.isNotEmpty) ...[
            const SizedBox(height: 12),
            FairButton.secondary(
              label: 'Get tickets',
              icon: Symbols.confirmation_number_rounded,
              onPressed: () => _openUrl(event.ticketUrl!),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _openUrl(String raw) async {
  try {
    await launchUrl(Uri.parse(raw), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

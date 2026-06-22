import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/fair_colors.dart';
import '../../core/widgets/fair_photo.dart';

/// "Plan Your Visit" screen — answers the first questions a fairgoer asks:
///   - When is it? Where is it? When do gates open?
///   - How much does it cost? Are there discount days?
///   - How do I get there — drive, park & ride, transit, rideshare, bike?
///   - Is the parking accessible? What about service animals?
///
/// Designed to be skimmable while standing in a parking lot, opened from
/// the home screen's "Plan your visit" card.
class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  // Official USPS mailing address per mnstatefair.org/about/contact-us.
  // The fairgrounds straddle Falcon Heights/St. Paul — official mail uses St. Paul.
  static const _fairAddress = '1265 Snelling Ave N, St. Paul, MN 55108';
  static const _fairLat = 44.9806;
  static const _fairLng = -93.1697;

  /// Canonical entry gates fairgoers ask about by landmark.
  static const _gates = <_GateEntry>[
    _GateEntry(
      number: 5,
      buildingId: 'gate-5-snelling',
      name: 'Gate 5',
      landmark: 'Snelling & Como',
      detail: 'Main Snelling Ave entrance — closest to the largest paid lot.',
      latitude: 44.9787,
      longitude: -93.1660,
    ),
    _GateEntry(
      number: 2,
      buildingId: 'gate-north-end',
      name: 'Gate 2 (North End)',
      landmark: 'Hoyt Ave (1807)',
      detail: 'North End Gate — closest to Camel Lot ADA parking and the north fair entrance.',
      latitude: 44.9826,
      longitude: -93.1699,
    ),
    _GateEntry(
      number: 16,
      buildingId: 'gate-16-transit-hub',
      name: 'Gate 16 (Transit Hub)',
      landmark: 'Randall Ave — West End',
      detail:
          'West End Transit Hub (1710 Randall Ave). All Park & Ride buses, Metro Transit, Express buses, and charter buses drop off here.',
      latitude: 44.9804,
      longitude: -93.1777,
    ),
    _GateEntry(
      number: 7,
      buildingId: 'gate-7-como',
      name: 'Gate 7',
      landmark: 'Como Ave (South)',
      detail:
          'South entrance off Como Ave. Closest to Como Ave South parking lots.',
      latitude: 44.9773,
      longitude: -93.1701,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ─────────────────────────────────────────────────────────
          // Hero photo with overlay copy
          // ─────────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: SizedBox(
              height: 280,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const FairNetworkImage(
                    photo: FairPhotos.crowdsGrandstand,
                    fit: BoxFit.cover,
                  ),
                  // Bottom shading for headline contrast.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.4, 1.0],
                        colors: [
                          Colors.transparent,
                          Color(0xCC0F172A),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                        child: Row(
                          children: [
                            _BackPillButton(
                              onPressed: () {
                                if (context.canPop()) {
                                  context.pop();
                                } else {
                                  context.go('/');
                                }
                              },
                            ),
                            const Spacer(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                          ),
                          child: const Text(
                            'PLAN YOUR VISIT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Getting to the\nGet-Together.',
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Positioned(
                    right: 8,
                    bottom: 8,
                    child: PhotoAttributionChip(
                        photo: FairPhotos.crowdsGrandstand),
                  ),
                ],
              ),
            ),
          ),

          // ─────────────────────────────────────────────────────────
          // When + Where
          // ─────────────────────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            sliver: SliverList.list(
              children: [
                _SectionTitle(label: 'When & where'),
                const SizedBox(height: 10),
                _DateLocationCard(
                  onDirections: () => _openDirections(),
                  onStreetView: () => _openStreetView(),
                  onCopy: () => _copyAddress(context),
                ),
                const SizedBox(height: 28),

                // ─────────────────────────────────────────────────
                // Admission
                // ─────────────────────────────────────────────────
                _SectionTitle(label: 'Admission'),
                const SizedBox(height: 10),
                const _AdvanceBuyBanner(),
                const SizedBox(height: 10),
                const _PriceTable(),
                const SizedBox(height: 10),
                const _DiscountDayChips(),
                const SizedBox(height: 12),
                _OutlineLinkButton(
                  icon: Symbols.confirmation_number_rounded,
                  label: 'Buy tickets at mnstatefair.org',
                  onTap: () => launchUrl(
                    Uri.parse(
                        'https://www.mnstatefair.org/tickets/admission-tickets'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                const SizedBox(height: 28),

                // ─────────────────────────────────────────────────
                // Getting Here
                // ─────────────────────────────────────────────────
                _SectionTitle(label: 'Getting here'),
                const SizedBox(height: 10),
                const _TransportRow(
                  icon: Symbols.directions_car_rounded,
                  iconColor: FairColors.lakeBlue,
                  title: 'Drive & park',
                  pill: '\$25 / day',
                  body:
                      'Lots on all four sides: Snelling Ave (east), Cleveland Ave lots B/C/D (west), Como Ave (south), and Larpenteur Ave (north). Arrive before 9 AM on weekends. On packed days the Camel Lot (University of Minnesota campus, ~½ mile north) opens as overflow — shuttle or short walk to the gates.',
                ),
                const SizedBox(height: 8),
                const _TransportRow(
                  icon: Symbols.directions_bus_rounded,
                  iconColor: FairColors.success,
                  title: 'Free Park & Ride',
                  pill: 'FREE',
                  body:
                      '33 lots across the Twin Cities run free buses straight to Gate 16. First bus 8 AM, last bus from the Fair 11:30 PM (or 9:30 PM on Labor Day, Sep 7). Find your lot at mnstatefair.org/get-here/free-park-and-ride.',
                ),
                const SizedBox(height: 8),
                _OutlineLinkButton(
                  icon: Symbols.directions_bus_rounded,
                  label: 'Find your lot',
                  onTap: () => launchUrl(
                    Uri.parse(
                        'https://www.mnstatefair.org/get-here/free-park-and-ride'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                const SizedBox(height: 8),
                const _TransportRow(
                  icon: Symbols.train_rounded,
                  iconColor: Color(0xFF1D4ED8),
                  title: 'Metro Transit Express',
                  pill: 'std fare',
                  body:
                      'Express bus drop-off at Gate 16 Transit Hub. Plan your trip via metrotransit.org/state-fair.',
                ),
                const SizedBox(height: 8),
                const _TransportRow(
                  icon: Symbols.local_taxi_rounded,
                  iconColor: Color(0xFF7C3AED),
                  title: 'Uber, Lyft, Taxi',
                  pill: null,
                  body:
                      'Drop-off at the dedicated rideshare lot on Como Ave near the International Institute. Fastest pickup spot.',
                ),
                const SizedBox(height: 8),
                const _TransportRow(
                  icon: Symbols.pedal_bike_rounded,
                  iconColor: FairColors.amber,
                  title: 'Bike',
                  pill: 'FREE',
                  body:
                      '3 free bike corrals (North, East, South) for non-motorized bikes and scooters.',
                ),
                const SizedBox(height: 28),

                // ─────────────────────────────────────────────────
                // Gates
                // ─────────────────────────────────────────────────
                _SectionTitle(label: 'Gates'),
                const SizedBox(height: 10),
                _GateList(
                  gates: _gates,
                  onTap: (gate) => _focusGateOnMap(context, gate),
                ),
                const SizedBox(height: 28),

                // ─────────────────────────────────────────────────
                // Bring / Don't bring
                // ─────────────────────────────────────────────────
                _SectionTitle(label: 'Bring / don’t bring'),
                const SizedBox(height: 10),
                const _BringDontBringCard(),
                const SizedBox(height: 28),

                // ─────────────────────────────────────────────────
                // Things to know (mini-FAQ)
                // ─────────────────────────────────────────────────
                _SectionTitle(label: 'Things to know'),
                const SizedBox(height: 10),
                const _ThingsToKnowList(),
                const SizedBox(height: 28),

                // ─────────────────────────────────────────────────
                // Strollers, wagons & families
                // ─────────────────────────────────────────────────
                _SectionTitle(label: 'Strollers, wagons & families'),
                const SizedBox(height: 10),
                const _StrollerCard(),
                const SizedBox(height: 28),

                // ─────────────────────────────────────────────────
                // Accessibility
                // ─────────────────────────────────────────────────
                _SectionTitle(label: 'Accessibility'),
                const SizedBox(height: 10),
                const _AccessibilityList(),
                const SizedBox(height: 12),
                _OutlineLinkButton(
                  icon: Symbols.accessible_forward_rounded,
                  label: 'Full accessibility guide',
                  onTap: () => launchUrl(
                    Uri.parse(
                        'https://www.mnstatefair.org/guides/accessibility'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                const SizedBox(height: 28),

                // ─────────────────────────────────────────────────
                // Save for offline (placeholder)
                // ─────────────────────────────────────────────────
                _SectionTitle(label: 'Take it with you'),
                const SizedBox(height: 10),
                const _SaveForOfflineTile(),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Navigates to the map spotlighting the picked gate. Gates are real
  /// entries in buildings.json, so we focus by their actual building id and
  /// the map's spotlight resolver frames them with the user's location.
  void _focusGateOnMap(
    BuildContext context,
    _GateEntry gate,
  ) {
    GoRouter.of(context).go('/map?focus=${gate.buildingId}');
  }

  Future<void> _openDirections() async {
    final isIos = !kIsWeb && Platform.isIOS;
    final uri = isIos
        ? Uri.parse(
            'http://maps.apple.com/?daddr=$_fairLat,$_fairLng&dirflg=d')
        : Uri.parse(
            'https://www.google.com/maps/dir/?api=1&destination=$_fairLat,$_fairLng');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openStreetView() async {
    final uri = Uri.parse(
        'https://www.google.com/maps/@?api=1&map_action=pano&viewpoint=$_fairLat,$_fairLng');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _copyAddress(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: _fairAddress));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Address copied to clipboard')),
      );
    }
  }
}

/// Frosted pill-shaped back button, readable over photography. Tappable
/// target stays at 44pt while the visible chrome is compact.
class _BackPillButton extends StatelessWidget {
  const _BackPillButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Back',
      child: Material(
        color: Colors.black.withValues(alpha: 0.35),
        shape: const StadiumBorder(
          side: BorderSide(color: Color(0x66FFFFFF)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onPressed,
          child: const Padding(
            padding: EdgeInsets.fromLTRB(10, 8, 14, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Symbols.arrow_back_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                SizedBox(width: 4),
                Text(
                  'Back',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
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

// ───────────────────────────────────────────────────────────────────────────
// Section title (lowercase eyebrow + small caps)
// ───────────────────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      label,
      style: theme.textTheme.titleMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        letterSpacing: 0.2,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────
// Date + location card with three actions
// ───────────────────────────────────────────────────────────────────────────

class _DateLocationCard extends StatelessWidget {
  const _DateLocationCard({
    required this.onDirections,
    required this.onStreetView,
    required this.onCopy,
  });
  final VoidCallback onDirections;
  final VoidCallback onStreetView;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: FairColors.slate900.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Symbols.calendar_month_rounded,
                      size: 18,
                      color: scheme.onSurface,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'August 27 – September 7, 2026',
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 26),
                  child: Text(
                    'Daily 7 AM – 9 PM  ·  Labor Day closes 7 PM',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      Symbols.location_on_rounded,
                      size: 18,
                      color: scheme.onSurface,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '1265 Snelling Ave N\nSt. Paul, MN 55108',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _ActionStrip(
                    icon: Symbols.navigation_rounded,
                    label: 'Directions',
                    onTap: onDirections,
                  ),
                ),
                VerticalDivider(width: 1, color: scheme.outlineVariant),
                Expanded(
                  child: _ActionStrip(
                    icon: Symbols.streetview_rounded,
                    label: 'Street view',
                    onTap: onStreetView,
                  ),
                ),
                VerticalDivider(width: 1, color: scheme.outlineVariant),
                Expanded(
                  child: _ActionStrip(
                    icon: Symbols.content_copy_rounded,
                    label: 'Copy',
                    onTap: onCopy,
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

class _ActionStrip extends StatelessWidget {
  const _ActionStrip({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: scheme.primary),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────
// Admission widgets
// ───────────────────────────────────────────────────────────────────────────

class _AdvanceBuyBanner extends StatelessWidget {
  const _AdvanceBuyBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            FairColors.harvestAmberLight,
            FairColors.harvestAmber,
            FairColors.harvestAmberDark,
          ],
          stops: [0.0, 0.55, 1.0],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: FairColors.harvestAmber.withValues(alpha: 0.30),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Symbols.bolt_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                    ),
                    children: const [
                      TextSpan(
                        text: 'Save \$3 ',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                      TextSpan(text: '— buy in advance'),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '\$17 per person (ages 5+) through Aug 26',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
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

class _PriceTable extends StatelessWidget {
  const _PriceTable();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const rows = [
      _PriceRow('Adults', '13 – 64', r'$20'),
      _PriceRow('Seniors', '65+', r'$18'),
      _PriceRow('Kids', '5 – 12', r'$18'),
      _PriceRow('Toddlers', 'Under 5', 'Free'),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rows[i].label,
                            style: theme.textTheme.titleMedium),
                        Text(
                          rows[i].range,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    rows[i].price,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: rows[i].price == 'Free'
                          ? FairColors.success
                          : scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Gate prices for regular days. Opening Day and discount days below.',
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

class _PriceRow {
  const _PriceRow(this.label, this.range, this.price);
  final String label;
  final String range;
  final String price;
}

class _DiscountDayChips extends StatelessWidget {
  const _DiscountDayChips();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      // All discount days verified from mnstatefair.org/discounts
      children: const [
        _DiscountChip(
          label: 'Opening Day',
          subLabel: r'Adults $18, Kids/Seniors $15  ·  Aug 27',
          color: FairColors.barnRed,
        ),
        _DiscountChip(
          label: 'Seniors',
          subLabel: r'$15  ·  Aug 27, Aug 31, Sep 3',
          color: Color(0xFF1D4ED8),
        ),
        _DiscountChip(
          label: 'Kids',
          subLabel: r'$15  ·  Aug 27, Sep 2, Sep 7',
          color: Color(0xFFDB2777),
        ),
        _DiscountChip(
          label: 'Military',
          subLabel: r'$15  ·  Sep 1 (active, retired & veteran)',
          color: FairColors.success,
        ),
      ],
    );
  }
}

class _DiscountChip extends StatelessWidget {
  const _DiscountChip({
    required this.label,
    required this.subLabel,
    required this.color,
  });
  final String label;
  final String subLabel;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    // The light-mode accents are deliberately dark/muted; on near-black
    // surfaces they fall below AA, so lift them toward white in dark mode.
    final accent =
        isDark ? Color.alphaBlend(Colors.white.withValues(alpha: 0.45), color) : color;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.30)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration:
                    BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: theme.textTheme.titleSmall?.copyWith(color: accent),
              ),
            ],
          ),
          Text(
            subLabel,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────
// Transportation row
// ───────────────────────────────────────────────────────────────────────────

class _TransportRow extends StatelessWidget {
  const _TransportRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
    this.pill,
  });
  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;
  final String? pill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: theme.textTheme.titleMedium),
                    ),
                    if (pill != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: iconColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          pill!,
                          style: TextStyle(
                            color: iconColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.4,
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

// ───────────────────────────────────────────────────────────────────────────
// Accessibility list
// ───────────────────────────────────────────────────────────────────────────

class _AccessibilityList extends StatelessWidget {
  const _AccessibilityList();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const items = <(IconData, Color, String, String?)>[
      (
        Symbols.local_parking_rounded,
        FairColors.lakeBlue,
        'ADA parking at all on-site lots',
        'Show your disability plate or placard at the entry booth.',
      ),
      (
        Symbols.accessible_forward_rounded,
        FairColors.pineGreen,
        'Wheelchair & mobility scooter rental',
        'HomeTown Mobility kiosks at Gates 2, 5, 9, 16, and 18. Additional kiosks available at other gates on the grounds. Power scooters \$80/day; wheelchairs \$30/day; strollers \$20–\$25/day.',
      ),
      (
        Symbols.elevator_rounded,
        FairColors.cornYellowDark,
        'Elevator & ramp access throughout',
        'Multi-level buildings (Grandstand, Food Building) have elevators. Most paths are paved.',
      ),
      (
        Symbols.pets_rounded,
        FairColors.dirtBrown,
        'Service animals welcome',
        'ADA-recognized service animals are permitted everywhere. Emotional-support animals are not.',
      ),
      (
        Symbols.psychology_rounded,
        FairColors.midwayPink,
        'Sensory-friendly resources',
        'Fraser Sensory Building (1353 Cosgrove St, 9–9 PM) has quiet rooms, weighted blankets, and fidget toys. Joy Mobile offers sensory resets (9–9 PM). Info Booths stock noise-reduction ear protection.',
      ),
      (
        Symbols.sign_language_rounded,
        FairColors.brand,
        'ASL interpreters by request',
        'Available for select ticketed events. Request at least 48 hours in advance via mnstatefair.org.',
      ),
      (
        Symbols.hearing_rounded,
        FairColors.amber,
        'Hearing loops at major venues',
        'T-coil hearing loop systems installed at the Grandstand and Bandshell.',
      ),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: items[i].$2.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(items[i].$1, size: 18, color: items[i].$2),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[i].$3,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (items[i].$4 != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            items[i].$4!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────
// Stroller & family card
// ───────────────────────────────────────────────────────────────────────────

class _StrollerCard extends StatelessWidget {
  const _StrollerCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const items = <(IconData, String, String)>[
      (
        Symbols.child_friendly_rounded,
        'Strollers & wagons welcome everywhere',
        'No formal check or valet — bring yours through any gate.',
      ),
      (
        Symbols.straighten_rounded,
        'Umbrella strollers best indoors',
        'Larger strollers work fine on paths; some building doorways are tight.',
      ),
      (
        Symbols.route_rounded,
        'Flattest route: Gate 16 → Dan Patch Ave',
        'Paved, wide, and stroller-friendly. Avoid Machinery Hill for rough terrain.',
      ),
      (
        Symbols.wc_rounded,
        'Family restrooms have stroller space',
        'All family restrooms include space to maneuver. Nursing Mothers\' Pavilion has stroller parking outside.',
      ),
      (
        Symbols.place_rounded,
        'Changing tables in all family restrooms',
        'Look for the family restroom symbol (👨‍👩‍👧) on the fair map — all have changing surfaces.',
      ),
      (
        Symbols.local_hospital_rounded,
        'First aid welcomes stroller families',
        'Both first aid stations (East and West) are accessible and staffed for minor kid situations.',
      ),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: FairColors.midwayPink.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(items[i].$1,
                        size: 18, color: FairColors.midwayPink),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[i].$2,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          items[i].$3,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────
// Outline link button
// ───────────────────────────────────────────────────────────────────────────

// ───────────────────────────────────────────────────────────────────────────
// Gates list — taps focus the gate on the map (synthesized building).
// ───────────────────────────────────────────────────────────────────────────

class _GateEntry {
  const _GateEntry({
    required this.number,
    required this.buildingId,
    required this.name,
    required this.landmark,
    required this.detail,
    required this.latitude,
    required this.longitude,
  });
  final int number;

  /// The real building id in buildings.json so the map can spotlight it.
  final String buildingId;
  final String name;
  final String landmark;
  final String detail;
  final double latitude;
  final double longitude;
}

class _GateList extends StatelessWidget {
  const _GateList({required this.gates, required this.onTap});
  final List<_GateEntry> gates;
  final ValueChanged<_GateEntry> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          for (var i = 0; i < gates.length; i++) ...[
            if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
            InkWell(
              onTap: () => onTap(gates[i]),
              borderRadius: i == 0
                  ? const BorderRadius.vertical(top: Radius.circular(13))
                  : i == gates.length - 1
                      ? const BorderRadius.vertical(
                          bottom: Radius.circular(13))
                      : BorderRadius.zero,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.onSurface.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${gates[i].number}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  gates[i].name,
                                  style: theme.textTheme.titleMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '· ${gates[i].landmark}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            gates[i].detail,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Symbols.map_rounded,
                      size: 18,
                      color: scheme.primary,
                      semanticLabel: 'Show on map',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────
// Bring / don't bring — two columns, glanceable at the gate.
// Rules cross-referenced with assets/data/fair_info.json + the fair's
// published guest-services / FAQ pages.
// ───────────────────────────────────────────────────────────────────────────

class _BringDontBringCard extends StatelessWidget {
  const _BringDontBringCard();

  static const _allowed = <String>[
    'Refillable water bottles (free refill stations)',
    'Strollers & wagons',
    'Sunscreen, hats & sun gear',
    'Small bags / backpacks (may be checked)',
    'Service animals',
    'Cameras for personal use',
  ];

  static const _prohibited = <String>[
    'Coolers & hard-sided drink containers',
    'Outside food (limited exceptions for dietary needs)',
    'Weapons of any kind',
    'Drones & remote-controlled aircraft',
    'Pets (service animals only)',
    'Skateboards, hoverboards & e-scooters',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Below ~360pt logical width, stack the columns to avoid
            // crunched bullet text. Above, render side-by-side.
            final isNarrow = constraints.maxWidth < 360;
            final allowed = _BringColumn(
              tone: FairColors.success,
              heading: 'You can bring',
              icon: Symbols.check_circle_rounded,
              items: _allowed,
            );
            final prohibited = _BringColumn(
              tone: const Color(0xFFDC2626),
              heading: 'Leave at home',
              icon: Symbols.do_not_disturb_on_rounded,
              items: _prohibited,
            );
            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  allowed,
                  const SizedBox(height: 14),
                  Divider(height: 1, color: scheme.outlineVariant),
                  const SizedBox(height: 14),
                  prohibited,
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: allowed),
                  const SizedBox(width: 14),
                  VerticalDivider(width: 1, color: scheme.outlineVariant),
                  const SizedBox(width: 14),
                  Expanded(child: prohibited),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BringColumn extends StatelessWidget {
  const _BringColumn({
    required this.tone,
    required this.heading,
    required this.icon,
    required this.items,
  });
  final Color tone;
  final String heading;
  final IconData icon;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: tone),
            const SizedBox(width: 6),
            Text(
              heading,
              style: theme.textTheme.titleSmall?.copyWith(color: tone),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 8),
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: tone.withValues(alpha: 0.7),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    item,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurface,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────
// Things to know — mini FAQ. ExpansionTile keeps the section dense by
// default but readable on tap. No state outside the tile itself.
// ───────────────────────────────────────────────────────────────────────────

class _ThingsToKnowList extends StatelessWidget {
  const _ThingsToKnowList();

  static const _faqs = <(IconData, String, String)>[
    (
      Symbols.exit_to_app_rounded,
      'Can I leave and come back?',
      'Yes — get your hand stamped at any gate on your way out and re-enter the same day at any open gate.',
    ),
    (
      Symbols.smoke_free_rounded,
      'Where can I smoke or vape?',
      'Smoking & vaping (including cannabis) are prohibited everywhere on the fairgrounds except in clearly marked outdoor designated areas.',
    ),
    (
      Symbols.pets_rounded,
      'Are pets allowed?',
      'No pets — only ADA-recognized service animals. Emotional-support animals are not permitted on the fairgrounds.',
    ),
    (
      Symbols.local_atm_rounded,
      'Where are ATMs?',
      'Dozens of ATMs are placed across the grounds — info booths can point you to the closest one. Most vendors also accept cards & mobile pay.',
    ),
    (
      Symbols.medical_services_rounded,
      'Where is first aid?',
      'Two full first-aid stations: East (1424 Cosgrove St) and West (1834 W Dan Patch Ave). Roving EMTs patrol the grounds during fair hours.',
    ),
    (
      Symbols.water_drop_rounded,
      'Where can I refill water?',
      'Free water-bottle refill stations are scattered across the grounds — bring an empty bottle. Restrooms also have drinking fountains.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.outlineVariant),
        ),
        // Theme override hides the default divider lines ExpansionTile
        // draws when expanded — we render our own subtle dividers.
        child: Theme(
          data: theme.copyWith(
            dividerColor: Colors.transparent,
            splashColor: Colors.transparent,
          ),
          child: Column(
            children: [
              for (var i = 0; i < _faqs.length; i++) ...[
                if (i > 0) Divider(height: 1, color: scheme.outlineVariant),
                ExpansionTile(
                  tilePadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                  childrenPadding:
                      const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  iconColor: scheme.onSurface,
                  collapsedIconColor: scheme.onSurfaceVariant,
                  leading: Icon(
                    _faqs[i].$1,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                  title: Text(
                    _faqs[i].$2,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  children: [
                    Text(
                      _faqs[i].$3,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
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

// ───────────────────────────────────────────────────────────────────────────
// Save-for-offline placeholder — sets up the offline-bundle work without
// shipping it. Disabled tile with a "Coming soon" chip.
// ───────────────────────────────────────────────────────────────────────────

class _SaveForOfflineTile extends StatelessWidget {
  const _SaveForOfflineTile();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      enabled: false,
      label: 'Save plan for offline — coming soon',
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: scheme.outlineVariant,
            style: BorderStyle.solid,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: FairColors.slate600.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Symbols.cloud_download_rounded,
                color: FairColors.slate600,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Save plan for offline',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Cache gates, map, schedule & tips for cell-dead corners of the grounds.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: FairColors.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: FairColors.amber.withValues(alpha: 0.4),
                ),
              ),
              child: const Text(
                'COMING SOON',
                style: TextStyle(
                  color: FairColors.warning,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OutlineLinkButton extends StatelessWidget {
  const _OutlineLinkButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outline),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: scheme.primary),
              const SizedBox(width: 10),
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Symbols.arrow_outward_rounded,
                size: 16,
                color: scheme.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}


import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/fair_colors.dart';
import '../../core/widgets/category_chip.dart';
import '../../core/widgets/fair_button.dart';
import '../../core/widgets/fair_card.dart';
import '../../core/widgets/section_header.dart';
import '../../data/models/building.dart';
import '../../data/models/event.dart';
import '../../data/models/new_food.dart';
import '../../data/models/vendor.dart';
import '../../data/repositories/fair_repository.dart';
import '../search/search_index.dart';
import 'favorites.dart';

/// Polymorphic detail screen. Accepts a [SearchHit] (preferred — keeps the
/// favorite id stable) or one of the typed payloads directly.
///
/// The screen branches on the payload type so each entity gets the
/// information that matters to it: vendors get menus, events get
/// times+tickets, buildings get nearby vendors, new foods get a "find the
/// vendor" jump.
class DetailScreen extends ConsumerWidget {
  const DetailScreen({super.key, this.hit, this.payload, this.id});

  /// Preferred entry point — carries an id used by [FavoritesNotifier].
  final SearchHit? hit;

  /// Direct payload entry point (Building/Vendor/FairEvent/NewFood/MenuItem).
  final Object? payload;

  /// Stable id if [hit] is null. Falls back to a synthetic key.
  final String? id;

  Object get _payload {
    if (hit != null) return hit!.payload;
    if (payload != null) return payload!;
    throw StateError('DetailScreen requires either hit or payload');
  }

  String get _id {
    if (hit != null) return hit!.id;
    if (id != null) return id!;
    final p = _payload;
    if (p is Building) return 'building:${p.id}';
    if (p is Vendor) return 'vendor:${p.id}';
    if (p is FairEvent) return 'event:${p.id}';
    if (p is NewFood) return 'newfood:${p.id}';
    return 'unknown';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = _payload;
    // Watch the fair data once for the whole detail screen and thread the
    // resolved snapshot into each body, instead of each body watching the
    // provider independently.
    final data = ref.watch(fairDataProvider).valueOrNull;
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: theme.colorScheme.surface,
              foregroundColor: theme.colorScheme.onSurface,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Symbols.arrow_back_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              actions: [
                Consumer(builder: (context, ref, _) {
                  final fav = ref.watch(favoritesProvider).contains(_id);
                  return IconButton(
                    tooltip:
                        fav ? 'Remove from favorites' : 'Add to favorites',
                    icon: Icon(
                      fav ? Symbols.star_rounded : Symbols.star_outline_rounded,
                      color: fav
                          ? FairColors.cornYellowDark
                          : theme.colorScheme.onSurface,
                    ),
                    onPressed: () =>
                        ref.read(favoritesProvider.notifier).toggle(_id),
                  );
                }),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              sliver: SliverList.list(
                children: _bodyFor(context, ref, p, data),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _bodyFor(
      BuildContext context, WidgetRef ref, Object p, FairData? data) {
    if (p is Building) return _BuildingBody(building: p).build(context, ref);
    if (p is Vendor) return _VendorBody(vendor: p, data: data).build(context, ref);
    if (p is FairEvent) {
      return _EventBody(event: p, id: _id, data: data).build(context, ref);
    }
    if (p is NewFood) return _NewFoodBody(food: p, data: data).build(context, ref);
    if (p is MenuItem) {
      return _MenuItemBody(item: p, vendorId: hit?.vendorId, data: data)
          .build(context, ref);
    }
    return [
      const Text('No details available for this item yet.'),
    ];
  }
}

/// Navigate to the map, spotlighting [focusId] (a building or vendor id) when
/// known so the listing's "show on map" lands on just that venue + you,
/// instead of the full sea of pins.
void _navigateToMap(BuildContext context, String? focusId) {
  GoRouter.of(context).push(focusId == null ? '/map' : '/map?focus=$focusId');
}

// ---------------------------------------------------------------------------
// Building
// ---------------------------------------------------------------------------

class _BuildingBody {
  _BuildingBody({required this.building});
  final Building building;

  List<Widget> build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final nearby = ref.watch(nearbyVendorsProvider(building.id));

    return [
      Text(building.name, style: theme.textTheme.displaySmall),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          CategoryChip(
            label: _humanCategory(building.category),
            category: building.category,
          ),
          if (building.wheelchairAccessible == true)
            const CategoryChip(
              label: 'Accessible',
              icon: Symbols.accessible_rounded,
              color: FairColors.success,
            ),
          if (building.nursingRoom)
            const CategoryChip(
              label: 'Nursing room',
              icon: Symbols.child_care_rounded,
              color: FairColors.midwayPink,
            ),
        ],
      ),
      const SizedBox(height: 16),
      if (building.description.isNotEmpty)
        Text(building.description, style: theme.textTheme.bodyLarge),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: FairButton.primary(
              label: 'Show on map',
              icon: Symbols.map_rounded,
              onPressed: () => _navigateToMap(context, building.id),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FairButton.secondary(
              label: 'Get directions',
              icon: Symbols.directions_rounded,
              onPressed: () => _openDirections(building.location, building.name),
            ),
          ),
        ],
      ),
      if (nearby.isNotEmpty) ...[
        const SizedBox(height: 24),
        const SectionHeader(
          title: 'Nearby vendors',
          padding: EdgeInsets.fromLTRB(0, 0, 0, 8),
        ),
        for (final v in nearby)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FairCard.flat(
              title: v.name,
              subtitle: v.locationDescription,
              leadingIcon: Symbols.restaurant_rounded,
              leadingIconColor: FairColors.categoryAccent('food', isDark: isDark),
            ),
          ),
      ],

      // ── Suggest an update ─────────────────────────────────────────────
      const SizedBox(height: 24),
      const Divider(),
      const SizedBox(height: 16),
      _SuggestBuildingUpdateButton(building: building),
    ];
  }
}

// ---------------------------------------------------------------------------
// Vendor
// ---------------------------------------------------------------------------

class _VendorBody {
  _VendorBody({required this.vendor, required this.data});
  final Vendor vendor;
  final FairData? data;

  List<Widget> build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final foodAccent = FairColors.categoryAccent('food', isDark: isDark);
    final infoAccent = FairColors.categoryAccent('info', isDark: isDark);
    final data = this.data;
    final nearest = data != null && vendor.nearestBuildingId != null
        ? data.buildingById[vendor.nearestBuildingId!]
        : null;

    return [
      Text(vendor.name, style: theme.textTheme.displaySmall),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          CategoryChip(
            label: _vendorCategoryLabel(vendor),
            category: _vendorCategoryKey(vendor),
          ),
          if (vendor.isNew)
            const CategoryChip(
              label: 'New this year',
              icon: Symbols.auto_awesome_rounded,
              color: FairColors.cornYellowDark,
            ),
          if (vendor.cashOnly)
            const CategoryChip(
              label: 'Cash only',
              icon: Symbols.payments_rounded,
              color: FairColors.warning,
            ),
        ],
      ),
      const SizedBox(height: 16),
      if (vendor.signatureItem != null && vendor.signatureItem!.isNotEmpty)
        FairCard.flat(
          leadingIcon: Symbols.local_fire_department_rounded,
          leadingIconColor: foodAccent,
          title: 'Signature: ${vendor.signatureItem}',
          subtitle: 'Order this if it\'s your first time.',
        ),
      if (vendor.locationDescription.isNotEmpty) ...[
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(Symbols.location_on_rounded,
                color: infoAccent, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(vendor.locationDescription,
                  style: theme.textTheme.bodyMedium),
            ),
          ],
        ),
      ],
      if (nearest != null) ...[
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Symbols.apartment_rounded,
                color: infoAccent, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Near ${nearest.name}',
                  style: theme.textTheme.bodyMedium),
            ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: FairButton.primary(
              label: 'Show on map',
              icon: Symbols.map_rounded,
              onPressed: () => _navigateToMap(context, vendor.id),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FairButton.secondary(
              label: 'Get directions',
              icon: Symbols.directions_rounded,
              onPressed: () => _openDirections(vendor.location, vendor.name),
            ),
          ),
        ],
      ),
      if (vendor.menu.isNotEmpty) ...[
        const SizedBox(height: 24),
        const SectionHeader(
          title: 'On the menu',
          padding: EdgeInsets.fromLTRB(0, 0, 0, 8),
        ),
        for (final m in vendor.menu)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FairCard.flat(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.name, style: theme.textTheme.titleSmall),
                        if (m.description != null &&
                            m.description!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(m.description!,
                              style: theme.textTheme.bodySmall),
                        ],
                      ],
                    ),
                  ),
                  if (m.formattedPrice.isNotEmpty)
                    Text(m.formattedPrice,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: foodAccent,
                          fontWeight: FontWeight.w700,
                        )),
                ],
              ),
            ),
          ),
      ],

      // ── Suggest an update ─────────────────────────────────────────────
      const SizedBox(height: 24),
      const Divider(),
      const SizedBox(height: 16),
      _SuggestUpdateButton(vendor: vendor),
    ];
  }
}

// ---------------------------------------------------------------------------
// Suggest an update button (vendor + building)
// ---------------------------------------------------------------------------

class _SuggestUpdateButton extends StatelessWidget {
  const _SuggestUpdateButton({required this.vendor});
  final Vendor vendor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Is something wrong?',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => _openEmail(context),
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Suggest an update'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            textStyle: theme.textTheme.labelMedium,
          ),
        ),
      ],
    );
  }

  void _openEmail(BuildContext context) {
    final subject = Uri.encodeComponent('Vendor update: ${vendor.name}');
    final body = Uri.encodeComponent(
      'Hi,\n\nI found an issue with the ${vendor.name} listing in the MN State Fair app.\n\n'
      'Vendor ID: ${vendor.id}\n'
      'What needs updating:\n\n'
      '[Describe the correction here]\n\n'
      'Thank you!',
    );
    final uri = Uri.parse('mailto:updates@mnstatefair.guide?subject=$subject&body=$body');
    launchUrl(uri);
  }
}

class _SuggestBuildingUpdateButton extends StatelessWidget {
  const _SuggestBuildingUpdateButton({required this.building});
  final Building building;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Is something wrong?',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => _openEmail(context),
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Suggest an update'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            textStyle: theme.textTheme.labelMedium,
          ),
        ),
      ],
    );
  }

  void _openEmail(BuildContext context) {
    final subject = Uri.encodeComponent('Building update: ${building.name}');
    final body = Uri.encodeComponent(
      'Hi,\n\nI found an issue with the ${building.name} listing in the MN State Fair app.\n\n'
      'Building ID: ${building.id}\n'
      'What needs updating:\n\n'
      '[Describe the correction here]\n\n'
      'Thank you!',
    );
    final uri = Uri.parse('mailto:updates@mnstatefair.guide?subject=$subject&body=$body');
    launchUrl(uri);
  }
}

// ---------------------------------------------------------------------------
// Event
// ---------------------------------------------------------------------------

class _EventBody {
  _EventBody({required this.event, required this.id, required this.data});
  final FairEvent event;
  final String id;
  final FairData? data;

  List<Widget> build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final infoAccent = FairColors.categoryAccent('info', isDark: isDark);
    final data = this.data;
    final building = event.buildingId != null && data != null
        ? data.buildingById[event.buildingId!]
        : null;
    final whenText = _formatRange(event.start, event.end);

    return [
      Text(event.name, style: theme.textTheme.displaySmall),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          CategoryChip(
            label: _eventLabel(event.category),
            category: _eventCategoryKey(event.category),
          ),
          CategoryChip(
            label: event.ticketed ? 'Ticketed' : 'Free',
            icon: event.ticketed
                ? Symbols.confirmation_number_rounded
                : Symbols.local_activity_rounded,
            color: event.ticketed ? FairColors.lakeBlue : FairColors.success,
          ),
          if (event.priceRange != null && event.priceRange!.isNotEmpty)
            CategoryChip(
              label: event.priceRange!,
              icon: Symbols.payments_rounded,
              color: FairColors.warning,
            ),
        ],
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Icon(Symbols.schedule_rounded,
              color: infoAccent, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(whenText, style: theme.textTheme.bodyLarge)),
        ],
      ),
      if (building != null) ...[
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Symbols.location_on_rounded,
                color: infoAccent, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(building.name, style: theme.textTheme.bodyLarge)),
          ],
        ),
      ] else if (event.locationDescription != null) ...[
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Symbols.location_on_rounded,
                color: infoAccent, size: 20),
            const SizedBox(width: 8),
            Expanded(
                child: Text(event.locationDescription!,
                    style: theme.textTheme.bodyLarge)),
          ],
        ),
      ],
      if (event.description.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(event.description, style: theme.textTheme.bodyLarge),
      ],
      const SizedBox(height: 20),
      Consumer(builder: (context, ref, _) {
        final fav = ref.watch(favoritesProvider).contains(id);
        return Row(
          children: [
            Expanded(
              child: FairButton.primary(
                label: fav ? 'Remove from favorites' : 'Add to favorites',
                icon: fav
                    ? Symbols.star_rounded
                    : Symbols.star_outline_rounded,
                onPressed: () => ref.read(favoritesProvider.notifier).toggle(id),
              ),
            ),
            if (event.ticketUrl != null && event.ticketUrl!.isNotEmpty) ...[
              const SizedBox(width: 12),
              Expanded(
                child: FairButton.secondary(
                  label: 'Get tickets',
                  icon: Symbols.confirmation_number_rounded,
                  onPressed: () => _openUrl(event.ticketUrl!),
                ),
              ),
            ],
          ],
        );
      }),
      if (event.buildingId != null) ...[
        const SizedBox(height: 12),
        FairButton.secondary(
          label: 'Show on map',
          icon: Symbols.map_rounded,
          onPressed: () => _navigateToMap(context, event.buildingId),
        ),
      ],
    ];
  }

  String _formatRange(DateTime s, DateTime e) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    String hm(DateTime d) {
      final h = d.hour == 0 ? 12 : (d.hour > 12 ? d.hour - 12 : d.hour);
      final m = d.minute.toString().padLeft(2, '0');
      final ampm = d.hour >= 12 ? 'PM' : 'AM';
      return '$h:$m $ampm';
    }

    final sameDay = s.year == e.year && s.month == e.month && s.day == e.day;
    final dateStr = '${months[s.month]} ${s.day}, ${s.year}';
    if (sameDay) return '$dateStr • ${hm(s)} – ${hm(e)}';
    return '$dateStr ${hm(s)} → ${months[e.month]} ${e.day} ${hm(e)}';
  }
}

// ---------------------------------------------------------------------------
// New food
// ---------------------------------------------------------------------------

class _NewFoodBody {
  _NewFoodBody({required this.food, required this.data});
  final NewFood food;
  final FairData? data;

  List<Widget> build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final vendor = data?.vendorById[food.vendorId];

    return [
      Text(food.name, style: theme.textTheme.displaySmall),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          CategoryChip(
            label: 'New for ${food.year}',
            icon: Symbols.auto_awesome_rounded,
            color: FairColors.cornYellowDark,
          ),
          if (food.priceCents != null)
            CategoryChip(
              label: food.formattedPrice,
              icon: Symbols.payments_rounded,
              color: FairColors.barnRed,
            ),
          for (final tag in food.tags.take(3))
            CategoryChip(label: _humanTag(tag), color: FairColors.lakeBlue),
        ],
      ),
      const SizedBox(height: 16),
      if (food.description.isNotEmpty)
        Text(food.description, style: theme.textTheme.bodyLarge),
      const SizedBox(height: 16),
      if (vendor != null) ...[
        FairCard.flat(
          title: 'Sold by ${vendor.name}',
          subtitle: vendor.locationDescription.isNotEmpty
              ? vendor.locationDescription
              : null,
          leadingIcon: Symbols.storefront_rounded,
          leadingIconColor: FairColors.categoryAccent('food', isDark: isDark),
        ),
        const SizedBox(height: 12),
        FairButton.primary(
          label: 'Find the vendor',
          icon: Symbols.map_rounded,
          onPressed: () => _navigateToMap(context, food.vendorId),
        ),
      ] else
        FairCard.flat(
          title: 'Vendor details coming soon',
          subtitle: 'We\'ll add the stall location once the fair publishes it.',
          leadingIcon: Symbols.hourglass_empty_rounded,
        ),
    ];
  }
}

// ---------------------------------------------------------------------------
// Menu item
// ---------------------------------------------------------------------------

class _MenuItemBody {
  _MenuItemBody({required this.item, required this.vendorId, required this.data});
  final MenuItem item;
  final String? vendorId;
  final FairData? data;

  List<Widget> build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final vendor = vendorId != null ? data?.vendorById[vendorId!] : null;

    return [
      Text(item.name, style: theme.textTheme.displaySmall),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          if (item.isSignature)
            const CategoryChip(
              label: 'Signature dish',
              icon: Symbols.local_fire_department_rounded,
              color: FairColors.barnRed,
            ),
          if (item.isNew)
            const CategoryChip(
              label: 'New this year',
              icon: Symbols.auto_awesome_rounded,
              color: FairColors.cornYellowDark,
            ),
          if (item.formattedPrice.isNotEmpty)
            CategoryChip(
              label: item.formattedPrice,
              icon: Symbols.payments_rounded,
              color: FairColors.barnRed,
            ),
          for (final tag in item.tags.take(4))
            CategoryChip(label: _humanTag(tag), color: FairColors.lakeBlue),
        ],
      ),
      const SizedBox(height: 16),
      if (item.description != null && item.description!.isNotEmpty)
        Text(item.description!, style: theme.textTheme.bodyLarge),
      const SizedBox(height: 16),
      if (vendor != null)
        FairCard.flat(
          title: 'Sold at ${vendor.name}',
          subtitle: vendor.locationDescription.isNotEmpty
              ? vendor.locationDescription
              : null,
          leadingIcon: Symbols.storefront_rounded,
          leadingIconColor: FairColors.categoryAccent('food', isDark: isDark),
        ),
      const SizedBox(height: 12),
      FairButton.primary(
        label: 'Show on map',
        icon: Symbols.map_rounded,
        onPressed: () => _navigateToMap(context, vendorId),
      ),
    ];
  }
}

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

Future<void> _openDirections(LatLng loc, String label) async {
  // Universal "maps" URI works on both iOS (Apple Maps) and Android (Google Maps).
  final encoded = Uri.encodeComponent(label);
  final geo = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${loc.latitude},${loc.longitude}&destination_place_id=$encoded');
  try {
    await launchUrl(geo, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Best-effort — directions never block the user.
  }
}

Future<void> _openUrl(String raw) async {
  try {
    await launchUrl(Uri.parse(raw), mode: LaunchMode.externalApplication);
  } catch (_) {
    // Best-effort.
  }
}

String _humanCategory(String key) {
  switch (key) {
    case 'food':
      return 'Food';
    case 'livestock':
      return 'Livestock';
    case 'agriculture':
      return 'Agriculture';
    case 'exhibit':
      return 'Exhibit';
    case 'entertainment':
      return 'Entertainment';
    case 'shopping':
      return 'Shopping';
    case 'info':
      return 'Info';
    case 'restroom':
      return 'Restroom';
    case 'firstaid':
      return 'First aid';
    case 'atm':
      return 'ATM';
    case 'gate':
      return 'Gate';
    case 'parking':
      return 'Parking';
    case 'transit':
      return 'Transit';
    case 'midway':
      return 'Midway';
    case 'kidway':
      return 'Kidway';
    case 'concert':
      return 'Concert';
    case 'ride':
      return 'Ride';
    case 'stage':
      return 'Stage';
    case 'landmark':
      return 'Landmark';
    case 'service':
      return 'Service';
    default:
      return key.isEmpty ? '' : key[0].toUpperCase() + key.substring(1);
  }
}

String _eventLabel(String category) {
  switch (category) {
    case 'concert':
      return 'Concert';
    case 'parade':
      return 'Parade';
    case 'competition':
      return 'Competition';
    case 'judging':
      return 'Judging';
    case 'demo':
      return 'Demo';
    case 'contest':
      return 'Contest';
    case 'special_day':
      return 'Special day';
    case 'special_event':
      return 'Special event';
    case 'kids':
      return 'Kids';
    case 'food':
      return 'Food';
    case 'livestock':
      return 'Livestock';
    case 'agriculture':
      return 'Agriculture';
    case 'exhibit':
      return 'Exhibit';
    default:
      return 'Event';
  }
}

String _eventCategoryKey(String c) {
  switch (c) {
    case 'concert':
      return 'concert';
    case 'livestock':
    case 'judging':
      return 'livestock';
    case 'agriculture':
      return 'agriculture';
    case 'kids':
      return 'kidway';
    case 'food':
      return 'food';
    default:
      return 'entertainment';
  }
}

String _vendorCategoryKey(Vendor v) {
  if (v.category == 'food') {
    if (v.subcategory.contains('sweet') || v.subcategory.contains('donut')) {
      return 'sweet';
    }
    return 'food';
  }
  if (v.category == 'drink') return 'drink';
  if (v.category == 'merch') return 'shopping';
  return v.category;
}

String _vendorCategoryLabel(Vendor v) {
  switch (v.category) {
    case 'food':
      return 'Food';
    case 'drink':
      return 'Drinks';
    case 'merch':
      return 'Shopping';
    case 'service':
      return 'Service';
    default:
      return v.category.isEmpty
          ? 'Vendor'
          : v.category[0].toUpperCase() + v.category.substring(1);
  }
}

String _humanTag(String tag) {
  return tag
      .replaceAll('_', ' ')
      .split(' ')
      .map((w) => w.isEmpty ? w : (w[0].toUpperCase() + w.substring(1)))
      .join(' ');
}

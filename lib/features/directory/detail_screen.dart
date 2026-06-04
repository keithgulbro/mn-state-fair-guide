import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/fair_colors.dart';
import '../../core/widgets/category_chip.dart';
import '../../core/widgets/fair_button.dart';
import '../../core/widgets/fair_card.dart';
import '../../core/widgets/fair_photo.dart';
import '../../core/widgets/section_header.dart';
import '../../data/models/building.dart';
import '../../data/models/event.dart';
import '../../data/models/new_food.dart';
import '../../data/models/vendor.dart';
import '../../data/repositories/fair_repository.dart';
import '../map/map_focus.dart';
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
                icon: const Icon(Symbols.arrow_back_rounded),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              actions: [
                Consumer(builder: (context, ref, _) {
                  final fav = ref.watch(favoritesProvider).contains(_id);
                  return IconButton(
                    tooltip: fav ? 'Remove from my day' : 'Add to my day',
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
                children: _bodyFor(context, ref, p),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _bodyFor(BuildContext context, WidgetRef ref, Object p) {
    if (p is Building) return _BuildingBody(building: p).build(context, ref);
    if (p is Vendor) return _VendorBody(vendor: p).build(context, ref);
    if (p is FairEvent) return _EventBody(event: p, id: _id).build(context, ref);
    if (p is NewFood) return _NewFoodBody(food: p).build(context, ref);
    if (p is MenuItem) return _MenuItemBody(item: p, vendorId: hit?.vendorId).build(context, ref);
    return [
      const Text('No details available for this item yet.'),
    ];
  }
}

// ---------------------------------------------------------------------------
// Building
// ---------------------------------------------------------------------------

class _BuildingBody {
  _BuildingBody({required this.building});
  final Building building;

  List<Widget> build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final data = ref.watch(fairDataProvider).valueOrNull;
    final nearby = data == null ? <Vendor>[] : _nearbyVendors(data, building);
    final photo = FairPhotos.byBuildingId[building.id];

    return [
      // ── Photo header ──────────────────────────────────────────────────
      if (photo != null) ...[
        _PhotoHeader(photo: photo),
        const SizedBox(height: 20),
      ],

      // ── Title + tags ──────────────────────────────────────────────────
      Text(building.name, style: theme.textTheme.displaySmall),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          // Category chip color comes from the building's own category,
          // not from a fixed brand color.
          CategoryChip(
            label: _humanCategory(building.category),
            category: building.category,
          ),
          if (building.wheelchairAccessible == true)
            const CategoryChip(
              label: 'Accessible',
              icon: Symbols.accessible_rounded,
              color: FairColors.success,
            )
          else if (building.wheelchairAccessible == false)
            const CategoryChip(
              label: 'Limited access',
              icon: Symbols.accessible_forward_rounded,
              color: FairColors.warning,
            ),
          if (building.nursingRoom)
            const CategoryChip(
              label: 'Nursing room',
              icon: Symbols.child_care_rounded,
              color: FairColors.midwayPink,
            ),
        ],
      ),

      // ── Description ───────────────────────────────────────────────────
      if (building.description.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(building.description, style: theme.textTheme.bodyLarge),
      ],

      // ── Amenities ─────────────────────────────────────────────────────
      if (building.amenities.isNotEmpty) ...[
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final a in building.amenities)
              CategoryChip(
                label: _humanAmenity(a),
                icon: _amenityIcon(a),
                color: FairColors.lakeBlue,
              ),
          ],
        ),
      ],

      // ── Mini-map ──────────────────────────────────────────────────────
      const SizedBox(height: 20),
      _DetailMiniMap(
        location: building.location,
        label: building.name,
        onShowOnMap: () {
          ref.read(mapFocusProvider.notifier).focusBuilding(building);
          GoRouter.of(context).go('/map');
        },
        onDirections: () => _openDirections(building.location, building.name),
      ),

      // ── Nearby vendors ────────────────────────────────────────────────
      if (nearby.isNotEmpty) ...[
        const SizedBox(height: 28),
        const SectionHeader(
          title: 'Vendors nearby',
          subtitle: 'Stands closest to this building',
          padding: EdgeInsets.fromLTRB(0, 0, 0, 8),
        ),
        for (final v in nearby)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FairCard.flat(
              title: v.name,
              subtitle: v.locationDescription,
              leadingIcon: Symbols.restaurant_rounded,
              leadingIconColor: FairColors.barnRed,
            ),
          ),
      ],
    ];
  }

  List<Vendor> _nearbyVendors(FairData data, Building b) {
    final dist = Distance();
    final scored = data.vendors
        .map((v) => (v: v, d: dist.distance(b.location, v.location)))
        .toList()
      ..sort((a, b) => a.d.compareTo(b.d));
    return scored.take(5).map((r) => r.v).toList(growable: false);
  }
}

// ---------------------------------------------------------------------------
// Vendor
// ---------------------------------------------------------------------------

class _VendorBody {
  _VendorBody({required this.vendor});
  final Vendor vendor;

  List<Widget> build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = ref.watch(fairDataProvider).valueOrNull;
    final nearest = data != null && vendor.nearestBuildingId != null
        ? data.buildingById[vendor.nearestBuildingId!]
        : null;
    // Photo: check by vendor ID first, then fuzzy name lookup.
    final photo = FairPhotos.byVendorId[vendor.id] ??
        FairPhotos.lookupVendorPhotoByName(vendor.name);

    return [
      // ── Photo header ──────────────────────────────────────────────────
      if (photo != null) ...[
        _PhotoHeader(photo: photo),
        const SizedBox(height: 20),
      ],

      // ── Title + tags ──────────────────────────────────────────────────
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
          if (vendor.subcategory.isNotEmpty)
            CategoryChip(
              label: _humanSubcategory(vendor.subcategory),
              category: vendor.category,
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
            )
          else
            const CategoryChip(
              label: 'Cards accepted',
              icon: Symbols.credit_card_rounded,
              color: FairColors.success,
            ),
        ],
      ),

      // ── Signature item ────────────────────────────────────────────────
      // Uses harvestAmber (brand) — warm, celebratory, not the food-red.
      if (vendor.signatureItem != null && vendor.signatureItem!.isNotEmpty) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: FairColors.harvestAmber.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: FairColors.harvestAmber.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              const Icon(Symbols.local_fire_department_rounded,
                  color: FairColors.harvestAmber, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SIGNATURE ITEM',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: FairColors.harvestAmberDark,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      vendor.signatureItem!,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],

      // ── Location info ─────────────────────────────────────────────────
      if (vendor.locationDescription.isNotEmpty ||
          nearest != null) ...[
        const SizedBox(height: 16),
        if (vendor.locationDescription.isNotEmpty)
          _InfoRow(
            icon: Symbols.location_on_rounded,
            label: vendor.locationDescription,
          ),
        if (nearest != null)
          _InfoRow(
            icon: Symbols.apartment_rounded,
            label: 'Near ${nearest.name}',
          ),
      ],

      // ── Website ───────────────────────────────────────────────────────
      if (vendor.website != null && vendor.website!.isNotEmpty) ...[
        const SizedBox(height: 8),
        _InfoRow(
          icon: Symbols.open_in_new_rounded,
          label: vendor.website!,
          onTap: () => _openUrl(vendor.website!),
        ),
      ],

      // ── Mini-map ──────────────────────────────────────────────────────
      const SizedBox(height: 20),
      _DetailMiniMap(
        location: vendor.location,
        label: vendor.name,
        onShowOnMap: () {
          ref.read(mapFocusProvider.notifier).focusVendor(vendor);
          GoRouter.of(context).go('/map');
        },
        onDirections: () => _openDirections(vendor.location, vendor.name),
      ),

      // ── Menu guide ────────────────────────────────────────────────────
      if (vendor.menu.isNotEmpty) ...[
        const SizedBox(height: 28),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                'On the menu (guide only)',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Disclaimer — scraped data may not be current year. Wrapped in a
        // light amber/butter card so it catches the eye without alarming.
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: FairColors.butter,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: FairColors.harvestAmber.withValues(alpha: 0.25)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Symbols.info_rounded,
                  size: 16, color: FairColors.harvestAmberDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Menu is a general guide. Items and prices vary — confirm at the stand.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: FairColors.harvestAmberDark,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final m in vendor.menu)
          Padding(
            padding: const EdgeInsets.only(bottom: 1),
            // Pass showPrice: false — prices from scraped data are not
            // verified for the current year and could be wrong.
            child: _MenuRow(item: m, theme: theme, scheme: scheme,
                showPrice: false),
          ),
      ],
    ];
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.item,
    required this.theme,
    required this.scheme,
    this.showPrice = false,
  });
  final MenuItem item;
  final ThemeData theme;
  final ColorScheme scheme;
  // Prices from scraped data may not reflect current year — hide by default
  // unless we have a verified source.
  final bool showPrice;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        item.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (item.isNew) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: FairColors.cornYellowDark
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'NEW',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: FairColors.cornYellowDark,
                            fontWeight: FontWeight.w800,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    ],
                    if (item.isSignature) ...[
                      const SizedBox(width: 6),
                      Icon(
                        Symbols.star_rounded,
                        size: 14,
                        color: FairColors.barnRed,
                      ),
                    ],
                  ],
                ),
              ),
              // Only show price if explicitly opted in AND data is current.
              if (showPrice && item.formattedPrice.isNotEmpty) ...[
                const SizedBox(width: 12),
                Text(
                  item.formattedPrice,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: FairColors.barnRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
          if (item.description != null && item.description!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              item.description!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Divider(height: 1),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Event
// ---------------------------------------------------------------------------

class _EventBody {
  _EventBody({required this.event, required this.id});
  final FairEvent event;
  final String id;

  List<Widget> build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final data = ref.watch(fairDataProvider).valueOrNull;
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
          const Icon(Symbols.schedule_rounded,
              color: FairColors.lakeBlue, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(whenText, style: theme.textTheme.bodyLarge)),
        ],
      ),
      if (building != null) ...[
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Symbols.location_on_rounded,
                color: FairColors.lakeBlue, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(building.name, style: theme.textTheme.bodyLarge)),
          ],
        ),
      ] else if (event.locationDescription != null) ...[
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Symbols.location_on_rounded,
                color: FairColors.lakeBlue, size: 20),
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

      // Mini-map only when we have a venue location.
      if (building != null) ...[
        const SizedBox(height: 20),
        _DetailMiniMap(
          location: building.location,
          label: building.name,
          onShowOnMap: () {
            ref.read(mapFocusProvider.notifier).focusBuilding(building);
            GoRouter.of(context).go('/map');
          },
          onDirections: () =>
              _openDirections(building.location, building.name),
        ),
      ],

      const SizedBox(height: 20),
      Consumer(builder: (context, ref, _) {
        final fav = ref.watch(favoritesProvider).contains(id);
        return Row(
          children: [
            Expanded(
              child: FairButton.primary(
                label: fav ? 'Saved to my day' : 'Add to my day',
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
  _NewFoodBody({required this.food});
  final NewFood food;

  List<Widget> build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final data = ref.watch(fairDataProvider).valueOrNull;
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
          leadingIconColor: FairColors.barnRed,
        ),
        const SizedBox(height: 12),
        FairButton.primary(
          label: 'Find the vendor',
          icon: Symbols.map_rounded,
          onPressed: () {
            ref.read(mapFocusProvider.notifier).focusVendor(vendor);
            GoRouter.of(context).go('/map');
          },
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
  _MenuItemBody({required this.item, required this.vendorId});
  final MenuItem item;
  final String? vendorId;

  List<Widget> build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final data = ref.watch(fairDataProvider).valueOrNull;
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
          leadingIconColor: FairColors.barnRed,
        ),
      const SizedBox(height: 12),
      FairButton.primary(
        label: 'Show on map',
        icon: Symbols.map_rounded,
        onPressed: () {
          if (vendor != null) {
            ref.read(mapFocusProvider.notifier).focusVendor(vendor);
          }
          GoRouter.of(context).go('/map');
        },
      ),
    ];
  }
}

// ---------------------------------------------------------------------------
// Mini-map widget
// ---------------------------------------------------------------------------

/// A compact, non-interactive map tile that previews the location.
/// Tapping the map surface navigates to the full-screen map.
/// The two buttons below are the primary CTAs.
class _DetailMiniMap extends StatelessWidget {
  const _DetailMiniMap({
    required this.location,
    required this.label,
    required this.onShowOnMap,
    required this.onDirections,
  });

  final LatLng location;
  final String label;
  final VoidCallback onShowOnMap;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Map tile.
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: SizedBox(
            height: 180,
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCenter: location,
                    initialZoom: 17.5,
                    // No gestures — this is a preview, not an interactive map.
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                    backgroundColor: scheme.surfaceContainer,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.mnstatefair.app',
                      maxNativeZoom: 19,
                      retinaMode: true,
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: location,
                          width: 36,
                          height: 36,
                          child: Container(
                            decoration: BoxDecoration(
                              // barnRed pin — high contrast, stands out on map.
                              color: FairColors.barnRed,
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: Colors.white, width: 2.5),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x44000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Symbols.location_on_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                // Invisible tap overlay — tapping the map goes to full map.
                Positioned.fill(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onShowOnMap,
                      child: Align(
                        alignment: Alignment.bottomRight,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              // Warm dark tint — more Minnesota harvest than
                              // a cold black overlay.
                              color: FairColors.harvestAmberDark
                                  .withValues(alpha: 0.82),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Symbols.open_in_full_rounded,
                                    color: Colors.white, size: 13),
                                SizedBox(width: 5),
                                Text(
                                  'Open map',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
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
                ),
                // OSM attribution (required).
                Positioned(
                  left: 4,
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      '© OpenStreetMap',
                      style: TextStyle(fontSize: 9, color: Color(0xFF444444)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Action buttons strip.
        Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(16)),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _MapActionButton(
                    icon: Symbols.map_rounded,
                    label: 'Show on map',
                    color: FairColors.barnRed,
                    onTap: onShowOnMap,
                  ),
                ),
                VerticalDivider(
                    width: 1, color: scheme.outlineVariant),
                Expanded(
                  child: _MapActionButton(
                    icon: Symbols.directions_rounded,
                    label: 'Get directions',
                    color: FairColors.lakeBlue,
                    onTap: onDirections,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MapActionButton extends StatelessWidget {
  const _MapActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? FairColors.barnRed;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: c),
            const SizedBox(height: 4),
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: c,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Photo header widget
// ---------------------------------------------------------------------------

class _PhotoHeader extends StatelessWidget {
  const _PhotoHeader({required this.photo});
  final FairPhoto photo;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          SizedBox(
            height: 200,
            width: double.infinity,
            child: FairNetworkImage(photo: photo, fit: BoxFit.cover),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: PhotoAttributionChip(photo: photo),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared info row (used in vendor + building bodies)
// ---------------------------------------------------------------------------

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final widget = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: FairColors.lakeBlue),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: onTap != null
                    ? FairColors.lakeBlue
                    : theme.colorScheme.onSurface,
                decoration:
                    onTap != null ? TextDecoration.underline : null,
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: widget);
    }
    return widget;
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

String _humanSubcategory(String sub) {
  final s = sub.replaceAll('-', ' ').replaceAll('_', ' ');
  if (s.isEmpty) return '';
  return s[0].toUpperCase() + s.substring(1);
}

String _humanAmenity(String a) {
  switch (a.toLowerCase()) {
    case 'restroom':
    case 'restrooms':
      return 'Restrooms';
    case 'accessible_restroom':
    case 'accessible restroom':
      return 'Accessible restroom';
    case 'nursing_room':
    case 'nursing room':
      return 'Nursing room';
    case 'first_aid':
    case 'first aid':
      return 'First aid';
    case 'atm':
      return 'ATM';
    case 'water':
    case 'water_fountain':
      return 'Water refill';
    case 'seating':
      return 'Seating';
    case 'wifi':
      return 'Wi-Fi';
    default:
      return _humanSubcategory(a);
  }
}

IconData _amenityIcon(String a) {
  switch (a.toLowerCase()) {
    case 'restroom':
    case 'restrooms':
      return Symbols.wc_rounded;
    case 'accessible_restroom':
      return Symbols.accessible_rounded;
    case 'nursing_room':
      return Symbols.child_care_rounded;
    case 'first_aid':
      return Symbols.medical_services_rounded;
    case 'atm':
      return Symbols.local_atm_rounded;
    case 'water':
    case 'water_fountain':
      return Symbols.water_drop_rounded;
    case 'seating':
      return Symbols.chair_rounded;
    case 'wifi':
      return Symbols.wifi_rounded;
    default:
      return Symbols.check_circle_rounded;
  }
}

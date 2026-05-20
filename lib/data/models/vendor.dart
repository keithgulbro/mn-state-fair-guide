import 'package:latlong2/latlong.dart';

import 'lat_lng_point.dart';

/// A food, drink, or merchandise vendor. Some famous vendors (Sweet
/// Martha's, Tom Thumb Mini Donuts) have multiple locations on the
/// grounds — each gets its own [Vendor] with the same `franchiseId`.
class Vendor {
  const Vendor({
    required this.id,
    required this.name,
    required this.category,
    required this.subcategory,
    required this.location,
    required this.locationDescription,
    required this.menu,
    this.franchiseId,
    this.nearestBuildingId,
    this.signatureItem,
    this.keywords = const [],
    this.imageUrl,
    this.website,
    this.isNew = false,
    this.acceptsCards = true,
    this.cashOnly = false,
  });

  final String id;
  final String name;

  /// `food` | `drink` | `merch` | `service`
  final String category;

  /// e.g. `on_a_stick`, `fried`, `sweet`, `dairy`, `beer`, `asian`,
  /// `cheese_curds`, `pizza`, `bbq`, `corndog`, `mini_donuts`, etc.
  final String subcategory;

  final LatLng location;
  final String locationDescription;
  final List<MenuItem> menu;
  final String? franchiseId;
  final String? nearestBuildingId;
  final String? signatureItem;
  final List<String> keywords;
  final String? imageUrl;
  final String? website;
  final bool isNew;
  final bool acceptsCards;
  final bool cashOnly;

  String get searchHaystack {
    final menuTxt = menu.map((m) => '${m.name} ${m.tags.join(' ')}').join(' ');
    return [
      name,
      category,
      subcategory,
      signatureItem ?? '',
      ...keywords,
      locationDescription,
      menuTxt,
    ].join(' ').toLowerCase();
  }

  factory Vendor.fromJson(Map<String, dynamic> j) {
    final loc = latLngFromJson(j['location']) ??
        latLngFromJson([j['latitude'], j['longitude']]);
    if (loc == null) {
      throw FormatException('Vendor ${j['id']} missing location');
    }
    return Vendor(
      id: j['id'] as String,
      name: j['name'] as String,
      category: (j['category'] as String?) ?? 'food',
      subcategory: (j['subcategory'] as String?) ?? '',
      location: loc,
      locationDescription: (j['location_description'] as String?) ?? '',
      menu: ((j['menu'] as List?) ?? const [])
          .map((m) => MenuItem.fromJson(m as Map<String, dynamic>))
          .toList(growable: false),
      franchiseId: j['franchise_id'] as String?,
      nearestBuildingId: j['nearest_building_id'] as String?,
      signatureItem: j['signature_item'] as String?,
      keywords: (j['keywords'] as List?)?.cast<String>() ?? const [],
      imageUrl: j['image_url'] as String?,
      website: j['website'] as String?,
      isNew: (j['is_new'] as bool?) ?? false,
      acceptsCards: (j['accepts_cards'] as bool?) ?? true,
      cashOnly: (j['cash_only'] as bool?) ?? false,
    );
  }
}

class MenuItem {
  const MenuItem({
    required this.name,
    this.description,
    this.priceCents,
    this.tags = const [],
    this.isNew = false,
    this.isSignature = false,
  });

  final String name;
  final String? description;
  final int? priceCents;
  final List<String> tags;
  final bool isNew;
  final bool isSignature;

  String get formattedPrice {
    final p = priceCents;
    if (p == null) return '';
    final dollars = p ~/ 100;
    final cents = p % 100;
    if (cents == 0) return '\$$dollars';
    return '\$$dollars.${cents.toString().padLeft(2, '0')}';
  }

  factory MenuItem.fromJson(Map<String, dynamic> j) {
    int? cents;
    final rawPrice = j['price'];
    if (rawPrice is num) {
      cents = (rawPrice * 100).round();
    } else if (rawPrice is String) {
      final cleaned = rawPrice.replaceAll(RegExp(r'[^0-9.]'), '');
      final n = double.tryParse(cleaned);
      if (n != null) cents = (n * 100).round();
    }
    return MenuItem(
      name: j['name'] as String,
      description: j['description'] as String?,
      priceCents: cents,
      tags: (j['tags'] as List?)?.cast<String>() ?? const [],
      isNew: (j['is_new'] as bool?) ?? false,
      isSignature: (j['is_signature'] as bool?) ?? false,
    );
  }
}

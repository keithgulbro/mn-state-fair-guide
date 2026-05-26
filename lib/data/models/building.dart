import 'package:latlong2/latlong.dart';

import 'lat_lng_point.dart';

/// A named structure or zone on the fairgrounds — barns, exhibit halls,
/// stages, gates, parking lots, restrooms, first-aid stations, ATMs.
class Building {
  const Building({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.location,
    this.footprint = const [],
    this.altNames = const [],
    this.amenities = const [],
    this.imageUrl,
    this.wheelchairAccessible,
    this.nursingRoom = false,
  });

  final String id;
  final String name;

  /// One of: `food`, `livestock`, `agriculture`, `exhibit`, `entertainment`,
  /// `shopping`, `info`, `restroom`, `firstaid`, `atm`, `gate`, `parking`,
  /// `transit`, `midway`, `kidway`, `concert`. See [FairColors.category].
  final String category;
  final String description;
  final LatLng location;
  final List<LatLng> footprint;
  final List<String> altNames;
  final List<String> amenities;
  final String? imageUrl;

  /// `true` if confirmed-accessible, `false` if known to have access issues,
  /// `null` if undetermined. Distinguishing absent-data from confirmed-true
  /// keeps the building sheet honest — otherwise every untagged building
  /// renders a green "Wheelchair accessible" badge that isn't backed by data.
  final bool? wheelchairAccessible;
  final bool nursingRoom;

  /// Concatenated text used by the fuzzy search index.
  String get searchHaystack => [
        name,
        ...altNames,
        category,
        description,
        ...amenities,
      ].join(' ').toLowerCase();

  factory Building.fromJson(Map<String, dynamic> j) {
    final loc = latLngFromJson(j['location']) ??
        latLngFromJson([j['latitude'], j['longitude']]);
    if (loc == null) {
      throw FormatException('Building ${j['id']} missing location');
    }
    return Building(
      id: j['id'] as String,
      name: j['name'] as String,
      category: (j['category'] as String?) ?? 'exhibit',
      description: (j['description'] as String?) ?? '',
      location: loc,
      footprint: polygonFromJson(j['footprint'] ?? j['polygon']),
      altNames: ((j['alt_names'] ?? j['altNames']) as List?)?.cast<String>() ??
          const [],
      amenities: (j['amenities'] as List?)?.cast<String>() ?? const [],
      imageUrl: j['image_url'] as String?,
      wheelchairAccessible: j['wheelchair_accessible'] as bool?,
      nursingRoom: (j['nursing_room'] as bool?) ?? false,
    );
  }
}

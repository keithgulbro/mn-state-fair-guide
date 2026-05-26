import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/building.dart';
import '../../data/models/vendor.dart';

/// Cross-screen handoff for "show this pin highlighted on the map (with
/// walking directions)". Directory / Today / Ask all push a target into
/// this notifier, then navigate to /map; the map reads the target on
/// build, focuses the pin, drops a polyline from the user's location, and
/// flies the camera to the target.
///
/// Also carries an *ordered* list of vendors for the foodie persona's
/// "food crawl planner" — when [crawl] is non-null and has ≥2 stops, the
/// map renders a connecting walking polyline through them in order with
/// numbered halos. Single-target focus (vendor / building) still works
/// exactly as before; crawl is purely additive and orthogonal.
///
/// Cleared explicitly when the user dismisses the focus chip on the map.
@immutable
class MapFocus {
  const MapFocus({this.vendor, this.building, this.crawl});

  final Vendor? vendor;
  final Building? building;

  /// Ordered list of vendors making up a planned food crawl. The map
  /// connects them in this exact order with a dashed brand-coloured
  /// polyline and numbers each stop 1..N.
  final List<Vendor>? crawl;

  bool get isEmpty => vendor == null && building == null && !hasCrawl;

  bool get hasCrawl => crawl != null && crawl!.length >= 2;

  String? get id => vendor?.id ?? building?.id;
}

class MapFocusNotifier extends Notifier<MapFocus> {
  @override
  MapFocus build() => const MapFocus();

  void focusVendor(Vendor v) => state = MapFocus(vendor: v, crawl: state.crawl);
  void focusBuilding(Building b) =>
      state = MapFocus(building: b, crawl: state.crawl);

  /// Begin a food crawl through [vs] in the given order. Single-target
  /// focus (if any) is cleared so the new crawl owns the map.
  void startCrawl(List<Vendor> vs) =>
      state = MapFocus(crawl: List<Vendor>.unmodifiable(vs));

  /// Drop the crawl while leaving any single-target focus alone.
  void clearCrawl() =>
      state = MapFocus(vendor: state.vendor, building: state.building);

  void clear() => state = const MapFocus();
}

final mapFocusProvider =
    NotifierProvider<MapFocusNotifier, MapFocus>(MapFocusNotifier.new);

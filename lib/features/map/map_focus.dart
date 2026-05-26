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
/// Cleared explicitly when the user dismisses the focus chip on the map.
@immutable
class MapFocus {
  const MapFocus({this.vendor, this.building});

  final Vendor? vendor;
  final Building? building;

  bool get isEmpty => vendor == null && building == null;

  String? get id => vendor?.id ?? building?.id;
}

class MapFocusNotifier extends Notifier<MapFocus> {
  @override
  MapFocus build() => const MapFocus();

  void focusVendor(Vendor v) => state = MapFocus(vendor: v);
  void focusBuilding(Building b) => state = MapFocus(building: b);
  void clear() => state = const MapFocus();
}

final mapFocusProvider =
    NotifierProvider<MapFocusNotifier, MapFocus>(MapFocusNotifier.new);

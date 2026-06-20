import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../models/building.dart';
import '../models/event.dart';
import '../models/fair_info.dart';
import '../models/livestock_exhibit.dart';
import '../models/new_food.dart';
import '../models/vendor.dart';

// ---------------------------------------------------------------------------
// Top-level decode helpers for compute() — must be free functions (not
// closures) so Flutter can send them to a background isolate.
// ---------------------------------------------------------------------------

/// Decodes a JSON string that holds a list of [Building] objects.
List<Building> _decodeBuildings(String src) {
  final raw = json.decode(src);
  final list = raw is List
      ? raw
      : (raw is Map ? (raw['buildings'] as List? ?? const []) : const []);
  final out = <Building>[];
  for (final item in list) {
    if (item is Map<String, dynamic>) {
      try {
        out.add(Building.fromJson(item));
      } catch (_) {
        // Skip malformed entries.
      }
    }
  }
  return out;
}

/// Decodes a JSON string that holds a list of [Vendor] objects.
List<Vendor> _decodeVendors(String src) {
  final raw = json.decode(src);
  final list = raw is List
      ? raw
      : (raw is Map ? (raw['vendors'] as List? ?? const []) : const []);
  final out = <Vendor>[];
  for (final item in list) {
    if (item is Map<String, dynamic>) {
      try {
        out.add(Vendor.fromJson(item));
      } catch (_) {
        // Skip malformed entries.
      }
    }
  }
  return out;
}

/// Loads the bundled fair data from `assets/data/*.json`.
///
/// Each individual JSON file is optional — if the data scraper hasn't yet
/// produced a particular file, the repository falls back to an empty list
/// and the affected UI surfaces show their empty state. This keeps the app
/// usable even while data is still rolling in (matches the user's note
/// that "as news begins rolling out... we need to aggregate it").
class FairRepository {
  FairRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  // Cached snapshots — repository is a singleton via Riverpod, so this is
  // a one-time hydration that survives navigation.
  FairData? _cache;
  Future<FairData>? _inflight;

  Future<FairData> load({bool force = false}) {
    if (!force && _cache != null) return Future.value(_cache);
    return _inflight ??= _hydrate().whenComplete(() => _inflight = null);
  }

  Future<FairData> _hydrate() async {
    // All six asset reads are issued in parallel with Future.wait so the wall
    // time is determined by the slowest file rather than the sum of all files.
    //
    // The two largest files (vendors ~94 KB, buildings ~58 KB) additionally
    // decode their JSON on a background isolate via compute(), keeping the
    // main thread free to render the loading skeleton without jank.
    final results = await Future.wait([
      _loadInfo(),               // index 0
      _loadBuildingsParallel(), // index 1  — compute() isolate
      _loadVendorsParallel(),   // index 2  — compute() isolate
      _loadList(                 // index 3
        'assets/data/events.json',
        'events',
        FairEvent.fromJson,
      ),
      _loadList(                 // index 4
        'assets/data/new_foods_2026.json',
        'new_foods',
        NewFood.fromJson,
        fallbackPath: 'assets/data/new_foods_2025.json',
      ),
      _loadList(                 // index 5
        'assets/data/livestock.json',
        'exhibits',
        LivestockExhibit.fromJson,
      ),
    ]);

    final data = FairData(
      info: results[0] as FairInfo,
      buildings: results[1] as List<Building>,
      vendors: results[2] as List<Vendor>,
      events: results[3] as List<FairEvent>,
      newFoods: results[4] as List<NewFood>,
      livestock: results[5] as List<LivestockExhibit>,
    );
    _cache = data;
    return data;
  }

  /// Reads buildings.json from the asset bundle, then decodes on a background
  /// isolate so the main thread stays responsive.
  Future<List<Building>> _loadBuildingsParallel() async {
    try {
      final txt = await _bundle.loadString('assets/data/buildings.json');
      return compute(_decodeBuildings, txt);
    } catch (_) {
      return const [];
    }
  }

  /// Reads vendors.json from the asset bundle, then decodes on a background
  /// isolate so the main thread stays responsive.
  Future<List<Vendor>> _loadVendorsParallel() async {
    try {
      final txt = await _bundle.loadString('assets/data/vendors.json');
      return compute(_decodeVendors, txt);
    } catch (_) {
      return const [];
    }
  }

  Future<FairInfo> _loadInfo() async {
    try {
      final txt = await _bundle.loadString('assets/data/fair_info.json');
      final raw = json.decode(txt) as Map<String, dynamic>;
      // Strip leading `_meta` if present.
      raw.remove('_meta');
      return FairInfo.fromJson(raw);
    } catch (_) {
      return FairInfo.fallback();
    }
  }

  Future<List<T>> _loadList<T>(
    String path,
    String listKey,
    T Function(Map<String, dynamic>) decode, {
    String? fallbackPath,
  }) async {
    final attempts = [path, ?fallbackPath];
    for (final p in attempts) {
      try {
        final txt = await _bundle.loadString(p);
        final raw = json.decode(txt);
        final list = raw is List
            ? raw
            : (raw is Map ? (raw[listKey] as List? ?? const []) : const []);
        final out = <T>[];
        for (final item in list) {
          if (item is Map<String, dynamic>) {
            try {
              out.add(decode(item));
            } catch (_) {
              // Skip malformed entries so one bad row doesn't break the app.
            }
          }
        }
        // Treat an empty file (e.g. the placeholder 2026 new-foods file
        // before the official list is published) the same as a missing
        // file — keep trying the fallback paths until something has data.
        if (out.isEmpty) continue;
        return out;
      } catch (_) {
        continue;
      }
    }
    return const [];
  }
}

/// Aggregated snapshot of all loaded fair data. Indexed lookups are
/// computed once at construction so feature code can do `byId[...]` in O(1).
class FairData {
  FairData({
    required this.info,
    required this.buildings,
    required this.vendors,
    required this.events,
    required this.newFoods,
    this.livestock = const [],
  })  : buildingById = {for (final b in buildings) b.id: b},
        vendorById = {for (final v in vendors) v.id: v},
        livestockByBuildingId = _groupByBuilding(livestock);

  static Map<String, List<LivestockExhibit>> _groupByBuilding(
      List<LivestockExhibit> exhibits) {
    final out = <String, List<LivestockExhibit>>{};
    for (final e in exhibits) {
      if (e.buildingId.isEmpty) continue;
      (out[e.buildingId] ??= []).add(e);
    }
    return out;
  }

  final FairInfo info;
  final List<Building> buildings;
  final List<Vendor> vendors;
  final List<FairEvent> events;
  final List<NewFood> newFoods;

  /// Animal exhibits (breeds, judging schedules, fun facts) keyed off the
  /// barn/building they live in. Surfaced on the building detail sheet.
  final List<LivestockExhibit> livestock;

  final Map<String, Building> buildingById;
  final Map<String, Vendor> vendorById;

  /// Exhibits grouped by their barn building id — a single barn (e.g. the
  /// Sheep & Poultry Barn) can house several animal types.
  final Map<String, List<LivestockExhibit>> livestockByBuildingId;

  Iterable<FairEvent> eventsOn(DateTime day) =>
      events.where((e) => e.occursOn(day));
}

final fairRepositoryProvider = Provider<FairRepository>((ref) {
  return FairRepository();
});

/// The future-of-record for all bundled fair data. Most screens watch this
/// and render skeletons until it resolves.
final fairDataProvider = FutureProvider<FairData>((ref) async {
  final repo = ref.watch(fairRepositoryProvider);
  return repo.load();
});

/// The five nearest vendors to a building, computed once per building id and
/// memoized by Riverpod so the detail screen doesn't re-run the Haversine
/// sort on every rebuild. Returns an empty list until the data resolves or if
/// the building id is unknown.
final nearbyVendorsProvider =
    Provider.family<List<Vendor>, String>((ref, buildingId) {
  final data = ref.watch(fairDataProvider).valueOrNull;
  if (data == null) return const [];
  final building = data.buildingById[buildingId];
  if (building == null) return const [];
  final dist = const Distance();
  final scored = data.vendors
      .map((v) => (v: v, d: dist.distance(building.location, v.location)))
      .toList()
    ..sort((a, b) => a.d.compareTo(b.d));
  return scored.take(5).map((r) => r.v).toList(growable: false);
});

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/building.dart';
import '../models/event.dart';
import '../models/fair_info.dart';
import '../models/livestock_exhibit.dart';
import '../models/new_food.dart';
import '../models/vendor.dart';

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
    final info = await _loadInfo();
    final buildings = await _loadList(
      'assets/data/buildings.json',
      'buildings',
      Building.fromJson,
    );
    final vendors = await _loadList(
      'assets/data/vendors.json',
      'vendors',
      Vendor.fromJson,
    );
    final events = await _loadList(
      'assets/data/events.json',
      'events',
      FairEvent.fromJson,
    );
    final newFoods = await _loadList(
      'assets/data/new_foods_2026.json',
      'new_foods',
      NewFood.fromJson,
      fallbackPath: 'assets/data/new_foods_2025.json',
    );
    final livestockExhibits = await _loadList(
      'assets/data/livestock.json',
      'exhibits',
      LivestockExhibit.fromJson,
    );
    final data = FairData(
      info: info,
      buildings: buildings,
      vendors: vendors,
      events: events,
      newFoods: newFoods,
      livestockExhibits: livestockExhibits,
    );
    _cache = data;
    return data;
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
    this.livestockExhibits = const [],
  })  : buildingById = {for (final b in buildings) b.id: b},
        vendorById = {for (final v in vendors) v.id: v},
        livestockByBuildingId = {
          for (final l in livestockExhibits)
            if (l.buildingId.isNotEmpty) l.buildingId: l,
        };

  final FairInfo info;
  final List<Building> buildings;
  final List<Vendor> vendors;
  final List<FairEvent> events;
  final List<NewFood> newFoods;
  final List<LivestockExhibit> livestockExhibits;

  final Map<String, Building> buildingById;
  final Map<String, Vendor> vendorById;

  /// Indexed by building id — note multiple exhibits can share a building
  /// (e.g. the Sheep & Poultry Barn houses sheep, poultry, rabbits, goats).
  /// This map keeps only the last-loaded exhibit per building; UI code that
  /// wants every exhibit at a building should filter [livestockExhibits].
  final Map<String, LivestockExhibit> livestockByBuildingId;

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

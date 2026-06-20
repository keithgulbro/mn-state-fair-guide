import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:mn_state_fair/data/models/building.dart';
import 'package:mn_state_fair/data/models/fair_info.dart';
import 'package:mn_state_fair/data/models/vendor.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';

/// Unit tests for [nearbyVendorsProvider] (and the underlying nearest-vendor
/// sort over [FairData]).
///
/// Strategy: override [fairDataProvider] with a hand-built [FairData] fixture
/// containing a single anchor building and several vendors placed at known,
/// monotonically increasing latitude offsets. Because the offsets only vary in
/// latitude (longitude held constant), Haversine distance is strictly
/// proportional to the offset magnitude, so the expected nearest-first ordering
/// is unambiguous and does not depend on the wall clock.
void main() {
  // Anchor point near the real fairgrounds. Vendors are offset purely in
  // latitude so distance ordering is deterministic.
  const anchorLat = 44.9800;
  const anchorLng = -93.1700;

  Building _building(String id) => Building(
        id: id,
        name: 'Anchor $id',
        category: 'exhibit',
        description: '',
        location: LatLng(anchorLat, anchorLng),
      );

  /// A vendor offset [deltaLat] degrees north of the anchor.
  Vendor _vendorAt(String id, double deltaLat) => Vendor(
        id: id,
        name: 'Vendor $id',
        category: 'food',
        subcategory: 'fried',
        location: LatLng(anchorLat + deltaLat, anchorLng),
        locationDescription: '',
        menu: const [],
      );

  /// Builds a [FairData] fixture from the given buildings + vendors.
  FairData _data({
    required List<Building> buildings,
    required List<Vendor> vendors,
  }) =>
      FairData(
        info: FairInfo.fallback(),
        buildings: buildings,
        vendors: vendors,
        events: const [],
        newFoods: const [],
      );

  /// Spins up a [ProviderContainer] whose [fairDataProvider] resolves
  /// immediately to [data], so the synchronous `valueOrNull` read inside
  /// [nearbyVendorsProvider] sees the fixture.
  ProviderContainer _containerWith(FairData data) {
    return ProviderContainer(
      overrides: [
        fairDataProvider.overrideWith((ref) async => data),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────────────────
  // Empty / unknown-building behaviour
  // ───────────────────────────────────────────────────────────────────────
  group('nearbyVendorsProvider — empty cases', () {
    test('returns empty list while data is still loading (null valueOrNull)',
        () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      // fairDataProvider not yet resolved → valueOrNull is null.
      final result = container.read(nearbyVendorsProvider('anything'));
      expect(result, isEmpty);
    });

    test('unknown buildingId → empty list', () async {
      final data = _data(
        buildings: [_building('anchor')],
        vendors: [
          _vendorAt('v1', 0.0001),
          _vendorAt('v2', 0.0002),
        ],
      );
      final container = _containerWith(data);
      addTearDown(container.dispose);

      // Force the FutureProvider to resolve so valueOrNull is populated.
      await container.read(fairDataProvider.future);

      final result = container.read(nearbyVendorsProvider('does-not-exist'));
      expect(result, isEmpty);
    });

    test('known building but no vendors → empty list', () async {
      final data = _data(
        buildings: [_building('anchor')],
        vendors: const [],
      );
      final container = _containerWith(data);
      addTearDown(container.dispose);
      await container.read(fairDataProvider.future);

      final result = container.read(nearbyVendorsProvider('anchor'));
      expect(result, isEmpty);
    });
  });

  // ───────────────────────────────────────────────────────────────────────
  // Nearest-first ordering and top-N truncation
  // ───────────────────────────────────────────────────────────────────────
  group('nearbyVendorsProvider — nearest-first ordering', () {
    test('orders vendors by ascending distance from the building', () async {
      // Deliberately insert vendors out of order so we know the provider sorts
      // rather than preserving insertion order.
      final data = _data(
        buildings: [_building('anchor')],
        vendors: [
          _vendorAt('far', 0.0040), // ~445 m
          _vendorAt('near', 0.0005), // ~56 m  → closest
          _vendorAt('mid', 0.0020), // ~222 m
        ],
      );
      final container = _containerWith(data);
      addTearDown(container.dispose);
      await container.read(fairDataProvider.future);

      final result = container.read(nearbyVendorsProvider('anchor'));
      final ids = result.map((v) => v.id).toList();
      expect(ids, ['near', 'mid', 'far']);
    });

    test('returns at most the five nearest vendors (top-N truncation)',
        () async {
      // Seven vendors at increasing distance; expect only the five closest,
      // in nearest-first order.
      final vendors = <Vendor>[
        for (var i = 0; i < 7; i++) _vendorAt('v$i', 0.0005 * (i + 1)),
      ];
      // Shuffle the input order to prove the provider re-sorts deterministically.
      final shuffled = [
        vendors[6],
        vendors[0],
        vendors[3],
        vendors[1],
        vendors[5],
        vendors[2],
        vendors[4],
      ];
      final data = _data(
        buildings: [_building('anchor')],
        vendors: shuffled,
      );
      final container = _containerWith(data);
      addTearDown(container.dispose);
      await container.read(fairDataProvider.future);

      final result = container.read(nearbyVendorsProvider('anchor'));
      expect(result.length, 5);
      // v0..v4 are the five nearest, ordered nearest-first.
      expect(result.map((v) => v.id).toList(), ['v0', 'v1', 'v2', 'v3', 'v4']);
    });

    test('fewer than five vendors → returns all of them, sorted', () async {
      final data = _data(
        buildings: [_building('anchor')],
        vendors: [
          _vendorAt('b', 0.0020),
          _vendorAt('a', 0.0010),
        ],
      );
      final container = _containerWith(data);
      addTearDown(container.dispose);
      await container.read(fairDataProvider.future);

      final result = container.read(nearbyVendorsProvider('anchor'));
      expect(result.length, 2);
      expect(result.map((v) => v.id).toList(), ['a', 'b']);
    });

    test('the very nearest vendor is first even amid many candidates',
        () async {
      final vendors = <Vendor>[
        _vendorAt('z', 0.0030),
        _vendorAt('y', 0.0015),
        _vendorAt('winner', 0.00001), // essentially on top of the building
        _vendorAt('x', 0.0009),
      ];
      final data = _data(
        buildings: [_building('anchor')],
        vendors: vendors,
      );
      final container = _containerWith(data);
      addTearDown(container.dispose);
      await container.read(fairDataProvider.future);

      final result = container.read(nearbyVendorsProvider('anchor'));
      expect(result.first.id, 'winner');
    });
  });
}

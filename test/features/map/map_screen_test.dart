import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:mn_state_fair/data/models/building.dart';
import 'package:mn_state_fair/data/models/fair_info.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';
import 'package:mn_state_fair/features/map/map_screen.dart';
import 'package:mn_state_fair/services/location_service.dart';

/// Test double that pretends the device has no GPS — emits `null` on the
/// position stream and reports permission unavailable. Used by every test
/// here so we don't accidentally hit the Geolocator platform channel.
class _NoLocationService implements LocationService {
  @override
  Future<LocationPermissionStatus> ensurePermission() async =>
      LocationPermissionStatus.unavailable;
  @override
  Future<LatLng?> currentPositionOnce() async => null;
  @override
  Stream<LatLng?> positionStream() async* {
    yield null;
  }
}

FairData _oneBuildingFixture() {
  return FairData(
    info: FairInfo.fallback(),
    buildings: [
      Building(
        id: 'cattle-barn',
        name: 'Cattle Barn',
        category: 'livestock',
        description: 'Big cattle barn.',
        location: const LatLng(44.9792, -93.1727),
      ),
    ],
    vendors: const [],
    events: const [],
    newFoods: const [],
  );
}

void main() {
  testWidgets(
      'MapScreen defaults to satellite, shows attribution + controls, and '
      'the layer toggle switches to the OSM street map', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationServiceProvider.overrideWithValue(_NoLocationService()),
        ],
        child: const MaterialApp(home: MapScreen()),
      ),
    );

    // Initial pump kicks off the FutureProvider for fair data. We then
    // pump a few frames to let the shimmer + the attribution settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Satellite is the default base layer, so the Esri imagery credit must
    // render (legal requirement) and the toggle offers to switch to the map.
    expect(find.text('Imagery © Esri, Maxar, Earthstar Geographics'),
        findsOneWidget);
    expect(find.text('© OpenStreetMap'), findsNothing);
    expect(find.bySemanticsLabel('Switch to map view'), findsOneWidget);

    // Centre-on-fair + filter controls present via semantics.
    expect(find.bySemanticsLabel('Centre on the fair'), findsOneWidget);
    expect(find.bySemanticsLabel('Filter categories'), findsOneWidget);

    // Tapping the toggle flips to the OSM street base layer.
    await tester.tap(find.bySemanticsLabel('Switch to map view'));
    await tester.pump();
    expect(find.text('© OpenStreetMap'), findsOneWidget);
    expect(find.text('Imagery © Esri, Maxar, Earthstar Geographics'),
        findsNothing);
    expect(find.bySemanticsLabel('Switch to satellite view'), findsOneWidget);

    // Should not have thrown — sanity check.
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'spotlight: ?focus=<id> names just that venue with a Full map exit',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationServiceProvider.overrideWithValue(_NoLocationService()),
          fairDataProvider.overrideWith((ref) async => _oneBuildingFixture()),
        ],
        child: const MaterialApp(
          home: MapScreen(initialFocusId: 'cattle-barn'),
        ),
      ),
    );
    // Let the overridden fairData future resolve + the frame settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Spotlight banner names the single venue and offers a way back.
    expect(find.text('Cattle Barn'), findsOneWidget);
    expect(find.text('Full map'), findsOneWidget);

    // Exiting spotlight removes the banner (back to the full map).
    await tester.tap(find.text('Full map'));
    await tester.pump();
    expect(find.text('Cattle Barn'), findsNothing);
    expect(find.text('Full map'), findsNothing);

    expect(tester.takeException(), isNull);
  });

  testWidgets('MapScreen does not throw when fair data is still loading',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationServiceProvider.overrideWithValue(_NoLocationService()),
        ],
        child: const MaterialApp(home: MapScreen()),
      ),
    );

    await tester.pump(); // initial frame, providers start loading
    expect(tester.takeException(), isNull);
  });
}

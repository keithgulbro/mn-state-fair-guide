import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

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

void main() {
  testWidgets('MapScreen renders attribution and centre-on-fair control',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationServiceProvider.overrideWithValue(_NoLocationService()),
        ],
        child: const MaterialApp(home: MapScreen()),
      ),
    );

    // Initial pump kicks off the FutureProvider for fair data. We then
    // pump a few frames to let the shimmer + the OSM attribution settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // OSM attribution must render (legal requirement).
    expect(find.text('© OpenStreetMap'), findsOneWidget);

    // Centre-on-fair FAB should be present via its tooltip / semantics.
    expect(find.bySemanticsLabel('Centre on the fair'), findsOneWidget);

    // Filter FAB present.
    expect(find.bySemanticsLabel('Filter categories'), findsOneWidget);

    // Should not have thrown — sanity check.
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

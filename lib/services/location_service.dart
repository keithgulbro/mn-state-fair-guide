import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// The user-permission outcome for a location request.
///
/// Mapped down from [LocationPermission] so the UI doesn't need to know
/// about the differences between Android's "while in use" and iOS's
/// "always" — we just need a five-bucket answer:
///
///   - [granted]          : we can read GPS
///   - [denied]           : user said no this time, can ask again
///   - [deniedForever]    : iOS "Don't allow" or Android "Don't ask again"
///   - [serviceDisabled]  : OS location services are off entirely
///   - [unavailable]      : platform doesn't support location (desktop/web sim)
enum LocationPermissionStatus {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
  unavailable,
}

/// Thin wrapper around the [Geolocator] static API.
///
/// Exists so we can mock it in tests (the [LocationService] class itself can
/// be overridden via [locationServiceProvider]) and so we have one place to
/// catch the swarm of platform-specific exceptions that `geolocator` raises
/// on devices without GPS hardware (desktop, simulators, CI).
class LocationService {
  const LocationService();

  /// Asks the OS for "while in use" location permission, walking through
  /// the service-enabled → check → request flow. Safe to call repeatedly.
  Future<LocationPermissionStatus> ensurePermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return LocationPermissionStatus.serviceDisabled;

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      return _map(perm);
    } catch (_) {
      // Plugin throws MissingPluginException on platforms without an
      // implementation (e.g. Linux desktop, headless tests).
      return LocationPermissionStatus.unavailable;
    }
  }

  /// Best-effort one-shot read of the current position. Returns null if
  /// permission isn't granted, the service is off, or the platform doesn't
  /// support it. Never throws.
  Future<LatLng?> currentPositionOnce() async {
    final status = await ensurePermission();
    if (status != LocationPermissionStatus.granted) return null;
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return LatLng(pos.latitude, pos.longitude);
    } catch (_) {
      return null;
    }
  }

  /// Continuously emits the user's position as a [LatLng], or `null` if
  /// permission is denied / unavailable. The first event is emitted
  /// synchronously after permission resolution so the UI can react quickly.
  Stream<LatLng?> positionStream() async* {
    final status = await ensurePermission();
    if (status != LocationPermissionStatus.granted) {
      yield null;
      return;
    }
    // Emit a fast initial fix so the blue-dot appears as soon as possible.
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) yield LatLng(last.latitude, last.longitude);
    } catch (_) {
      // ignore — fall through to the live stream
    }

    try {
      final raw = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 3, // metres — don't spam updates while standing still
        ),
      );
      await for (final p in raw) {
        yield LatLng(p.latitude, p.longitude);
      }
    } catch (_) {
      // Platform doesn't actually support streaming (desktop / test) —
      // emit null so consumers can fall back to "outside the fair" UI.
      yield null;
    }
  }

  static LocationPermissionStatus _map(LocationPermission p) {
    switch (p) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return LocationPermissionStatus.granted;
      case LocationPermission.denied:
        return LocationPermissionStatus.denied;
      case LocationPermission.deniedForever:
        return LocationPermissionStatus.deniedForever;
      case LocationPermission.unableToDetermine:
        return LocationPermissionStatus.unavailable;
    }
  }
}

/// Singleton service. Tests override this to a fake; production uses the
/// real Geolocator-backed implementation.
final locationServiceProvider = Provider<LocationService>((ref) {
  return const LocationService();
});

/// Live user position. Emits `null` when permission is denied, the service
/// is off, or the platform can't provide location (e.g. desktop). Never
/// throws — downstream widgets can assume `data` is reliable.
final currentPositionProvider = StreamProvider<LatLng?>((ref) async* {
  final svc = ref.watch(locationServiceProvider);
  yield* svc.positionStream();
});

/// One-shot permission check, useful for FAB taps. Not auto-disposing — the
/// last status is cached for the session and refreshed by [refresh].
final locationPermissionProvider =
    FutureProvider<LocationPermissionStatus>((ref) async {
  final svc = ref.watch(locationServiceProvider);
  return svc.ensurePermission();
});

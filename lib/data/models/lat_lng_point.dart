import 'package:latlong2/latlong.dart';

/// JSON helpers for `LatLng` — the scraped data files store coordinates as
/// `[lat, lng]` arrays, and footprints as `[[lat,lng], ...]` polygons.
LatLng? latLngFromJson(dynamic raw) {
  if (raw is List && raw.length >= 2) {
    final lat = (raw[0] as num?)?.toDouble();
    final lng = (raw[1] as num?)?.toDouble();
    if (lat != null && lng != null) return LatLng(lat, lng);
  } else if (raw is Map) {
    final lat = (raw['lat'] as num?)?.toDouble() ??
        (raw['latitude'] as num?)?.toDouble();
    final lng = (raw['lng'] as num?)?.toDouble() ??
        (raw['lon'] as num?)?.toDouble() ??
        (raw['longitude'] as num?)?.toDouble();
    if (lat != null && lng != null) return LatLng(lat, lng);
  }
  return null;
}

List<LatLng> polygonFromJson(dynamic raw) {
  if (raw is! List) return const [];
  final out = <LatLng>[];
  for (final p in raw) {
    final ll = latLngFromJson(p);
    if (ll != null) out.add(ll);
  }
  return out;
}

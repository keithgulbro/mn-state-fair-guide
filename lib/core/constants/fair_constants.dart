import 'package:latlong2/latlong.dart';

/// Hard-coded geographic + branding constants used throughout the app.
///
/// The fairgrounds occupy ~322 acres in Falcon Heights, MN. The bounding
/// box below is generous enough to keep the map in view while panning, and
/// the center point is approximately the intersection of Cosgrove St and
/// Carnes Ave, which is roughly the visual center of the grounds.
class FairConstants {
  FairConstants._();

  static const String appName = 'Minnesota State Fair';
  static const String appTagline = 'The Great Minnesota Get-Together';
  static const String officialUrl = 'https://www.mnstatefair.org/';

  // The 2026 fair runs the 12 days ending on Labor Day (Sep 7, 2026).
  // Confirm against published dates in `fair_info.json` once the data agent
  // finishes — these are sane defaults for cold-start before assets load.
  static final DateTime fairStart2026 = DateTime(2026, 8, 27);
  static final DateTime fairEnd2026 = DateTime(2026, 9, 7);

  // Center of the fairgrounds (Cosgrove & Carnes).
  static const LatLng fairCenter = LatLng(44.9806, -93.1697);

  // Generous bounds — west of Snelling, east of Cleveland, south of
  // Larpenteur, north of Como.
  static const LatLng fairSouthWest = LatLng(44.9758, -93.1770);
  static const LatLng fairNorthEast = LatLng(44.9870, -93.1620);

  static const double minZoom = 14.5;
  static const double maxZoom = 19.0;
  static const double defaultZoom = 16.5;
}

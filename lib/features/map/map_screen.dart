import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart'
    as fmlm;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:go_router/go_router.dart';
import '../../core/constants/fair_constants.dart';
import '../../core/theme/fair_colors.dart';
import '../../data/models/building.dart';
import '../../data/models/vendor.dart';
import '../../data/repositories/fair_repository.dart';
import '../../services/location_service.dart';
import '../directory/favorites.dart';
import 'building_detail_sheet.dart';
import 'category_filter.dart';
import 'map_focus.dart';
import 'map_pin.dart';
import 'vendor_detail_sheet.dart';

/// The /map screen. A full-bleed OpenStreetMap canvas with the fair
/// rendered on top: polygons, building pins, vendor pins, you-are-here
/// dot, and an Apple-Maps-style cluster of floating controls.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen>
    with TickerProviderStateMixin {
  late final MapController _controller;
  double _zoom = FairConstants.defaultZoom;
  AnimationController? _flyAnim;

  /// Currently FOCUSED pin - used to render a persistent halo + label and
  /// (with the user's location) a dashed walking-directions polyline.
  /// Survives sheet dismissal so the user keeps seeing what they picked.
  Vendor? _focusedVendor;
  Building? _focusedBuilding;

  /// Active food crawl: an ordered list of vendors the user wants to walk
  /// between in sequence. When non-null and length ≥ 2, the canvas paints
  /// a dashed brand-colored polyline connecting them and numbers each
  /// stop. Single-target focus and crawl are orthogonal - a tap on a
  /// numbered badge promotes that stop to single-target focus.
  List<Vendor>? _crawl;

  /// One-shot dismissal of the cash-only heads-up pill (Explorer persona
  /// finding: first-timers shouldn't discover "stand is cash only" while
  /// already in line). Intentionally NOT persisted - a fresh open of the
  /// map shows it again. The user dismisses via a small × on the pill.
  bool _cashOnlyBannerDismissed = false;

  /// When true, uses ESRI World Imagery satellite tiles instead of OSM.
  /// Free, no API key required.
  bool _isSatellite = false;

  String? get _focusedId => _focusedVendor?.id ?? _focusedBuilding?.id;
  LatLng? get _focusedPoint =>
      _focusedVendor?.location ?? _focusedBuilding?.location;
  String? get _focusedName => _focusedVendor?.name ?? _focusedBuilding?.name;

  @override
  void initState() {
    super.initState();
    _controller = MapController();
    // After first frame, sync any cross-screen focus (e.g. user tapped
    // "Show on map" from Directory) into local state and fly to it.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // Sync cross-screen focus.
      final f = ref.read(mapFocusProvider);
      if (f.vendor != null) {
        setState(() => _focusedVendor = f.vendor);
        _flyTo(f.vendor!.location, 17.8);
      } else if (f.building != null) {
        setState(() => _focusedBuilding = f.building);
        _flyTo(f.building!.location, 17.8);
      }
      if (f.hasCrawl) {
        setState(() => _crawl = f.crawl);
        _flyToCrawl(f.crawl!);
      }
      // Auto-load location if permission is already granted - shows the
      // user's position immediately without requiring them to tap the button.
      final svc = ref.read(locationServiceProvider);
      final status = await svc.ensurePermission();
      if (!mounted) return;
      if (status == LocationPermissionStatus.granted) {
        // Invalidating the provider triggers a fresh position fetch which
        // updates currentPositionProvider and shows the blue dot.
        ref.invalidate(currentPositionProvider);
      }
    });
  }

  void _clearFocus() {
    setState(() {
      _focusedVendor = null;
      _focusedBuilding = null;
      _crawl = null;
    });
    ref.read(mapFocusProvider.notifier).clear();
  }

  /// Fly the camera to a reasonable centroid for [stops]. Cheap mean of
  /// the points; if the crawl is wide we step zoom out a notch so the
  /// connecting polyline is visible without extra fitting machinery.
  void _flyToCrawl(List<Vendor> stops) {
    if (stops.isEmpty) return;
    var lat = 0.0;
    var lng = 0.0;
    for (final v in stops) {
      lat += v.location.latitude;
      lng += v.location.longitude;
    }
    final center = LatLng(lat / stops.length, lng / stops.length);
    // Crude spread heuristic - anything beyond a few hundred meters
    // wants a slightly wider view than a single-pin focus.
    var maxDist = 0.0;
    for (final v in stops) {
      final d = _haversine(center, v.location);
      if (d > maxDist) maxDist = d;
    }
    final zoom = maxDist > 250 ? 16.6 : (maxDist > 120 ? 17.2 : 17.6);
    _flyTo(center, zoom);
  }

  @override
  void dispose() {
    _flyAnim?.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onMapEvent(MapEvent e) {
    if (e is MapEventMove ||
        e is MapEventMoveEnd ||
        e is MapEventDoubleTapZoom ||
        e is MapEventScrollWheelZoom ||
        e is MapEventFlingAnimation ||
        e is MapEventFlingAnimationEnd) {
      final newZoom = e.camera.zoom;
      if ((newZoom - _zoom).abs() > 0.01) {
        setState(() => _zoom = newZoom);
      }
    }
  }

  Future<void> _centerOnFair() async {
    _flyTo(FairConstants.fairCenter, FairConstants.defaultZoom);
  }

  Future<void> _centerOnMe() async {
    final svc = ref.read(locationServiceProvider);
    final status = await svc.ensurePermission();
    if (!mounted) return;
    if (status != LocationPermissionStatus.granted) {
      _showPermissionSnack(status);
      return;
    }
    final pos = await svc.currentPositionOnce();
    if (!mounted) return;
    if (pos == null) {
      _showSnack("Couldn't read your location right now.");
      return;
    }
    final inside = _isInsideFair(pos);
    _flyTo(pos, inside ? 17.5 : FairConstants.defaultZoom);
    if (!inside) {
      _showSnack("You're outside the fairgrounds - centered on the fair.");
    }
  }

  void _flyTo(LatLng target, double zoom) {
    // flutter_map 7's controller exposes `move` for instant jumps; we wrap
    // it in a short tween for that "fly to" feeling. AnimationController
    // approach because flutter_map has no built-in animateTo.
    final start = _controller.camera.center;
    final startZoom = _controller.camera.zoom;
    _flyAnim?.dispose();
    final anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _flyAnim = anim;
    final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
    curved.addListener(() {
      final t = curved.value;
      final lat = start.latitude + (target.latitude - start.latitude) * t;
      final lng = start.longitude + (target.longitude - start.longitude) * t;
      final z = startZoom + (zoom - startZoom) * t;
      _controller.move(LatLng(lat, lng), z);
    });
    anim.forward();
  }

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const CategoryFilterSheet(),
    );
  }

  void _showBuildingSheet(Building b) {
    setState(() {
      _focusedBuilding = b;
      _focusedVendor = null;
    });
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.4,
        minChildSize: 0.25,
        maxChildSize: 0.8,
        snap: true,
        snapSizes: const [0.4, 0.8],
        expand: false,
        builder: (ctx, scrollCtl) => BuildingDetailSheet(
          building: b,
          scrollController: scrollCtl,
          onClose: () => Navigator.of(ctx).maybePop(),
          onVendorTap: (v) {
            Navigator.of(ctx).pop();
            _showVendorSheet(v);
          },
        ),
      ),
    );
    // Focus persists past sheet close - user dismisses via focus chip.
  }

  void _showVendorSheet(Vendor v) {
    setState(() {
      _focusedVendor = v;
      _focusedBuilding = null;
    });
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.4,
        minChildSize: 0.25,
        maxChildSize: 0.8,
        snap: true,
        snapSizes: const [0.4, 0.8],
        expand: false,
        builder: (ctx, scrollCtl) => VendorDetailSheet(
          vendor: v,
          scrollController: scrollCtl,
          onClose: () => Navigator.of(ctx).maybePop(),
          onFindOnMap: () {
            Navigator.of(ctx).pop();
            _flyTo(v.location, 18.0);
          },
        ),
      ),
    );
  }

  void _showSnack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  void _showPermissionSnack(LocationPermissionStatus status) {
    final msg = switch (status) {
      LocationPermissionStatus.denied =>
        'Location permission is needed to centre on you.',
      LocationPermissionStatus.deniedForever =>
        'Location is blocked. Enable it in Settings to centre on you.',
      LocationPermissionStatus.serviceDisabled =>
        'Turn on location services to centre on you.',
      LocationPermissionStatus.unavailable =>
        "This device doesn't support location.",
      LocationPermissionStatus.granted => '',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        action: status == LocationPermissionStatus.deniedForever
            ? SnackBarAction(
                label: 'Settings',
                onPressed: () => launchUrl(Uri.parse('app-settings:')),
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fairAsync = ref.watch(fairDataProvider);
    final filter = ref.watch(categoryFilterProvider);
    final positionAsync = ref.watch(currentPositionProvider);
    final userPos = positionAsync.asData?.value;

    // Explorer-finding: surface cash-only vendor density before the user is
    // standing in line at one. Count once per build from the loaded data and
    // render a quiet pill until the user dismisses it for this session.
    final cashOnlyCount = fairAsync.asData?.value.vendors
            .where((v) => v.cashOnly)
            .length ??
        0;

    // Cross-screen focus pushes (Directory → Map, Ask → Map, etc.).
    ref.listen<MapFocus>(mapFocusProvider, (prev, next) {
      if (next.isEmpty) return;
      if (next.vendor != null && next.vendor?.id != _focusedVendor?.id) {
        setState(() {
          _focusedVendor = next.vendor;
          _focusedBuilding = null;
        });
        _flyTo(next.vendor!.location, 17.8);
      } else if (next.building != null &&
          next.building?.id != _focusedBuilding?.id) {
        setState(() {
          _focusedBuilding = next.building;
          _focusedVendor = null;
        });
        _flyTo(next.building!.location, 17.8);
      }
      // Crawl is independent of single-target focus - both can coexist
      // (e.g. crawl visible while user taps a single stop).
      final nextIds = next.crawl?.map((v) => v.id).join(',');
      final prevIds = _crawl?.map((v) => v.id).join(',');
      if (next.hasCrawl && nextIds != prevIds) {
        setState(() => _crawl = next.crawl);
        _flyToCrawl(next.crawl!);
      } else if (!next.hasCrawl && _crawl != null) {
        setState(() => _crawl = null);
      }
    });

    return Scaffold(
      body: Stack(
        children: [
          // Base map (always rendered so the screen never goes blank).
          _MapCanvas(
            controller: _controller,
            onMapEvent: _onMapEvent,
            zoom: _zoom,
            buildings: fairAsync.asData?.value.buildings ?? const [],
            vendors: fairAsync.asData?.value.vendors ?? const [],
            visibleCategories: filter,
            selectedId: _focusedId,
            focusedName: _focusedName,
            walkingFrom: userPos,
            walkingTo: _focusedPoint,
            showUserDot: userPos != null && _isInsideFair(userPos),
            crawl: _crawl,
            isSatellite: _isSatellite,
            onBuildingTap: _showBuildingSheet,
            onVendorTap: _showVendorSheet,
          ),

          // Sticky focus chip - walking ETA + clear button.
          if (_focusedPoint != null)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: _FocusChip(
                    name: _focusedName ?? '',
                    target: _focusedPoint!,
                    userPos: userPos,
                    // Tapping the chip opens the detail sheet - far more
                    // useful than re-flying the camera to a pin you're
                    // already looking at.
                    onShowOnMap: () {
                      if (_focusedVendor != null) {
                        _showVendorSheet(_focusedVendor!);
                      } else if (_focusedBuilding != null) {
                        _showBuildingSheet(_focusedBuilding!);
                      }
                    },
                    onClear: _clearFocus,
                  ),
                ),
              ),
            ),

          // OSM attribution - required by the OSM tile policy.
          const _Attribution(),

          // Off-fair banner if the user has location but is far away.
          if (userPos != null && !_isInsideFair(userPos))
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: _OffFairBanner(distanceMeters: _haversine(userPos, FairConstants.fairCenter)),
                ),
              ),
            ),

          // Cash-only heads-up pill (Explorer persona finding). Quiet
          // top-center pill that surfaces the count of cash-only stands and
          // jumps to the nearest ATM building on tap. Hidden when no
          // focused pin (we don't want to stack with the focus chip) and
          // when the user has dismissed it for this session.
          if (cashOnlyCount > 0 &&
              !_cashOnlyBannerDismissed &&
              _focusedPoint == null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Center(
                    child: _CashOnlyHeadsUpPill(
                      count: cashOnlyCount,
                      onTap: () =>
                          _focusNearestAtm(fairAsync.asData?.value, userPos),
                      onDismiss: () => setState(
                          () => _cashOnlyBannerDismissed = true),
                    ),
                  ),
                ),
              ),
            ),

          // Loading + error states overlay (centered).
          if (fairAsync.isLoading) const _LoadingShimmer(),
          if (fairAsync.hasError && !fairAsync.isLoading)
            _ErrorOverlay(
              onRetry: () => ref.invalidate(fairDataProvider),
            ),

          // Floating control stack (right side).
          Positioned(
            right: 12,
            bottom: 24,
            child: SafeArea(
              minimum: const EdgeInsets.only(bottom: 8),
              child: _ControlStack(
                onCenterOnMe: _centerOnMe,
                onCenterOnFair: _centerOnFair,
                onFilter: _openFilterSheet,
                onToggleSatellite: () =>
                    setState(() => _isSatellite = !_isSatellite),
                isSatellite: _isSatellite,
                hasUserLocation: userPos != null,
                filterCount: filter.length,
                allCount: kMapCategories.length,
                theme: theme,
              ),
            ),
          ),

          // Essentials FABs removed - Restroom/Nursing/First Aid are
          // accessible via the Ask tab and Find tab search.

          // Foodie persona entrypoint (bottom-CENTER). Reads the user's
          // favorited vendors and wires them into an ordered food crawl
          // that the canvas paints as a numbered polyline. Hidden once a
          // crawl is active - the user clears via the focus chip.
          if (_crawl == null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 28,
              child: SafeArea(
                minimum: const EdgeInsets.only(bottom: 8),
                child: Center(
                  child: _PlanCrawlPill(
                    onTap: () => _planCrawl(
                      fairAsync.asData?.value,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Pull starred vendors out of [favoritesProvider], resolve them via
  /// [FairData.vendorById], and start a crawl of up to 8 stops. Favorite
  /// ids are namespaced `kind:id` strings (see `favorites.dart`); we
  /// keep only the `vendor:` rows and strip the prefix to look up the
  /// Vendor object. Fewer than 2 hits → friendly snack instead of a
  /// half-empty polyline.
  void _planCrawl(FairData? fair) {
    if (fair == null) {
      _showSnack("Map data is still loading. Try again in a moment.");
      return;
    }
    final favorites = ref.read(favoritesProvider);
    const prefix = 'vendor:';
    final stops = <Vendor>[];
    final seen = <String>{};
    for (final id in favorites) {
      if (!id.startsWith(prefix)) continue;
      final vid = id.substring(prefix.length);
      final v = fair.vendorById[vid];
      if (v == null) continue;
      if (!seen.add(v.id)) continue;
      stops.add(v);
      if (stops.length >= 8) break;
    }
    if (stops.length < 2) {
      _showSnack('Star vendors as favorites to plan a crawl.');
      return;
    }
    ref.read(mapFocusProvider.notifier).startCrawl(stops);
  }

  /// Find the nearest building matching one of the parent-essential
  /// categories (restroom / nursing / first aid), focus it, and fly there.
  /// Falls back to the fair centre as the reference point when the user's
  /// location isn't known. Shows a friendly snack if nothing matches.
  void _findNearestEssential({
    required _EssentialKind kind,
    required List<Building> buildings,
    required LatLng? userPos,
  }) {
    bool matches(Building b) {
      final n = b.name.toLowerCase();
      final altLower = b.altNames.map((a) => a.toLowerCase()).toList();
      switch (kind) {
        case _EssentialKind.restroom:
          return b.category == 'restroom' || n.contains('restroom');
        case _EssentialKind.nursing:
          return b.nursingRoom ||
              n.contains('nursing') ||
              altLower.any((a) => a.contains('nursing'));
        case _EssentialKind.firstAid:
          return b.category == 'firstaid' ||
              n.contains('first aid') ||
              n.contains('medical') ||
              n.contains('aid station');
      }
    }

    final candidates = [for (final b in buildings) if (matches(b)) b];
    if (candidates.isEmpty) {
      _showSnack("Couldn't find a nearby ${kind.friendlyLabel}.");
      return;
    }
    final ref = userPos ?? FairConstants.fairCenter;
    candidates.sort((a, b) =>
        _haversine(ref, a.location).compareTo(_haversine(ref, b.location)));
    final nearest = candidates.first;
    setState(() {
      _focusedBuilding = nearest;
      _focusedVendor = null;
    });
    _flyTo(nearest.location, 18.0);
  }

  /// Tap-handler for the cash-only heads-up pill. Finds the nearest ATM
  /// (buildings with `category == 'atm'`) to the user (or fair-centre as
  /// fallback), focuses it, and flies the camera there. Shows a friendly
  /// snack if the data has no ATMs at all.
  void _focusNearestAtm(FairData? fair, LatLng? userPos) {
    if (fair == null) {
      _showSnack('Map data is still loading - try again in a moment.');
      return;
    }
    final atms = [for (final b in fair.buildings) if (b.category == 'atm') b];
    if (atms.isEmpty) {
      // No ATM in data - send them to Ask so they can find one verbally
      context.go('/ask');
      return;
    }
    final origin = userPos ?? FairConstants.fairCenter;
    atms.sort((a, b) =>
        _haversine(origin, a.location).compareTo(_haversine(origin, b.location)));
    final nearest = atms.first;

    // Focus on map + fly to it
    setState(() {
      _focusedBuilding = nearest;
      _focusedVendor = null;
    });
    _flyTo(nearest.location, 18.0);

    // Show the detail sheet after the fly animation settles
    Future.delayed(const Duration(milliseconds: 520), () {
      if (!mounted) return;
      _showBuildingSheet(nearest);
    });

    // Snackbar with distance
    final dist = _haversine(origin, nearest.location);
    final etaMin = (dist / 1.3 / 60).round().clamp(1, 99);
    final eta = dist < 80 ? 'right here' : '~$etaMin min walk';
    _showSnack('${nearest.name}  .  $eta');
  }
}

/// Tag for the three quick-essential categories rendered on the FAB stack.
enum _EssentialKind { restroom, nursing, firstAid }

extension _EssentialKindX on _EssentialKind {
  String get friendlyLabel => switch (this) {
        _EssentialKind.restroom => 'restroom',
        _EssentialKind.nursing => 'nursing room',
        _EssentialKind.firstAid => 'first aid station',
      };
}

// ─────────────────────────────────────────────────────────────────────────
// Map canvas
// ─────────────────────────────────────────────────────────────────────────

class _MapCanvas extends StatelessWidget {
  const _MapCanvas({
    required this.controller,
    required this.onMapEvent,
    required this.zoom,
    required this.buildings,
    required this.vendors,
    required this.visibleCategories,
    required this.selectedId,
    required this.focusedName,
    required this.walkingFrom,
    required this.walkingTo,
    required this.showUserDot,
    required this.crawl,
    required this.isSatellite,
    required this.onBuildingTap,
    required this.onVendorTap,
  });

  final MapController controller;
  final ValueChanged<MapEvent> onMapEvent;
  final double zoom;
  final List<Building> buildings;
  final List<Vendor> vendors;
  final Set<String> visibleCategories;
  final String? selectedId;
  final String? focusedName;
  final LatLng? walkingFrom;
  final LatLng? walkingTo;
  final bool showUserDot;

  /// When non-null and length >= 2, paints a numbered, dashed polyline
  /// through these vendors in order. Each numbered badge promotes that
  /// stop to single-target focus on tap (which surfaces the vendor sheet
  /// via the parent's [onVendorTap]).
  final List<Vendor>? crawl;
  final bool isSatellite;
  final ValueChanged<Building> onBuildingTap;
  final ValueChanged<Vendor> onVendorTap;

  /// Hand-tuned threshold for revealing per-polygon labels.
  static const double _labelZoomThreshold = 17.0;

  /// Vendors are dense - we only render every one at very high zoom.
  static const double _allVendorsZoomThreshold = 17.0;

  bool get _showLabels => zoom >= _labelZoomThreshold;
  bool get _showAllVendors => zoom >= _allVendorsZoomThreshold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final visibleBuildings = [
      for (final b in buildings)
        if (visibleCategories.contains(b.category)) b,
    ];
    final visibleVendors = [
      for (final v in vendors)
        if (visibleCategories.contains(v.category) &&
            (_showAllVendors || _isSignatureVendor(v)))
          v,
    ];

    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: FairConstants.fairCenter,
        initialZoom: FairConstants.defaultZoom,
        minZoom: FairConstants.minZoom,
        maxZoom: FairConstants.maxZoom,
        backgroundColor: theme.colorScheme.surface,
        onMapEvent: onMapEvent,
        cameraConstraint: CameraConstraint.contain(
          bounds: LatLngBounds(
            FairConstants.fairSouthWest,
            FairConstants.fairNorthEast,
          ),
        ),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.pinchZoom |
              InteractiveFlag.drag |
              InteractiveFlag.doubleTapZoom |
              InteractiveFlag.scrollWheelZoom |
              InteractiveFlag.flingAnimation,
        ),
      ),
      children: [
        TileLayer(
          // Satellite: ESRI World Imagery - free, no API key.
          // Street: OSM standard tiles.
          urlTemplate: isSatellite
              ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
              : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.mnstatefair.app',
          maxNativeZoom: 19,
          retinaMode: !isSatellite, // ESRI tiles don't support retina
          tileProvider: NetworkTileProvider(),
        ),

        // Hybrid label overlay - street names + building names on top of
        // satellite imagery. ESRI World Boundaries and Places Reference layer
        // is a transparent overlay (roads, labels, no background fill).
        // Only shown in satellite mode; street mode already has OSM labels.
        if (isSatellite)
          TileLayer(
            urlTemplate:
                'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}',
            userAgentPackageName: 'com.mnstatefair.app',
            maxNativeZoom: 19,
            retinaMode: false,
            tileProvider: NetworkTileProvider(),
          ),

        // Cream wash only in street mode - it kills satellite detail.
        if (!isSatellite)
          _CreamWash(color: theme.colorScheme.surface),

        // Parking lot outlines ONLY. Every other building category renders
        // as a pin - approximate rectangular polygon data on non-parking
        // buildings produces overlapping colored blobs that obscure the map
        // and give no useful spatial information. Parking polygons must have
        // surveyed GPS coordinates before being added to buildings.json.
        PolygonLayer(
          polygons: [
            for (final b in visibleBuildings)
              if (b.category == 'parking' && b.footprint.length >= 3)
                Polygon(
                  points: b.footprint,
                  color: _polygonFillFor(b),
                  borderColor: _polygonStrokeFor(b),
                  borderStrokeWidth: 1.8,
                  label: _showLabels ? _shortLabel(b.name) : null,
                  labelStyle: TextStyle(
                    fontFamily: theme.textTheme.titleSmall?.fontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    shadows: const [
                      Shadow(
                        offset: Offset(0, 0.5),
                        blurRadius: 2,
                        color: Color(0xCC000000),
                      ),
                    ],
                  ),
                  rotateLabel: false,
                  labelPlacement: PolygonLabelPlacement.polylabel,
                ),
          ],
        ),

        // Walking-route polyline (user → focused target). Drawn behind
        // pins so labels stay legible. Uses lakeBlue - calm, directional,
        // not alarming.
        if (walkingFrom != null && walkingTo != null)
          PolylineLayer(
            polylines: [
              Polyline(
                points: [walkingFrom!, walkingTo!],
                strokeWidth: 4.5,
                color: FairColors.lakeBlue,
                borderStrokeWidth: 2,
                borderColor: Colors.white,
                pattern: StrokePattern.dashed(segments: const [10, 8]),
              ),
            ],
          ),

        // Food-crawl polyline - dashed brand-colored route connecting
        // every starred vendor in chosen order. Drawn after the
        // single-target walking line so a crawl-in-progress visually
        // dominates. harvestAmber keeps the crawl warm and on-brand.
        if (crawl != null && crawl!.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(
                points: [for (final v in crawl!) v.location],
                strokeWidth: 4.5,
                color: FairColors.brand,
                borderStrokeWidth: 2,
                borderColor: Colors.white,
                pattern: StrokePattern.dashed(segments: const [10, 8]),
              ),
            ],
          ),

        // Building pins - non-selected rendered first (dimmed), selected last (on top).
        MarkerLayer(
          markers: [
            // Non-selected buildings first (dimmed when something is focused)
            for (final b in visibleBuildings)
              if (b.id != selectedId)
                Marker(
                  point: b.location,
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: selectedId != null ? 0.35 : 1.0,
                    child: _BuildingMarker(
                      building: b,
                      selected: false,
                      onTap: () => onBuildingTap(b),
                    ),
                  ),
                ),
            // Selected building last - full opacity, on top
            for (final b in visibleBuildings)
              if (b.id == selectedId)
                Marker(
                  point: b.location,
                  width: 140,
                  height: 62,
                  alignment: const Alignment(0, -0.48),
                  child: _BuildingMarker(
                    building: b,
                    selected: true,
                    onTap: () => onBuildingTap(b),
                  ),
                ),
          ],
        ),

        // Vendor pins - same dimming pattern.
        MarkerLayer(
          markers: [
            // Non-selected vendors first (dimmed when something is focused)
            for (final v in visibleVendors)
              if (v.id != selectedId)
                Marker(
                  point: v.location,
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: selectedId != null ? 0.35 : 1.0,
                    child: _VendorMarker(
                      vendor: v,
                      selected: false,
                      focusedLabel: null,
                      onTap: () => onVendorTap(v),
                    ),
                  ),
                ),
            // Selected vendor last - full opacity, on top
            for (final v in visibleVendors)
              if (v.id == selectedId)
                Marker(
                  point: v.location,
                  width: 140,
                  height: 62,
                  alignment: const Alignment(0, -0.48),
                  child: _VendorMarker(
                    vendor: v,
                    selected: true,
                    focusedLabel: _shortLabel(v.name),
                    onTap: () => onVendorTap(v),
                  ),
                ),
          ],
        ),

        // You-are-here dot.
        if (showUserDot)
          fmlm.CurrentLocationLayer(
            style: const fmlm.LocationMarkerStyle(
              marker: fmlm.DefaultLocationMarker(
                color: FairColors.lakeBlue,
              ),
              markerSize: Size.square(20),
              accuracyCircleColor: Color(0x331F4E79),
              headingSectorColor: Color(0x551F4E79),
            ),
            alignPositionOnUpdate: fmlm.AlignOnUpdate.never,
            alignDirectionOnUpdate: fmlm.AlignOnUpdate.never,
          ),

        // Crawl numbered badges - drawn last so a 1/2/3/… halo sits on
        // top of any vendor pin at the same point. Tapping a badge
        // promotes that stop to single-target focus via [onVendorTap].
        // The marker is sized to fit both the circular halo AND a small
        // white "vendor name + price chip" card stacked beneath it.
        if (crawl != null && crawl!.length >= 2)
          MarkerLayer(
            markers: [
              for (var i = 0; i < crawl!.length; i++)
                Marker(
                  point: crawl![i].location,
                  width: 140,
                  height: 76,
                  // Anchor the badge over the vendor point - label hangs
                  // below the pin like a flag rather than recentering.
                  alignment: const Alignment(0, -0.45),
                  child: _CrawlBadge(
                    index: i + 1,
                    vendor: crawl![i],
                    onTap: () => onVendorTap(crawl![i]),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _BuildingMarker extends StatelessWidget {
  const _BuildingMarker({
    required this.building,
    required this.onTap,
    this.selected = false,
  });
  final Building building;
  final VoidCallback onTap;
  final bool selected;
  @override
  Widget build(BuildContext context) {
    final cat = categoryFor(building.category);
    return Semantics(
      button: true,
      selected: selected,
      label: '${building.name}, ${cat.label}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: MapPin(
            color: cat.color,
            icon: cat.icon,
            emphasised: selected,
            label: selected ? _shortLabel(building.name) : null,
          ),
        ),
      ),
    );
  }
}

class _VendorMarker extends StatelessWidget {
  const _VendorMarker({
    required this.vendor,
    required this.onTap,
    this.selected = false,
    this.focusedLabel,
  });
  final Vendor vendor;
  final VoidCallback onTap;
  final bool selected;
  final String? focusedLabel;
  @override
  Widget build(BuildContext context) {
    final cat = categoryFor(vendor.category);
    return Semantics(
      button: true,
      selected: selected,
      label: '${vendor.name}, ${cat.label}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: MapPin(
            color: cat.color,
            icon: cat.icon,
            compact: !selected,
            emphasised: selected || _isSignatureVendor(vendor),
            label: focusedLabel,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Controls + chrome
// ─────────────────────────────────────────────────────────────────────────

class _ControlStack extends StatelessWidget {
  const _ControlStack({
    required this.onCenterOnMe,
    required this.onCenterOnFair,
    required this.onFilter,
    required this.onToggleSatellite,
    required this.isSatellite,
    required this.hasUserLocation,
    required this.filterCount,
    required this.allCount,
    required this.theme,
  });

  final VoidCallback onCenterOnMe;
  final VoidCallback onCenterOnFair;
  final VoidCallback onFilter;
  final VoidCallback onToggleSatellite;
  final bool isSatellite;
  final bool hasUserLocation;
  final int filterCount;
  final int allCount;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Satellite / street toggle - same size + style as _CircleControl.
        _CircleControl(
          icon: isSatellite
              ? Symbols.map_rounded
              : Symbols.satellite_alt_rounded,
          tooltip: isSatellite ? 'Street map' : 'Satellite',
          onTap: onToggleSatellite,
          theme: theme,
          highlight: isSatellite,
        ),
        const SizedBox(height: 10),
        _CircleControl(
          icon: Symbols.filter_list_rounded,
          tooltip: 'Filter categories',
          onTap: onFilter,
          badge: filterCount == allCount ? null : '$filterCount',
          theme: theme,
        ),
        const SizedBox(height: 10),
        _CircleControl(
          icon: Symbols.celebration_rounded,
          tooltip: 'Centre on the fair',
          onTap: onCenterOnFair,
          theme: theme,
        ),
        const SizedBox(height: 10),
        _CircleControl(
          icon: hasUserLocation
              ? Symbols.my_location_rounded
              : Symbols.location_searching_rounded,
          tooltip: 'Centre on my location',
          onTap: onCenterOnMe,
          highlight: true,
          theme: theme,
        ),
      ],
    );
  }
}

class _CircleControl extends StatelessWidget {
  const _CircleControl({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.theme,
    this.highlight = false,
    this.badge,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final ThemeData theme;
  final bool highlight;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final scheme = theme.colorScheme;
    final bg = highlight ? scheme.primary : scheme.surface;
    final fg = highlight ? scheme.onPrimary : scheme.onSurface;
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: bg,
          shape: const CircleBorder(),
          elevation: 4,
          shadowColor: Colors.black.withValues(alpha: 0.25),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 52,
              height: 52,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(icon, color: fg, size: 26),
                  if (badge != null)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: FairColors.brand,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        constraints: const BoxConstraints(minWidth: 16),
                        child: Text(
                          badge!,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution();
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Positioned(
      left: 8,
      bottom: 8,
      child: SafeArea(
        child: Material(
          color: theme.colorScheme.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => launchUrl(
              Uri.parse('https://www.openstreetmap.org/copyright'),
              mode: LaunchMode.externalApplication,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              child: Text(
                '© OpenStreetMap',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OffFairBanner extends StatelessWidget {
  const _OffFairBanner({required this.distanceMeters});
  final double distanceMeters;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final miles = distanceMeters / 1609.344;
    final pretty = miles >= 10
        ? miles.toStringAsFixed(0)
        : miles.toStringAsFixed(1);
    return Material(
      color: theme.colorScheme.inverseSurface.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(14),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(
              Symbols.travel_explore_rounded,
              color: theme.colorScheme.onInverseSurface,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'You are $pretty miles from the fairgrounds.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onInverseSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadingShimmer extends StatelessWidget {
  const _LoadingShimmer();
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: Shimmer.fromColors(
            baseColor:
                theme.colorScheme.surface.withValues(alpha: 0.4),
            highlightColor:
                theme.colorScheme.surface.withValues(alpha: 0.2),
            child: Container(
              width: 220,
              height: 60,
              decoration: BoxDecoration(
                color: theme.colorScheme.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(999),
              ),
              alignment: Alignment.center,
              child: Text(
                'Loading the fair…',
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorOverlay extends StatelessWidget {
  const _ErrorOverlay({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Positioned.fill(
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 16,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Symbols.cloud_off_rounded,
                size: 36,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 10),
              Text(
                "Couldn't load the fair data.",
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'The map will work, but pins are unavailable until we reconnect.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Symbols.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Translucent cream wash that gives OSM tiles a "branded" feel. Sits as a
/// flutter_map layer above the tiles and below the polygons. Light enough
/// that streets and labels remain readable underneath.
class _CreamWash extends StatelessWidget {
  const _CreamWash({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) {
    return MobileLayerTransformer(
      child: SizedBox.expand(
        child: ColoredBox(
          color: color.withValues(alpha: 0.18),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────────────────

Color _polygonFillFor(Building b) {
  final base = FairColors.category[b.category] ?? FairColors.lakeBlue;
  return base.withValues(alpha: 0.22);
}

Color _polygonStrokeFor(Building b) {
  final base = FairColors.category[b.category] ?? FairColors.lakeBlue;
  return base.withValues(alpha: 0.85);
}

bool _isInsideFair(LatLng p) {
  const sw = FairConstants.fairSouthWest;
  const ne = FairConstants.fairNorthEast;
  return p.latitude >= sw.latitude &&
      p.latitude <= ne.latitude &&
      p.longitude >= sw.longitude &&
      p.longitude <= ne.longitude;
}

double _haversine(LatLng a, LatLng b) {
  return const Distance().as(LengthUnit.Meter, a, b);
}

/// Shorten very long building names for in-polygon labels. We strip "The "
/// prefixes and clip past ~22 chars so the painter doesn't refuse to draw.
String _shortLabel(String name) {
  var s = name;
  if (s.startsWith('The ')) s = s.substring(4);
  if (s.length > 22) s = '${s.substring(0, 21)}…';
  return s;
}

/// A vendor is considered "signature" if it's flagged via keywords or has a
/// signature item - these are the ones we always show, even at low zoom.
bool _isSignatureVendor(Vendor v) {
  if (v.signatureItem != null && v.signatureItem!.isNotEmpty) return true;
  for (final k in v.keywords) {
    final lk = k.toLowerCase();
    if (lk == 'signature' || lk == 'iconic' || lk == 'must-try') return true;
  }
  return false;
}

/// Formatted "$lo – $hi" (or "$x" when flat) for a vendor's menu, or null
/// when no item has a price. Mirrors the helper used by
/// `vendor_detail_sheet.dart` so the crawl badge chips match the sheet.
String? priceRangeOf(List<MenuItem> items) {
  final priced = items.where((m) => m.priceCents != null).toList();
  if (priced.isEmpty) return null;
  priced.sort((a, b) => a.priceCents!.compareTo(b.priceCents!));
  final lo = priced.first.formattedPrice;
  final hi = priced.last.formattedPrice;
  return lo == hi ? lo : '$lo – $hi';
}

/// Per-vendor "expected spend" midpoint in cents: mean of (cheapest,
/// priciest) menu item. Vendors with no priced items contribute 0 and are
/// effectively skipped by the running-total chip.
int _vendorMidpointCents(Vendor v) {
  final priced = v.menu.where((m) => m.priceCents != null).toList();
  if (priced.isEmpty) return 0;
  priced.sort((a, b) => a.priceCents!.compareTo(b.priceCents!));
  final lo = priced.first.priceCents!;
  final hi = priced.last.priceCents!;
  return ((lo + hi) / 2).round();
}

/// Sum of consecutive haversine distances along [stops], in meters.
double _crawlTotalMeters(List<Vendor> stops) {
  if (stops.length < 2) return 0;
  var total = 0.0;
  for (var i = 1; i < stops.length; i++) {
    total += _haversine(stops[i - 1].location, stops[i].location);
  }
  return total;
}

// ─────────────────────────────────────────────────────────────────────────
// Focus chip - sticky top banner with walking ETA + clear button.
// ─────────────────────────────────────────────────────────────────────────

/// Walking pace. 1.34 m/s is median; we bump down to 1.1 m/s (~4 km/h) to
/// budget for crowds + intersections on the grounds.
const double _kFairWalkingMetersPerSecond = 1.1;

class _FocusChip extends StatelessWidget {
  const _FocusChip({
    required this.name,
    required this.target,
    required this.userPos,
    required this.onShowOnMap,
    required this.onClear,
  });

  final String name;
  final LatLng target;
  final LatLng? userPos;
  final VoidCallback onShowOnMap;
  final VoidCallback onClear;

  String _formatDistance(double m) {
    if (m < 100) return '${m.round()} m';
    if (m < 1000) return '${(m / 10).round() * 10} m';
    final mi = m / 1609.344;
    return mi >= 10 ? '${mi.toStringAsFixed(0)} mi' : '${mi.toStringAsFixed(1)} mi';
  }

  String _formatEta(double m) {
    final mins = (m / _kFairWalkingMetersPerSecond / 60).round();
    if (mins < 1) return '< 1 min walk';
    if (mins < 60) return '~$mins min walk';
    final h = mins ~/ 60;
    final r = mins % 60;
    return r == 0 ? '~$h hr walk' : '~${h}h ${r}m walk';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasPos = userPos != null;
    final dist = hasPos ? _haversine(userPos!, target) : null;
    final etaLine = hasPos
        ? '${_formatDistance(dist!)}  .  ${_formatEta(dist)}'
        : 'Tap a pin or share location for walking directions';
    return Material(
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(16),
      color: scheme.surface,
      child: InkWell(
        onTap: onShowOnMap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: FairColors.brand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  hasPos
                      ? Symbols.directions_walk_rounded
                      : Symbols.place_rounded,
                  color: FairColors.brand,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      etaLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Show on map',
                visualDensity: VisualDensity.compact,
                onPressed: onShowOnMap,
                icon: const Icon(
                  Symbols.center_focus_strong_rounded,
                  color: FairColors.brand,
                ),
              ),
              IconButton(
                tooltip: 'Clear focus',
                visualDensity: VisualDensity.compact,
                onPressed: onClear,
                icon: Icon(
                  Symbols.close_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Top-of-map summary for an active crawl: sums menu midpoints across all
/// stops, sums walking distance between consecutive stops, formats both
/// into a single pill. The trailing × posts back to the focus notifier so
/// the entire crawl tears down through the same path as a programmatic
/// clear (favourites flow, intent handling, etc.).
class _CrawlTotalChip extends StatelessWidget {
  const _CrawlTotalChip({required this.stops, required this.onClear});

  final List<Vendor> stops;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    var totalCents = 0;
    for (final v in stops) {
      totalCents += _vendorMidpointCents(v);
    }
    final dollars = totalCents / 100.0;
    final meters = _crawlTotalMeters(stops);
    final mins =
        (meters / _kFairWalkingMetersPerSecond / 60).round().clamp(0, 999);
    final minLabel = mins < 1 ? '< 1 min walk' : '~$mins min walk';
    final priceLabel = totalCents == 0
        ? '${stops.length} stops'
        : '\$${dollars.toStringAsFixed(2)}';

    return Semantics(
      label: 'Crawl total $priceLabel, $minLabel',
      child: Material(
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
        color: scheme.surface,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: FairColors.brand.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Symbols.route_rounded,
                  color: FairColors.brand,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        priceLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: FairColors.ink,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '.',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        minLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Clear crawl',
                visualDensity: VisualDensity.compact,
                onPressed: onClear,
                icon: Icon(
                  Symbols.close_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Quick-essentials FAB stack (bottom-LEFT).
//
// Three small inline-labeled pill FABs so a parent juggling kids can
// surface the nearest restroom / nursing room / first-aid station with a
// single tap. Sits on the opposite corner from the existing zoom/filter
// _ControlStack so the right-thumb cluster is untouched.
// ─────────────────────────────────────────────────────────────────────────

class _EssentialsFabStack extends StatelessWidget {
  const _EssentialsFabStack({
    required this.onRestroom,
    required this.onNursing,
    required this.onFirstAid,
  });

  final VoidCallback onRestroom;
  final VoidCallback onNursing;
  final VoidCallback onFirstAid;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _EssentialPillFab(
          icon: Symbols.wc_rounded,
          label: 'Restroom',
          tooltip: 'Find nearest restroom',
          onTap: onRestroom,
        ),
        const SizedBox(height: 8),
        _EssentialPillFab(
          icon: Symbols.child_care_rounded,
          label: 'Nursing',
          tooltip: 'Find nearest nursing room',
          onTap: onNursing,
        ),
        const SizedBox(height: 8),
        _EssentialPillFab(
          icon: Symbols.medical_services_rounded,
          label: 'First aid',
          tooltip: 'Find nearest first aid station',
          onTap: onFirstAid,
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Food-crawl planner - entrypoint + numbered map badge.
//
// The pill sits at bottom-center so it's reachable with a thumb without
// colliding with the right-side _ControlStack or the left-side
// _EssentialsFabStack. The badge is what the canvas paints on each stop
// of an active crawl - a brand-coloured circle with the stop number,
// tappable to promote that vendor to single-target focus.
// ─────────────────────────────────────────────────────────────────────────

class _PlanCrawlPill extends StatelessWidget {
  const _PlanCrawlPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: 'Plan a food crawl from your favorites',
      child: Tooltip(
        message: 'Plan a food crawl from your favorites',
        child: Material(
          color: FairColors.brand,
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Symbols.route_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Plan a crawl',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CrawlBadge extends StatelessWidget {
  const _CrawlBadge({
    required this.index,
    required this.vendor,
    required this.onTap,
  });

  final int index;
  final Vendor vendor;
  final VoidCallback onTap;

  /// Truncate vendor names so the label card never exceeds the marker
  /// width - ~14 chars keeps two-word names whole on typical handsets.
  String get _shortName {
    final n = vendor.name;
    if (n.length <= 14) return n;
    return '${n.substring(0, 13)}…';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final price = priceRangeOf(vendor.menu);
    final semanticsLabel = price == null
        ? 'Crawl stop $index: ${vendor.name}'
        : 'Crawl stop $index: ${vendor.name}, $price';
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Numbered circular halo - identical visual to the original
            // 28dp brand-coloured badge so the polyline still reads as
            // "stop 1, 2, 3, ..." at a glance.
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: FairColors.brand,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 4,
                    offset: const Offset(0, 1.5),
                  ),
                ],
              ),
              child: Text(
                '$index',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                ),
              ),
            ),
            const SizedBox(height: 3),
            // Vendor-name + price-chip card. Rounded white pill keeps the
            // label legible against either cream wash or OSM tiles. Price
            // chip uses brand-tinted background to match the rest of the
            // map's accent language.
            Container(
              padding: const EdgeInsets.fromLTRB(6, 3, 6, 3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.08),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      _shortName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: FairColors.ink,
                        height: 1.05,
                      ),
                    ),
                  ),
                  if (price != null) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: FairColors.brand.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        price,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: FairColors.brand,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Top-center pill that surfaces how many cash-only vendors are visible in
/// the current map viewport, with a tap-to-find-ATM shortcut and a dismiss
/// button. Shown only when at least one cash-only vendor is visible and the
/// user hasn't already dismissed it this session.
class _CashOnlyHeadsUpPill extends StatelessWidget {
  const _CashOnlyHeadsUpPill({
    required this.count,
    required this.onTap,
    required this.onDismiss,
  });

  final int count;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '$count cash-only vendor${count == 1 ? '' : 's'} nearby. '
          'Tap to find the nearest ATM.',
      child: Material(
        elevation: 4,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: FairColors.amber.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Symbols.attach_money_rounded,
                  size: 16,
                  color: FairColors.amber,
                ),
                const SizedBox(width: 6),
                // Two-part label: info text + tappable "Find ATM" CTA
                RichText(
                  text: TextSpan(
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    children: [
                      TextSpan(
                        text: '$count cash-only vendor${count == 1 ? '' : 's'} nearby  .  ',
                        style: TextStyle(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      TextSpan(
                        text: 'Find ATM →',
                        style: TextStyle(
                          color: FairColors.lakeBlue,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onDismiss,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Symbols.close_rounded,
                      size: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A short inline-labeled pill FAB. Brand-accented border + icon, white
/// fill, >=40dp tap height. Wraps Tooltip + Semantics for screen readers.
class _EssentialPillFab extends StatelessWidget {
  const _EssentialPillFab({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: theme.colorScheme.surface,
          elevation: 4,
          shadowColor: Colors.black.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: FairColors.brand.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: FairColors.brand.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: FairColors.brand, size: 16),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: FairColors.brand,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

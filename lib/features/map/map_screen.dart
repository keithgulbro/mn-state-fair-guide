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

import '../../core/constants/fair_constants.dart';
import '../../core/theme/fair_colors.dart';
import '../../data/models/building.dart';
import '../../data/models/vendor.dart';
import '../../data/repositories/fair_repository.dart';
import '../../services/location_service.dart';
import 'building_detail_sheet.dart';
import 'category_filter.dart';
import 'map_pin.dart';
import 'vendor_detail_sheet.dart';
import 'visible_venues_provider.dart';

/// The /map screen. A full-bleed OpenStreetMap canvas with the fair
/// rendered on top: polygons, building pins, vendor pins, you-are-here
/// dot, and an Apple-Maps-style cluster of floating controls.
///
/// Pass [initialFocusId] (a building or vendor ID from the URL's `?focus=`
/// query parameter) to fly to that item and open its detail sheet once the
/// fair data has loaded.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key, this.initialFocusId});

  /// Optional building or vendor ID to focus on after the map loads.
  /// Populated by the router when the URL is `/map?focus=<id>`.
  final String? initialFocusId;

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen>
    with TickerProviderStateMixin {
  late final MapController _controller;
  double _zoom = FairConstants.defaultZoom;
  AnimationController? _flyAnim;

  /// Single-venue "spotlight" mode. When non-null, the map hides the full sea
  /// of pins and shows ONLY this building/vendor (its footprint + marker) plus
  /// the user's location, so a "show on map" tap from a listing isn't lost in
  /// the clutter. Seeded from the URL's `?focus=` id; cleared by "Show full
  /// map" or by arriving at /map with no focus (e.g. the Map tab).
  String? _spotlightId;

  /// Whether we've already framed the camera for the current spotlight, and
  /// whether that framing included the user's location (so we re-fit once the
  /// async location arrives).
  bool _spotlightFramed = false;
  bool _spotlightFramedWithUser = false;

  /// Base map layer. Satellite imagery is the default — at a 322-acre
  /// fairgrounds, buildings, parking lots, and landmarks read far more
  /// clearly from overhead photography than from an abstract street map.
  bool _satellite = true;

  void _toggleBaseLayer() => setState(() => _satellite = !_satellite);

  @override
  void initState() {
    super.initState();
    _controller = MapController();
    _spotlightId = widget.initialFocusId;
  }

  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Re-navigating to /map (e.g. the Map tab) or to a new ?focus= target
    // updates the spotlight. A null focus exits spotlight back to the full map.
    if (widget.initialFocusId != oldWidget.initialFocusId) {
      setState(() {
        _spotlightId = widget.initialFocusId;
        _spotlightFramed = false;
        _spotlightFramedWithUser = false;
      });
    }
  }

  bool get _spotlight => _spotlightId != null;

  void _exitSpotlight() {
    setState(() {
      _spotlightId = null;
      _spotlightFramed = false;
      _spotlightFramedWithUser = false;
    });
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
      _showSnack('Couldn’t read your location right now.');
      return;
    }
    final inside = _isInsideFair(pos);
    _flyTo(pos, inside ? 17.5 : FairConstants.defaultZoom);
    if (!inside) {
      _showSnack('You’re outside the fairgrounds — centred on the fair.');
    }
  }

  /// Location of the current spotlight target (building first, then vendor).
  LatLng? _spotlightLocation(FairData data) {
    final id = _spotlightId;
    if (id == null) return null;
    return data.buildingById[id]?.location ?? data.vendorById[id]?.location;
  }

  /// Frame the camera on the spotlight target. If the user's location is known
  /// and inside the fair, fit BOTH so proximity is obvious; otherwise centre
  /// on the venue. Runs at most once per framing state (re-fits once the async
  /// location arrives).
  void _maybeFrameSpotlight(FairData data, LatLng? userPos) {
    if (!_spotlight) return;
    final target = _spotlightLocation(data);
    if (target == null) return;
    final haveUser = userPos != null && _isInsideFair(userPos);
    if (_spotlightFramed && (_spotlightFramedWithUser || !haveUser)) return;
    _spotlightFramed = true;
    _spotlightFramedWithUser = haveUser;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (haveUser) {
        _controller.fitCamera(
          CameraFit.coordinates(
            coordinates: [target, userPos],
            padding: const EdgeInsets.fromLTRB(72, 150, 72, 190),
            maxZoom: 18,
          ),
        );
      } else {
        _flyTo(target, 17.8);
      }
    });
  }

  String _walkLabel(double meters) {
    final mins = (meters / 1.3 / 60).round();
    if (mins <= 1) return 'about a 1 min walk away';
    return 'about a $mins min walk away';
  }

  void _flyTo(LatLng target, double zoom) {
    // Respect the OS "reduce motion" / disable-animations setting: jump
    // instantly instead of tweening so vestibular users aren't lurched.
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.move(target, zoom);
      return;
    }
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
  }

  void _showVendorSheet(Vendor v) {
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
        'This device doesn’t support location.',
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
    final data = fairAsync.asData?.value;

    // Perf: the raw position stream emits roughly every 3m. The full screen
    // (and the heavy _MapCanvas) must NOT rebuild on every emit, so the main
    // build watches ONLY whether the user dot should show — a boolean that
    // flips at most when the patron crosses the fairgrounds boundary. The
    // position-dependent chrome (banners, framing, walk-time) lives in a
    // narrowly-scoped Consumer below, and the buildings/vendors are filtered
    // by memoized providers so the canvas isn't recomputed per GPS tick.
    final showUserDot = ref.watch(
      currentPositionProvider.select((async) {
        final p = async.asData?.value;
        return p != null && _isInsideFair(p);
      }),
    );

    return Scaffold(
      body: Stack(
        children: [
          // Base map (always rendered so the screen never goes blank).
          _MapCanvas(
            controller: _controller,
            onMapEvent: _onMapEvent,
            zoom: _zoom,
            buildings: data?.buildings ?? const [],
            vendors: data?.vendors ?? const [],
            visibleCategories: filter,
            showUserDot: showUserDot,
            satellite: _satellite,
            spotlightId: _spotlightId,
            onBuildingTap: _showBuildingSheet,
            onVendorTap: _showVendorSheet,
          ),

          // Tile attribution — required by the OSM / Esri tile policies.
          _Attribution(satellite: _satellite),

          // Position-dependent chrome (spotlight framing + banners + walk
          // time). Scoped to its own Consumer so the ~3m GPS emits rebuild
          // only this overlay, never the map canvas underneath it.
          Consumer(
            builder: (context, ref, _) {
              final positionAsync = ref.watch(currentPositionProvider);
              final userPos = positionAsync.asData?.value;

              // In spotlight mode, frame the venue (+ the user, once known) so
              // the listing's "show on map" lands on exactly what was tapped.
              if (data != null) {
                _maybeFrameSpotlight(data, userPos);
              }

              // Resolve the spotlight banner's name + proximity.
              String? spotName;
              String? spotSubtitle;
              if (_spotlight && data != null) {
                final b = data.buildingById[_spotlightId!];
                final v = b == null ? data.vendorById[_spotlightId!] : null;
                spotName = b?.name ?? v?.name;
                final loc = b?.location ?? v?.location;
                if (loc != null && userPos != null && _isInsideFair(userPos)) {
                  spotSubtitle = _walkLabel(_haversine(userPos, loc));
                }
              }

              return Stack(
                children: [
                  // Spotlight banner: names the single venue we're showing and
                  // how far it is, with a way back to the full map.
                  if (_spotlight && spotName != null)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                          child: _SpotlightBanner(
                            name: spotName,
                            subtitle: spotSubtitle,
                            onExit: _exitSpotlight,
                          ),
                        ),
                      ),
                    ),

                  // Off-fair banner if the user has location but is far away
                  // (suppressed in spotlight, which owns the top banner).
                  if (!_spotlight && userPos != null && !_isInsideFair(userPos))
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                          child: _OffFairBanner(
                            distanceMeters:
                                _haversine(userPos, FairConstants.fairCenter),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),

          // Loading + error states overlay (centered).
          if (fairAsync.isLoading) const _LoadingShimmer(),
          if (fairAsync.hasError && !fairAsync.isLoading)
            _ErrorOverlay(
              onRetry: () => ref.invalidate(fairDataProvider),
            ),

          // Parent-friendly quick essentials (bottom-LEFT). One-tap "find
          // nearest restroom / nursing room / first aid" so harried parents
          // never have to scroll a list while juggling kids. Sits opposite
          // the right-side _ControlStack.
          Positioned(
            left: 12,
            bottom: 24,
            child: SafeArea(
              minimum: const EdgeInsets.only(bottom: 8),
              child: _EssentialsFabStack(
                onRestroom: () => _findNearestEssential(_EssentialKind.restroom),
                onNursing: () => _findNearestEssential(_EssentialKind.nursing),
                onFirstAid: () => _findNearestEssential(_EssentialKind.firstAid),
              ),
            ),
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
                onToggleBaseLayer: _toggleBaseLayer,
                satellite: _satellite,
                hasUserLocation: showUserDot,
                filterCount: filter.length,
                allCount: kMapCategories.length,
                theme: theme,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Once per spotlight, after the camera has framed the venue, auto-open its
  /// detail sheet so arriving via "show on map" surfaces the details without
  /// a second tap. Scheduled post-frame so we don't open a sheet mid-build.
  /// Find the nearest building matching one of the parent-essential kinds
  /// (restroom / nursing / first aid) and spotlight it, reusing the same
  /// focus + framing path a pin tap uses. References the user's location when
  /// known, else the fair centre. Shows a friendly snack if nothing matches.
  void _findNearestEssential(_EssentialKind kind) {
    final data = ref.read(fairDataProvider).asData?.value;
    final buildings = data?.buildings ?? const <Building>[];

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
    final userPos = ref.read(currentPositionProvider).asData?.value;
    final origin =
        (userPos != null && _isInsideFair(userPos)) ? userPos : FairConstants.fairCenter;
    candidates.sort((a, b) =>
        _haversine(origin, a.location).compareTo(_haversine(origin, b.location)));
    final nearest = candidates.first;
    setState(() {
      _spotlightId = nearest.id;
      _spotlightFramed = false;
      _spotlightFramedWithUser = false;
    });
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

class _MapCanvas extends ConsumerWidget {
  const _MapCanvas({
    required this.controller,
    required this.onMapEvent,
    required this.zoom,
    required this.buildings,
    required this.vendors,
    required this.visibleCategories,
    required this.showUserDot,
    required this.satellite,
    required this.spotlightId,
    required this.onBuildingTap,
    required this.onVendorTap,
  });

  final MapController controller;
  final ValueChanged<MapEvent> onMapEvent;
  final double zoom;
  final List<Building> buildings;
  final List<Vendor> vendors;
  final Set<String> visibleCategories;
  final bool showUserDot;
  final bool satellite;

  /// When non-null, render ONLY this building/vendor (plus its highlight and
  /// label) so a "show on map" from a listing isn't lost in the full set.
  final String? spotlightId;
  final ValueChanged<Building> onBuildingTap;
  final ValueChanged<Vendor> onVendorTap;

  /// Hand-tuned threshold for revealing per-polygon labels.
  static const double _labelZoomThreshold = 17.0;

  /// Vendors are dense — we only render every one at very high zoom.
  static const double _allVendorsZoomThreshold = 17.0;

  bool get _showLabels => zoom >= _labelZoomThreshold;
  bool get _showAllVendors => zoom >= _allVendorsZoomThreshold;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    final spot = spotlightId;
    // In spotlight mode the map collapses to a single venue (+ the user dot),
    // ignoring category filters and zoom thresholds so it's always visible.
    // Filtering is memoized in family providers keyed on (list, spotlight,
    // categories[, showAllVendors]) so we don't recompute it every rebuild
    // (camera moves, GPS emits). Categories are sorted into an immutable list
    // so the provider key compares by value.
    // Join into a value-stable String so the family key compares by value,
    // not list identity (see VisibleBuildingsArgs).
    final sortedCategories = (visibleCategories.toList()..sort()).join(',');
    final visibleBuildings = ref.watch(visibleBuildingsProvider((
      buildings: buildings,
      spotlightId: spot,
      visibleCategories: sortedCategories,
    )));
    final visibleVendors = ref.watch(visibleVendorsProvider((
      vendors: vendors,
      spotlightId: spot,
      visibleCategories: sortedCategories,
      showAllVendors: _showAllVendors,
    )));
    final showLabels = spot != null || _showLabels;
    final highlightPoints = spot == null
        ? const <LatLng>[]
        : [
            for (final b in visibleBuildings) b.location,
            for (final v in visibleVendors) v.location,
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
          // Satellite default: Esri "World Imagery" (z/y/x order). Falls back
          // to OpenStreetMap streets when the user toggles the base layer.
          urlTemplate: satellite
              ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
              : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.mnstatefair.app',
          maxNativeZoom: 19,
          retinaMode: true,
          tileProvider: NetworkTileProvider(),
        ),

        // Subtle cream wash so the OSM street map feels "fair-ified" instead
        // of generic. Skipped on satellite, where the imagery is the point.
        if (!satellite) _CreamWash(color: theme.colorScheme.surface),

        // Spotlight highlight halo beneath the single target pin.
        if (highlightPoints.isNotEmpty)
          CircleLayer(
            circles: [
              for (final p in highlightPoints)
                CircleMarker(
                  point: p,
                  radius: 30,
                  color: FairColors.barnRed.withValues(alpha: 0.16),
                  borderColor: FairColors.barnRed,
                  borderStrokeWidth: 2.5,
                ),
            ],
          ),

        // Building polygons.
        PolygonLayer(
          polygons: [
            for (final b in visibleBuildings)
              if (b.footprint.length >= 3)
                Polygon(
                  points: b.footprint,
                  color: _polygonFillFor(b),
                  borderColor: _polygonStrokeFor(b),
                  borderStrokeWidth: 1.6,
                  label: showLabels ? _shortLabel(b.name) : null,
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

        // Building pins.
        MarkerLayer(
          markers: [
            for (final b in visibleBuildings)
              Marker(
                point: b.location,
                width: 44,
                height: 44,
                alignment: Alignment.center,
                child: _BuildingMarker(
                  building: b,
                  onTap: () => onBuildingTap(b),
                ),
              ),
          ],
        ),

        // Vendor pins (subset).
        MarkerLayer(
          markers: [
            for (final v in visibleVendors)
              Marker(
                point: v.location,
                width: 34,
                height: 34,
                alignment: Alignment.center,
                child: _VendorMarker(
                  vendor: v,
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
      ],
    );
  }
}

class _BuildingMarker extends StatelessWidget {
  const _BuildingMarker({required this.building, required this.onTap});
  final Building building;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cat = categoryFor(building.category);
    return Semantics(
      button: true,
      label: '${building.name}, ${cat.label}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: MapPin(color: cat.color, icon: cat.icon),
        ),
      ),
    );
  }
}

class _VendorMarker extends StatelessWidget {
  const _VendorMarker({required this.vendor, required this.onTap});
  final Vendor vendor;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cat = categoryFor(vendor.category);
    return Semantics(
      button: true,
      label: '${vendor.name}, ${cat.label}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: MapPin(
            color: cat.color,
            icon: cat.icon,
            compact: true,
            emphasised: _isSignatureVendor(vendor),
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
    required this.onToggleBaseLayer,
    required this.satellite,
    required this.hasUserLocation,
    required this.filterCount,
    required this.allCount,
    required this.theme,
  });

  final VoidCallback onCenterOnMe;
  final VoidCallback onCenterOnFair;
  final VoidCallback onFilter;
  final VoidCallback onToggleBaseLayer;
  final bool satellite;
  final bool hasUserLocation;
  final int filterCount;
  final int allCount;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _CircleControl(
          icon: satellite ? Symbols.map_rounded : Symbols.satellite_alt_rounded,
          tooltip: satellite ? 'Switch to map view' : 'Switch to satellite view',
          onTap: onToggleBaseLayer,
          theme: theme,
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
                          color: FairColors.barnRed,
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
  const _Attribution({required this.satellite});

  final bool satellite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Each tile provider requires its own credit.
    final label = satellite
        ? 'Imagery © Esri, Maxar, Earthstar Geographics'
        : '© OpenStreetMap';
    final href = satellite
        ? 'https://www.esri.com/en-us/legal/terms/master-agreement'
        : 'https://www.openstreetmap.org/copyright';
    return Positioned(
      left: 8,
      bottom: 8,
      child: SafeArea(
        child: Semantics(
          button: true,
          label: 'View map attribution',
          child: Material(
          color: theme.colorScheme.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => launchUrl(
              Uri.parse(href),
              mode: LaunchMode.externalApplication,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              child: Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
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
                'You’re $pretty miles from the fairgrounds.',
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

/// Top banner shown in spotlight mode: names the single venue being shown
/// (and how far it is, if we know the user's location), with a clear way back
/// to the full map.
class _SpotlightBanner extends StatelessWidget {
  const _SpotlightBanner({
    required this.name,
    required this.subtitle,
    required this.onExit,
  });

  final String name;
  final String? subtitle;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surface.withValues(alpha: 0.96),
      borderRadius: BorderRadius.circular(14),
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        child: Row(
          children: [
            const Icon(Symbols.location_on_rounded,
                color: FairColors.barnRed, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    subtitle ?? 'Showing just this spot',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              button: true,
              label: 'Show the full map with everything',
              child: TextButton(
                onPressed: onExit,
                style: TextButton.styleFrom(
                  foregroundColor: scheme.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(0, 44),
                ),
                child: const Text('Full map'),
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
                'Couldn’t load the fair data.',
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
/// signature item — these are the ones we always show, even at low zoom.
bool _isSignatureVendor(Vendor v) {
  if (v.signatureItem != null && v.signatureItem!.isNotEmpty) return true;
  for (final k in v.keywords) {
    final lk = k.toLowerCase();
    if (lk == 'signature' || lk == 'iconic' || lk == 'must-try') return true;
  }
  return false;
}

// ─────────────────────────────────────────────────────────────────────────
// Quick-essentials FAB stack (bottom-LEFT).
//
// Three small inline-labeled pill FABs so a parent juggling kids can surface
// the nearest restroom / nursing room / first-aid station with a single tap.
// Sits on the opposite corner from the right-side _ControlStack so the
// right-thumb cluster is untouched.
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

/// A short inline-labeled pill FAB. Brand-accented border + icon, surface
/// fill, ≥44dp tap height (matching _CircleControl's Material/InkWell/
/// elevation/borderRadius styling). Wraps Tooltip + Semantics for screen
/// readers.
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
    // Theme-aware foreground: near-black in light mode, near-white in dark mode.
    // (Previously hardcoded to FairColors.brand, which is always near-black —
    // making the icon + text invisible on the near-black dark-mode surface,
    // i.e. the "black blob" pills.)
    final fg = theme.colorScheme.onSurface;
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: theme.colorScheme.surface,
          elevation: 4,
          shadowColor: Colors.black.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: fg.withValues(alpha: 0.22),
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
                      color: fg.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: fg, size: 16),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: fg,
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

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

  /// Guards against triggering the initial focus more than once.
  bool _didTriggerFocus = false;

  @override
  void initState() {
    super.initState();
    _controller = MapController();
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

  /// Called from [build] once [fairDataProvider] resolves, so that we can
  /// look up the [initialFocusId] in the loaded data and open the right sheet.
  void _tryInitialFocus(FairData data) {
    if (_didTriggerFocus) return;
    final id = widget.initialFocusId;
    if (id == null || id.isEmpty) {
      _didTriggerFocus = true;
      return;
    }
    _didTriggerFocus = true;
    // Defer until after the current build frame so the map controller and
    // the modal sheet infrastructure are fully wired up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusById(id, data);
    });
  }

  /// Look up [id] in the loaded fair data (buildings first, then vendors),
  /// fly to it, then open the appropriate detail sheet.
  void _focusById(String id, FairData data) {
    final building = data.buildingById[id];
    if (building != null) {
      _flyTo(building.location, 18.0);
      _showBuildingSheet(building);
      return;
    }
    final vendor = data.vendorById[id];
    if (vendor != null) {
      _flyTo(vendor.location, 18.5);
      _showVendorSheet(vendor);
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
    final positionAsync = ref.watch(currentPositionProvider);
    final userPos = positionAsync.asData?.value;

    // Once fair data loads, attempt the deep-link focus exactly once.
    if (fairAsync.hasValue && fairAsync.asData?.value != null) {
      _tryInitialFocus(fairAsync.asData!.value);
    }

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
            showUserDot: userPos != null && _isInsideFair(userPos),
            onBuildingTap: _showBuildingSheet,
            onVendorTap: _showVendorSheet,
          ),

          // OSM attribution — required by the OSM tile policy.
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
                hasUserLocation: userPos != null,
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
    required this.showUserDot,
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
  final ValueChanged<Building> onBuildingTap;
  final ValueChanged<Vendor> onVendorTap;

  /// Hand-tuned threshold for revealing per-polygon labels.
  static const double _labelZoomThreshold = 17.0;

  /// Vendors are dense — we only render every one at very high zoom.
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
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.mnstatefair.app',
          maxNativeZoom: 19,
          retinaMode: true,
          // Tinted overlay-friendly: leave alpha 1.0 so OSM remains crisp
          // and let our polygons sit on top.
          tileProvider: NetworkTileProvider(),
        ),

        // Subtle cream wash so the map feels "fair-ified" instead of
        // generic OSM. Sits between the tiles and our content.
        _CreamWash(color: theme.colorScheme.surface),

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
    required this.hasUserLocation,
    required this.filterCount,
    required this.allCount,
    required this.theme,
  });

  final VoidCallback onCenterOnMe;
  final VoidCallback onCenterOnFair;
  final VoidCallback onFilter;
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

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/building.dart';
import '../../data/models/vendor.dart';

/// Memoized map-canvas filtering.
///
/// The map canvas rebuilds frequently (every camera move, every ~3m GPS
/// emit). Re-running the building/vendor collection-for filters on each
/// rebuild is wasteful, so we hoist the filtering into family providers
/// that Riverpod caches on their argument records. Identical args (same
/// list identity, spotlight id, and category set) return the cached result.

/// Inputs that decide which buildings are drawn. [visibleCategories] is a
/// sorted, comma-joined **String** (not a List): Riverpod family keys compare
/// records field-by-field, and a List compares by identity — a fresh list
/// allocated each build would miss the cache every rebuild AND leak a new
/// family provider per identity. A value-equal String fixes both.
typedef VisibleBuildingsArgs = ({
  List<Building> buildings,
  String? spotlightId,
  String visibleCategories,
});

/// Inputs that decide which vendors are drawn. See [VisibleBuildingsArgs] for
/// why [visibleCategories] is a String rather than a List.
typedef VisibleVendorsArgs = ({
  List<Vendor> vendors,
  String? spotlightId,
  String visibleCategories,
  bool showAllVendors,
});

/// Buildings to render on the map canvas. In spotlight mode this collapses
/// to the single focused building (ignoring category filters); otherwise it
/// returns buildings whose category is currently visible.
final visibleBuildingsProvider =
    Provider.family<List<Building>, VisibleBuildingsArgs>((ref, args) {
  final spot = args.spotlightId;
  if (spot != null) {
    return [for (final b in args.buildings) if (b.id == spot) b];
  }
  final cats = _splitCategories(args.visibleCategories);
  return [for (final b in args.buildings) if (cats.contains(b.category)) b];
});

/// Splits the comma-joined category key back into a lookup set. An empty
/// string yields the empty set (nothing visible), not {''}.
Set<String> _splitCategories(String joined) =>
    joined.isEmpty ? const {} : joined.split(',').toSet();

/// Vendors to render on the map canvas. In spotlight mode this collapses to
/// the single focused vendor; otherwise it returns category-visible vendors,
/// trimmed to signature vendors unless [showAllVendors] is set (high zoom).
final visibleVendorsProvider =
    Provider.family<List<Vendor>, VisibleVendorsArgs>((ref, args) {
  final spot = args.spotlightId;
  if (spot != null) {
    return [for (final v in args.vendors) if (v.id == spot) v];
  }
  final cats = _splitCategories(args.visibleCategories);
  return [
    for (final v in args.vendors)
      if (cats.contains(v.category) &&
          (args.showAllVendors || isSignatureVendor(v)))
        v,
  ];
});

/// A vendor is "signature" if it's flagged via keywords or has a signature
/// item — these are always shown, even at low zoom. (Mirrors the private
/// helper in map_screen.dart; exposed here so the provider can use it.)
bool isSignatureVendor(Vendor v) {
  if (v.signatureItem != null && v.signatureItem!.isNotEmpty) return true;
  for (final k in v.keywords) {
    final lk = k.toLowerCase();
    if (lk == 'signature' || lk == 'iconic' || lk == 'must-try') return true;
  }
  return false;
}

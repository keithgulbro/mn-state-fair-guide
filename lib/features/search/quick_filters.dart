import 'package:flutter/foundation.dart';

import 'search_index.dart';

/// A pre-canned "what am I in the mood for?" suggestion. Each filter
/// expands into a query string (run against the index) plus an optional
/// restriction on which kinds of hits to show.
///
/// We keep these intentionally chatty / human — "On a stick" / "Sweet" /
/// "Beer + drinks" — so first-time fairgoers can browse without
/// knowing exactly what to type.
///
/// A few chips need to "or" together kinds of matches that the search
/// index can't easily express in one fuzzy query (e.g. "Rides" needs
/// every building tagged `ride` plus every food/drink vendor parked at
/// the Midway or Kidway; "New in 2026" needs the official new-foods
/// plus any menu item carrying a `new_2025`/`new_2026` tag while the
/// official 2026 list is still empty). For those, [buildingCategoryAny],
/// [vendorCategoryAny], [vendorNearestBuildingAny], and
/// [menuItemTagAny] are scanned directly over the loaded data by
/// `directory_screen.dart` and merged into the index results.
@immutable
class QuickFilter {
  const QuickFilter({
    required this.id,
    required this.label,
    required this.emoji,
    required this.query,
    this.kinds,
    this.buildingCategoryAny,
    this.vendorCategoryAny,
    this.vendorNearestBuildingAny,
    this.menuItemTagAny,
  });

  /// Stable identifier (used as the chip key + tracking).
  final String id;

  /// Human label shown on the chip.
  final String label;

  /// Emoji that prefixes the label (decorative, never the only signifier).
  final String emoji;

  /// The query string this chip expands into. Sent to [SearchIndex.search].
  final String query;

  /// Optional kind restriction — e.g. "Free events" only wants events,
  /// not food vendors that happen to be free of charge.
  final Set<SearchHitKind>? kinds;

  /// Buildings whose `category` is in this set are unconditionally
  /// included in the result list (used by the Rides chip to surface every
  /// `ride`-category building regardless of fuzzy text scoring).
  final Set<String>? buildingCategoryAny;

  /// Vendors whose `category` is in this set are unconditionally included.
  final Set<String>? vendorCategoryAny;

  /// Vendors whose `nearestBuildingId` is in this set are unconditionally
  /// included — lets the Rides chip pull food/drink vendors that live
  /// inside the Midway / Kidway zones even though the vendor's own
  /// category is "food".
  final Set<String>? vendorNearestBuildingAny;

  /// Menu items whose `tags` contain any of these strings are
  /// unconditionally included — lets "New in 2026" fall back to the
  /// `new_2025`/`new_2026` tagged menu items while the official 2026
  /// new-foods list is still empty.
  final Set<String>? menuItemTagAny;

  String get labelWithEmoji => '$emoji  $label';

  /// True iff this chip wants the directory to scan the raw data set
  /// (buildings / vendors / menu items) in addition to the fuzzy index.
  bool get usesAuxiliaryScan =>
      buildingCategoryAny != null ||
      vendorCategoryAny != null ||
      vendorNearestBuildingAny != null ||
      menuItemTagAny != null;
}

/// The canonical filter row shown above the results list. Order is the
/// order they appear in the UI — most-tapped first.
const List<QuickFilter> kQuickFilters = [
  QuickFilter(
    id: 'on-a-stick',
    label: 'On a stick',
    emoji: '🍢',
    query: 'on a stick',
  ),
  QuickFilter(
    id: 'sweet',
    label: 'Sweet',
    emoji: '🍪',
    query: 'sweet dessert cookies ice cream',
  ),
  QuickFilter(
    id: 'cheese-curds',
    label: 'Cheese curds',
    emoji: '🧀',
    query: 'cheese curds',
  ),
  QuickFilter(
    id: 'new-2026',
    label: 'New in 2026',
    emoji: '✨',
    // The official 2026 new-foods file is still empty (see
    // assets/data/new_foods_2026.json — "NOT_YET_PUBLISHED"). Until it
    // ships, broaden the chip to also surface every menu item the
    // scraper has marked `new_2025` or `new_2026`, so the chip never
    // returns an empty page mid-summer.
    query: 'new',
    kinds: {SearchHitKind.newFood, SearchHitKind.menuItem},
    menuItemTagAny: {'new_2025', 'new_2026'},
  ),
  QuickFilter(
    id: 'mini-donuts',
    label: 'Mini donuts',
    emoji: '🍩',
    query: 'mini donuts',
  ),
  QuickFilter(
    id: 'rides',
    label: 'Rides',
    emoji: '🎡',
    // Surface every `ride`-category building (Mighty Midway, Kidway,
    // Ye Old Mill, Giant Slide, etc) plus every food/drink vendor
    // whose nearest building is the Midway or Kidway, so one tap
    // returns the whole Midway-and-Kidway zone in a single list.
    query: 'rides midway kidway carnival',
    kinds: {SearchHitKind.building, SearchHitKind.vendor},
    buildingCategoryAny: {'ride', 'midway', 'kidway'},
    vendorCategoryAny: {'midway', 'kidway'},
    vendorNearestBuildingAny: {'mighty-midway', 'kidway'},
  ),
  QuickFilter(
    id: 'vegetarian',
    label: 'Vegetarian',
    emoji: '🥗',
    query: 'vegetarian veggie',
  ),
  QuickFilter(
    id: 'gluten-free',
    label: 'Gluten free',
    emoji: '🌾',
    query: 'gluten free',
  ),
  QuickFilter(
    id: 'free-events',
    label: 'Free events',
    emoji: '🎟️',
    query: 'free',
    kinds: {SearchHitKind.event},
  ),
  QuickFilter(
    id: 'concerts-tonight',
    label: 'Concerts tonight',
    emoji: '🎤',
    query: 'concert grandstand',
    kinds: {SearchHitKind.event},
  ),
  QuickFilter(
    id: 'animals',
    label: 'Animals',
    emoji: '🐄',
    query: 'animals livestock barn cattle sheep horse',
  ),
  QuickFilter(
    id: 'kids',
    label: 'Kids',
    emoji: '🧒',
    query: 'kids family children',
  ),
  QuickFilter(
    id: 'drinks',
    label: 'Beer + drinks',
    emoji: '🍺',
    query: 'beer drinks bar wine',
  ),
  QuickFilter(
    id: 'restrooms',
    label: 'Restrooms',
    emoji: '🚻',
    query: 'restroom',
    kinds: {SearchHitKind.building},
  ),
];

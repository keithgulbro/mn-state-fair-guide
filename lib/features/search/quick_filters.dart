import 'package:flutter/foundation.dart';

import 'search_index.dart';

/// A pre-canned "what am I in the mood for?" suggestion. Each filter
/// expands into a query string (run against the index) plus an optional
/// restriction on which kinds of hits to show.
///
/// We keep these intentionally chatty / human — "On a stick" / "Sweet" /
/// "Beer + drinks" — so first-time fairgoers can browse without
/// knowing exactly what to type.
@immutable
class QuickFilter {
  const QuickFilter({
    required this.id,
    required this.label,
    required this.emoji,
    required this.query,
    this.kinds,
    this.buildingCategoryAny,
    this.menuItemTagAny,
    this.vendorCategoryAny,
    this.vendorNearestBuildingAny,
    this.vendorSubcategoryAny,
    this.vendorCashOnly,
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

  /// Optional post-filter: only show building hits whose category is in
  /// this set. Applied after the fuzzy search, so the query still drives
  /// ranking and the category narrows the result set.
  final Set<String>? buildingCategoryAny;

  /// Optional post-filter: only show menu-item hits that carry at least
  /// one of these tags. Useful for dietary/lifestyle filters ("new_2025",
  /// "gluten_free", etc.) that are encoded as tags rather than free text.
  final Set<String>? menuItemTagAny;

  /// Optional post-filter: vendor category restriction.
  final Set<String>? vendorCategoryAny;

  /// Optional post-filter: vendor nearest-building restriction.
  final Set<String>? vendorNearestBuildingAny;

  /// Optional post-filter: vendor subcategory restriction.
  final Set<String>? vendorSubcategoryAny;

  /// Optional post-filter: cash-only vendors only.
  final bool? vendorCashOnly;

  bool get usesAuxiliaryScan =>
      buildingCategoryAny != null ||
      menuItemTagAny != null ||
      vendorCategoryAny != null ||
      vendorNearestBuildingAny != null ||
      vendorSubcategoryAny != null ||
      vendorCashOnly != null;

  String get labelWithEmoji => '$emoji  $label';
}

/// The canonical filter row shown above the results list. Order is the
/// order they appear in the UI — most-tapped first.
const List<QuickFilter> kQuickFilters = [
  QuickFilter(
    id: 'my-saved',
    label: 'My saved',
    emoji: '⭐',
    query: '',
    kinds: null,
  ),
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
    // Year-agnostic label: the data falls back to the prior year's new-foods
    // list until the current year's publishes, so a hardcoded "2026" would
    // mislabel 2025 items. Keep the id stable for any persisted references.
    id: 'new-2026',
    label: 'New foods',
    emoji: '✨',
    query: 'new',
    kinds: {SearchHitKind.newFood},
  ),
  QuickFilter(
    id: 'mini-donuts',
    label: 'Mini donuts',
    emoji: '🍩',
    query: 'mini donuts',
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
    label: 'Livestock',
    emoji: '🐄',
    query: 'cattle barn livestock horse swine sheep llama alpaca poultry',
    kinds: {SearchHitKind.building, SearchHitKind.event},
    buildingCategoryAny: {'livestock'},
  ),
  QuickFilter(
    id: 'kids',
    label: 'Kids',
    emoji: '🧒',
    query: 'kids family children',
  ),
  QuickFilter(
    id: '4h',
    label: '4-H',
    emoji: '🏆',
    query: '4-H livestock cattle swine sheep llama purple ribbon youth',
    kinds: {SearchHitKind.building, SearchHitKind.event},
    buildingCategoryAny: {'livestock', 'exhibit'},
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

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

  String get labelWithEmoji => '$emoji  $label';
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

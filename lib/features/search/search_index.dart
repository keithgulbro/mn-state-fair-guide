import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fuzzywuzzy/fuzzywuzzy.dart' as fw;

import '../../data/models/building.dart';
import '../../data/models/event.dart';
import '../../data/models/vendor.dart';
import '../../data/repositories/fair_repository.dart';

/// What kind of thing a [SearchHit] represents. Used by the UI to pick the
/// right icon, route, and color.
enum SearchHitKind {
  building,
  vendor,
  event,
  newFood,
  menuItem,
}

/// A single result returned by [SearchIndex.search]. Tries to be self-describing
/// so the UI doesn't have to peek at the payload.
class SearchHit {
  const SearchHit({
    required this.id,
    required this.kind,
    required this.title,
    required this.payload,
    required this.score,
    this.subtitle,
    this.categoryKey,
    this.vendorId,
  });

  /// Stable identifier — for menu items this is `<vendorId>:<menuItem>`.
  final String id;
  final SearchHitKind kind;
  final String title;
  final String? subtitle;

  /// Category key from [FairColors.category] for tinting chips/icons.
  final String? categoryKey;

  /// 0..100 ish — higher is better.
  final double score;

  /// The underlying domain object: Building / Vendor / FairEvent / NewFood /
  /// MenuItem.
  final Object payload;

  /// Convenience: for menuItem hits, the parent vendor id.
  final String? vendorId;

  SearchHit copyWith({double? score}) => SearchHit(
        id: id,
        kind: kind,
        title: title,
        subtitle: subtitle,
        categoryKey: categoryKey,
        score: score ?? this.score,
        payload: payload,
        vendorId: vendorId,
      );
}

/// Internal record: the (haystack, hit-factory) pair the index walks.
class _IndexedDoc {
  _IndexedDoc({
    required this.id,
    required this.kind,
    required this.haystack,
    required this.tokens,
    required this.title,
    required this.subtitle,
    required this.categoryKey,
    required this.payload,
    required this.vendorId,
    required this.dedupKey,
    this.isSignature = false,
  });

  final String id;
  final SearchHitKind kind;
  final String haystack;
  final Set<String> tokens;
  final String title;
  final String? subtitle;
  final String? categoryKey;
  final Object payload;
  final String? vendorId;

  /// Used to cap how many of a "family" (e.g. one vendor's menu items)
  /// can appear in the top-N.
  final String dedupKey;

  /// Boost flag: matches against a vendor's signature item get extra love.
  final bool isSignature;
}

/// A unified fuzzy search index over the full bundled fair dataset.
///
/// Score blend:
///   * `partialRatio` — catches typos and partial substrings
///     ("oreo" hits "deep fried oreos").
///   * `tokenSetRatio` — order- and stopword-insensitive
///     ("sweet cookies martha" hits "Sweet Martha's Cookies").
///
/// On top of fuzzy we layer:
///   * Strict AND filtering on query tokens — every whitespace-separated
///     token must appear (as a fuzzy partial of >=80) in the haystack. This
///     stops "sweet cookies" from returning random "sweet potato" stalls.
///   * Exact-word boosts (+15) for title-word matches.
///   * Signature-item boosts (+8) so famous menu items rise above filler.
///   * Family dedupe so we never return five rows from the same vendor in
///     the top 10.
class SearchIndex {
  SearchIndex._(this._docs);

  /// Build an index over the loaded fair data. O(N) on the data set; cheap
  /// enough to recompute when data changes.
  factory SearchIndex.build(FairData data) {
    final docs = <_IndexedDoc>[];

    for (final b in data.buildings) {
      // Fold in the animal types + breeds housed in this barn so a search for
      // "alpaca", "duck", or "holstein" surfaces the right building (which
      // opens to the "Animals here" panels).
      final livestockTerms = (data.livestockByBuildingId[b.id] ?? const [])
          .expand((e) => [
                e.animalType,
                e.id.replaceAll('-', ' '), // e.g. "ducks geese"
                e.description,
                ...e.breeds,
              ])
          .join(' ')
          .toLowerCase();
      final hay = livestockTerms.isEmpty
          ? b.searchHaystack
          : '${b.searchHaystack} $livestockTerms';
      docs.add(_IndexedDoc(
        id: 'building:${b.id}',
        kind: SearchHitKind.building,
        haystack: hay,
        tokens: _tokenize(hay),
        title: b.name,
        subtitle: _buildingSubtitle(b),
        categoryKey: b.category,
        payload: b,
        vendorId: null,
        dedupKey: 'building:${b.id}',
      ));
    }

    for (final v in data.vendors) {
      docs.add(_IndexedDoc(
        id: 'vendor:${v.id}',
        kind: SearchHitKind.vendor,
        haystack: v.searchHaystack,
        tokens: _tokenize(v.searchHaystack),
        title: v.name,
        subtitle: _vendorSubtitle(v),
        categoryKey: _vendorCategoryKey(v),
        payload: v,
        vendorId: v.id,
        dedupKey: 'vendor:${v.franchiseId ?? v.id}',
      ));

      // Each menu item is also its own hit, but shares the vendor's
      // dedupKey so we don't flood the top results with one vendor's menu.
      for (final m in v.menu) {
        final mHay = [
          m.name,
          m.description ?? '',
          ...m.tags,
          v.name,
          v.signatureItem ?? '',
        ].join(' ').toLowerCase();
        docs.add(_IndexedDoc(
          id: 'menu:${v.id}:${_slug(m.name)}',
          kind: SearchHitKind.menuItem,
          haystack: mHay,
          tokens: _tokenize(mHay),
          title: m.name,
          subtitle: 'at ${v.name}'
              '${v.locationDescription.isNotEmpty ? ' — ${v.locationDescription}' : ''}',
          categoryKey: _vendorCategoryKey(v),
          payload: m,
          vendorId: v.id,
          dedupKey: 'vendor:${v.franchiseId ?? v.id}',
          isSignature: m.isSignature ||
              (v.signatureItem != null &&
                  v.signatureItem!.toLowerCase() == m.name.toLowerCase()),
        ));
      }
    }

    for (final e in data.events) {
      final hay = [
        e.name,
        e.category,
        e.description,
        e.locationDescription ?? '',
        ...e.tags,
        if (e.ticketed) 'ticketed paid' else 'free',
      ].join(' ').toLowerCase();
      docs.add(_IndexedDoc(
        id: 'event:${e.id}',
        kind: SearchHitKind.event,
        haystack: hay,
        tokens: _tokenize(hay),
        title: e.name,
        subtitle: _eventSubtitle(e, data),
        categoryKey: _eventCategoryKey(e),
        payload: e,
        vendorId: null,
        dedupKey: 'event:${e.id}',
      ));
    }

    for (final nf in data.newFoods) {
      final vendor = data.vendorById[nf.vendorId];
      final hay = [
        nf.name,
        nf.description,
        ...nf.tags,
        vendor?.name ?? '',
        'new ${nf.year}',
      ].join(' ').toLowerCase();
      docs.add(_IndexedDoc(
        id: 'newfood:${nf.id}',
        kind: SearchHitKind.newFood,
        haystack: hay,
        tokens: _tokenize(hay),
        title: nf.name,
        subtitle: vendor != null
            ? 'New for ${nf.year} — ${vendor.name}'
            : 'New for ${nf.year}',
        categoryKey: 'sweet',
        payload: nf,
        vendorId: nf.vendorId,
        dedupKey: 'newfood:${nf.vendorId}',
      ));
    }

    return SearchIndex._(docs);
  }

  final List<_IndexedDoc> _docs;

  /// Number of indexed documents (buildings + vendors + menu items +
  /// events + new foods). Useful for diagnostics.
  int get size => _docs.length;

  /// Search the index. Returns hits sorted by score descending. Empty
  /// query → empty list (the directory screen handles "no query" UI).
  ///
  /// * [limit] is the *post-dedupe* cap.
  /// * [kinds] if non-null restricts to those hit kinds (used by quick
  ///   filters).
  List<SearchHit> search(
    String query, {
    int limit = 40,
    Set<SearchHitKind>? kinds,
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final tokens = q
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    if (tokens.isEmpty) return const [];

    final hits = <SearchHit>[];
    for (final doc in _docs) {
      if (kinds != null && !kinds.contains(doc.kind)) continue;
      final score = _scoreDoc(doc, q, tokens);
      if (score <= 0) continue;
      hits.add(SearchHit(
        id: doc.id,
        kind: doc.kind,
        title: doc.title,
        subtitle: doc.subtitle,
        categoryKey: doc.categoryKey,
        score: score,
        payload: doc.payload,
        vendorId: doc.vendorId,
      ));
    }

    hits.sort((a, b) => b.score.compareTo(a.score));

    // Dedupe so e.g. one vendor's 8 menu items don't dominate the top.
    // Allow up to 2 per family before we start collapsing.
    final dedupCount = <String, int>{};
    final out = <SearchHit>[];
    for (final h in hits) {
      // Reconstruct the dedupKey from id/vendorId — for menu items and
      // vendors, the family key is the vendor (or franchise) id.
      final key = _dedupKeyFor(h);
      final c = dedupCount[key] ?? 0;
      if (c >= 2) continue;
      dedupCount[key] = c + 1;
      out.add(h);
      if (out.length >= limit) break;
    }
    return out;
  }

  // --- scoring -----------------------------------------------------------

  double _scoreDoc(_IndexedDoc doc, String q, List<String> tokens) {
    // Token coverage: how many query tokens hit the haystack (literal
    // substring or fuzzy partial >=80). Short queries (1-2 tokens) must match
    // every token — this keeps "sweet cookies" from matching "sweet potato".
    // Longer, exploratory queries ("livestock barn animals") only need a
    // majority, so a "Cattle Barn" that matches 2 of 3 still surfaces instead
    // of the search collapsing to a single all-token hit.
    var hits = 0;
    for (final t in tokens) {
      if (doc.haystack.contains(t) || fw.partialRatio(t, doc.haystack) >= 80) {
        hits++;
      }
    }
    if (tokens.isNotEmpty) {
      final required =
          tokens.length <= 2 ? tokens.length : (tokens.length * 0.6).ceil();
      if (hits < required) return 0;
    }

    // Base blend of partial + token-set ratios over the whole query.
    final partial = fw.partialRatio(q, doc.haystack).toDouble();
    final tokenSet = fw.tokenSetRatio(q, doc.haystack).toDouble();
    var score = (partial * 0.55) + (tokenSet * 0.45);

    // Reward broader token coverage so full-coverage docs still rank first.
    score += hits * 4;

    // Title-word boost: each query token that appears literally in the
    // title gets a +5 (capped at +20).
    final titleLower = doc.title.toLowerCase();
    var titleHits = 0;
    for (final t in tokens) {
      if (titleLower.contains(t)) titleHits++;
    }
    score += (titleHits * 5).clamp(0, 20);

    // Exact whole-title match → big boost.
    if (titleLower == q) score += 20;

    // Signature menu items rise above filler menu items.
    if (doc.isSignature) score += 8;

    // Buildings get a tiny edge over menu items when both match equally
    // — buildings are usually what people are looking for ("Food
    // Building" beats a vendor's "food" tag).
    if (doc.kind == SearchHitKind.building) score += 2;

    return score;
  }

  String _dedupKeyFor(SearchHit h) {
    switch (h.kind) {
      case SearchHitKind.menuItem:
      case SearchHitKind.vendor:
        // group all hits from the same vendor/franchise together.
        return 'v:${h.vendorId ?? h.id}';
      case SearchHitKind.newFood:
        return 'nf:${h.vendorId ?? h.id}';
      case SearchHitKind.building:
      case SearchHitKind.event:
        return h.id;
    }
  }

  // --- helpers -----------------------------------------------------------

  static Set<String> _tokenize(String s) =>
      s.toLowerCase().split(RegExp(r'[^a-z0-9]+')).where((t) => t.isNotEmpty).toSet();

  static String _slug(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');

  static String _buildingSubtitle(Building b) {
    final cat = _humanCategory(b.category);
    if (b.description.isEmpty) return cat;
    final firstSentence = b.description.split(RegExp(r'(?<=\.)\s')).first;
    return '$cat — $firstSentence';
  }

  static String _vendorSubtitle(Vendor v) {
    final parts = <String>[];
    if (v.signatureItem != null && v.signatureItem!.isNotEmpty) {
      parts.add('Try the ${v.signatureItem}');
    }
    if (v.locationDescription.isNotEmpty) parts.add(v.locationDescription);
    return parts.join(' • ');
  }

  static String _eventSubtitle(FairEvent e, FairData data) {
    final when = _formatEventWhen(e.start);
    final where = e.buildingId != null
        ? (data.buildingById[e.buildingId!]?.name ??
            e.locationDescription ??
            '')
        : (e.locationDescription ?? '');
    final pieces = [
      when,
      if (where.isNotEmpty) where,
      if (e.ticketed) 'Ticketed' else 'Free',
    ];
    return pieces.where((p) => p.isNotEmpty).join(' • ');
  }

  static String _formatEventWhen(DateTime d) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour12 = d.hour == 0 ? 12 : (d.hour > 12 ? d.hour - 12 : d.hour);
    final ampm = d.hour >= 12 ? 'PM' : 'AM';
    final m = d.minute.toString().padLeft(2, '0');
    return '${months[d.month]} ${d.day} • $hour12:$m $ampm';
  }

  static String _vendorCategoryKey(Vendor v) {
    if (v.category == 'food') {
      if (v.subcategory.contains('sweet') || v.subcategory.contains('donut')) {
        return 'sweet';
      }
      return 'food';
    }
    if (v.category == 'drink') return 'drink';
    if (v.category == 'merch') return 'shopping';
    return v.category;
  }

  static String _eventCategoryKey(FairEvent e) {
    switch (e.category) {
      case 'concert':
        return 'concert';
      case 'livestock':
      case 'judging':
        return 'livestock';
      case 'agriculture':
        return 'agriculture';
      case 'kids':
        return 'kidway';
      case 'food':
        return 'food';
      case 'parade':
      case 'demo':
      case 'competition':
      case 'special_day':
      case 'special_event':
      case 'exhibit':
        return 'entertainment';
      default:
        return 'entertainment';
    }
  }

  static String _humanCategory(String key) {
    switch (key) {
      case 'food':
        return 'Food';
      case 'livestock':
        return 'Livestock';
      case 'agriculture':
        return 'Agriculture';
      case 'exhibit':
        return 'Exhibit';
      case 'entertainment':
        return 'Entertainment';
      case 'shopping':
        return 'Shopping';
      case 'info':
        return 'Info';
      case 'restroom':
        return 'Restroom';
      case 'firstaid':
        return 'First aid';
      case 'atm':
        return 'ATM';
      case 'gate':
        return 'Gate';
      case 'parking':
        return 'Parking';
      case 'transit':
        return 'Transit';
      case 'midway':
        return 'Midway';
      case 'kidway':
        return 'Kidway';
      case 'concert':
        return 'Concert';
      case 'ride':
        return 'Ride';
      case 'stage':
        return 'Stage';
      case 'landmark':
        return 'Landmark';
      case 'service':
        return 'Service';
      default:
        return key.isEmpty
            ? ''
            : key[0].toUpperCase() + key.substring(1);
    }
  }
}

/// Riverpod provider that rebuilds the index whenever fair data resolves
/// (or reloads). Returns `null` while data is still loading.
final searchIndexProvider = Provider<SearchIndex?>((ref) {
  final d = ref.watch(fairDataProvider).valueOrNull;
  return d == null ? null : SearchIndex.build(d);
});

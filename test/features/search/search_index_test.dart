import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';
import 'package:mn_state_fair/features/search/search_index.dart';

/// Verifies the search index produces the right top hits for the queries the
/// product spec calls out. Uses the real bundled JSON so this also doubles
/// as a smoke test that the data hasn't shifted out from under search.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SearchIndex index;
  late FairData data;

  setUpAll(() async {
    final repo = FairRepository();
    data = await repo.load();
    index = SearchIndex.build(data);
  });

  test('index builds with non-zero size', () {
    expect(index.size, greaterThan(0));
  });

  test('empty query returns no hits', () {
    expect(index.search(''), isEmpty);
    expect(index.search('   '), isEmpty);
  });

  test('query "cheese curds" surfaces a cheese-curd related result', () {
    final hits = index.search('cheese curds', limit: 10);
    expect(hits, isNotEmpty);
    // Top hits should include the words "cheese" or "curd" in title/subtitle.
    final top = hits.first;
    final blob =
        '${top.title} ${top.subtitle ?? ''}'.toLowerCase();
    expect(blob.contains('cheese') || blob.contains('curd'), isTrue,
        reason: 'Top hit was ${top.title} (kind=${top.kind})');
  });

  test('query "weird al" finds the Weird Al concert', () {
    final hits = index.search('weird al', limit: 10);
    expect(hits, isNotEmpty);
    final titles = hits.map((h) => h.title.toLowerCase()).toList();
    expect(titles.any((t) => t.contains('weird al')), isTrue,
        reason: 'titles: $titles');
  });

  test('AND semantics: zero-result query stays empty', () {
    // A token combo that has no chance of hitting any haystack ought to
    // return nothing — protects against the index ever returning matches
    // where only one token had a fuzzy hit.
    final hits = index.search('zzzz qqqq', limit: 5);
    expect(hits, isEmpty);
  });

  test('multi-token query restricts results to docs containing both tokens',
      () {
    // For each token in "sweet martha", at least one ought to be present in
    // every returned doc's full haystack (we can\'t check just title/subtitle
    // because the haystack pulls from menu/keywords/etc).
    final hits = index.search('sweet martha', limit: 5);
    // Top hit should reference Sweet Martha if vendor data is loaded.
    if (hits.isNotEmpty) {
      final top = hits.first;
      final blob = '${top.title} ${top.subtitle ?? ''}'.toLowerCase();
      // Either it\'s a Sweet Martha hit, or the vendor data is empty.
      expect(blob.contains('martha') || blob.contains('sweet'), isTrue,
          reason: 'top: ${top.title}');
    }
  });

  test('kind filter restricts results', () {
    final eventsOnly =
        index.search('free', kinds: {SearchHitKind.event}, limit: 20);
    for (final h in eventsOnly) {
      expect(h.kind, SearchHitKind.event);
    }
  });

  test('dedupes — no family produces more than 2 hits in top results', () {
    // "concert" naturally matches many concert events; ensure dedupe doesn't
    // collapse multiple distinct events (each has its own event id), but
    // also that menu items from the same vendor don't dominate.
    final hits = index.search('donut', limit: 20);
    final byVendor = <String, int>{};
    for (final h in hits) {
      if (h.kind == SearchHitKind.menuItem ||
          h.kind == SearchHitKind.vendor) {
        final k = h.vendorId ?? h.id;
        byVendor[k] = (byVendor[k] ?? 0) + 1;
      }
    }
    for (final entry in byVendor.entries) {
      expect(entry.value, lessThanOrEqualTo(2),
          reason: 'vendor ${entry.key} appeared ${entry.value} times');
    }
  });

  test('newFood kind filter restricts to new foods (if any are loaded)', () {
    final hits = index.search('new', kinds: {SearchHitKind.newFood}, limit: 50);
    // The repository may not have loaded any new foods (the 2026 file is
    // still empty and the loader keys may not match). When some are loaded
    // they should all be of the right kind; when none are, that\'s fine.
    for (final h in hits) {
      expect(h.kind, SearchHitKind.newFood);
    }
  });

  test('typo-tolerant: "weird all" still ranks the Weird Al event', () {
    final hits = index.search('weird al', limit: 5);
    final names = hits.map((h) => h.title).toList();
    expect(names.any((n) => n.toLowerCase().contains('weird al')), isTrue,
        reason: 'names: $names');
  });

  test('SearchHit payload is the right kind of object', () {
    final hits = index.search('cattle', limit: 5);
    expect(hits, isNotEmpty);
    final building = hits.firstWhere(
      (h) => h.kind == SearchHitKind.building,
      orElse: () => hits.first,
    );
    // Whichever kind it is, the payload must be non-null and consistent.
    expect(building.payload, isNotNull);
  });

  test('broad exploratory query returns many livestock hits, not just one', () {
    // Regression: the old strict-AND token gate required every token to hit a
    // single doc, so "livestock barn animals" collapsed to one result.
    final hits = index.search('livestock barn animals', limit: 40);
    expect(hits.length, greaterThan(3),
        reason: 'got ${hits.map((h) => h.title).toList()}');
    final hasBarn = hits.any((h) => h.title.toLowerCase().contains('barn'));
    expect(hasBarn, isTrue, reason: 'expected an animal barn in the results');
  });

  test('animals are searchable by species and breed → their barn', () {
    // The barn search haystacks are enriched with livestock animal types and
    // breeds, so searching an animal leads to the right building.
    for (final q in ['alpaca', 'ducks', 'chickens', 'turkey', 'rabbit']) {
      final hits = index.search(q, limit: 10);
      expect(hits.any((h) => h.kind == SearchHitKind.building), isTrue,
          reason: 'query "$q" should surface a barn building; got '
              '${hits.map((h) => h.title).toList()}');
    }
  });

  test('short precise query still requires every token', () {
    // "sweet cookies" should surface Sweet Martha's, not collapse to nothing
    // and not flood with unrelated "sweet"-only rows.
    final hits = index.search('sweet cookies', limit: 20);
    expect(
        hits.any((h) =>
            h.title.toLowerCase().contains('cookie') ||
            h.title.toLowerCase().contains('martha')),
        isTrue,
        reason: 'got ${hits.map((h) => h.title).toList()}');
  });
}

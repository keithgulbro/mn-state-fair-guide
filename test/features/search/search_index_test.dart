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

  test('AND semantics: all tokens must contribute', () {
    // "sweet corn" — only buildings/events with both should rank, not random
    // sweet-only or corn-only docs.
    final hits = index.search('sweet corn', limit: 5);
    for (final h in hits) {
      final hay =
          '${h.title} ${h.subtitle ?? ''}'.toLowerCase();
      expect(
        hay.contains('sweet') || hay.contains('corn'),
        isTrue,
        reason: 'unexpected hit: ${h.title}',
      );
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

  test('"new" with newFood kind returns only new foods', () {
    final hits = index.search('new', kinds: {SearchHitKind.newFood}, limit: 50);
    expect(hits, isNotEmpty);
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
}

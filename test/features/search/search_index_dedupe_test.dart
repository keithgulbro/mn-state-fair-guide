import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mn_state_fair/data/models/fair_info.dart';
import 'package:mn_state_fair/data/models/vendor.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';
import 'package:mn_state_fair/features/search/search_index.dart';

/// Focused tests for [SearchIndex] franchise/sibling dedupe + scoring.
///
/// These tests build a *synthetic* [FairData] containing two vendors that
/// share a `franchiseId` (two "Sweet Martha's" locations) so we can assert
/// exactly how the index dedupes and scores franchise siblings, independent
/// of the bundled JSON.
///
/// IMPORTANT — documented actual behavior (suspected lib mismatch):
///   * At *build* time, [SearchIndex.build] computes each vendor/menu doc's
///     `dedupKey` as `vendor:${v.franchiseId ?? v.id}` — i.e. franchise
///     siblings share a family key.
///   * But at *search* time, the dedupe in [SearchIndex.search] does NOT use
///     that stored `dedupKey`. It reconstructs a key via `_dedupKeyFor`, which
///     for vendor/menu hits returns `v:${h.vendorId ?? h.id}` — and a vendor
///     hit's `vendorId` is the per-location `v.id`, never `franchiseId`.
///   * Net effect: two franchise siblings with DIFFERENT ids are treated as
///     two SEPARATE families at search time, so BOTH can appear in the top
///     results. The build-time franchise `dedupKey` is effectively dead for
///     cross-location franchise dedupe.
///
/// The franchise-sibling test below asserts this current (non-collapsing)
/// behavior. If the lib is later fixed to honor `franchiseId` at search time,
/// that test is the one to revisit.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Two Sweet Martha's locations sharing franchiseId 'sweet-marthas', plus a
  // single-location vendor whose menu has several matching items so we can
  // verify the per-family "max 2" collapse for menu items from one vendor.
  FairData buildFixture() {
    final marthaNorth = Vendor(
      id: 'sweet-marthas-north',
      name: "Sweet Martha's Cookie Jar (North)",
      category: 'food',
      subcategory: 'sweet',
      location: const LatLng(44.98, -93.17),
      locationDescription: 'Carnes & Underwood',
      franchiseId: 'sweet-marthas',
      signatureItem: 'Chocolate Chip Cookies',
      menu: const [
        MenuItem(
          name: 'Chocolate Chip Cookies',
          description: 'A bucket of warm cookies',
          tags: ['sweet', 'cookies'],
          isSignature: true,
        ),
      ],
    );
    final marthaSouth = Vendor(
      id: 'sweet-marthas-south',
      name: "Sweet Martha's Cookie Jar (South)",
      category: 'food',
      subcategory: 'sweet',
      location: const LatLng(44.97, -93.18),
      locationDescription: 'Dan Patch & Nelson',
      franchiseId: 'sweet-marthas',
      signatureItem: 'Chocolate Chip Cookies',
      menu: const [
        MenuItem(
          name: 'Chocolate Chip Cookies',
          description: 'A bucket of warm cookies',
          tags: ['sweet', 'cookies'],
          isSignature: true,
        ),
      ],
    );

    // A single vendor whose menu has FOUR "cookie" items — used to verify the
    // per-vendor menu-item collapse caps at 2 hits.
    final manyMenu = Vendor(
      id: 'cookie-cabin',
      name: 'Cookie Cabin',
      category: 'food',
      subcategory: 'sweet',
      location: const LatLng(44.96, -93.19),
      locationDescription: 'Machinery Hill',
      menu: const [
        MenuItem(name: 'Oatmeal Cookies', tags: ['cookies']),
        MenuItem(name: 'Sugar Cookies', tags: ['cookies']),
        MenuItem(name: 'Ginger Cookies', tags: ['cookies']),
        MenuItem(name: 'Peanut Butter Cookies', tags: ['cookies']),
      ],
    );

    return FairData(
      info: FairInfo.fallback(),
      buildings: const [],
      vendors: [marthaNorth, marthaSouth, manyMenu],
      events: const [],
      newFoods: const [],
    );
  }

  late SearchIndex index;
  late FairData data;

  setUp(() {
    data = buildFixture();
    index = SearchIndex.build(data);
  });

  test('index includes every vendor doc plus each menu-item doc', () {
    // 3 vendors + (1 + 1 + 4) menu items = 3 + 6 = 9 docs.
    expect(index.size, 9);
  });

  group('franchise sibling dedupe (documents ACTUAL search-time behavior)', () {
    test(
        'both Sweet Martha locations surface — franchiseId is NOT honored at '
        'search time, so siblings are not collapsed', () {
      final hits = index.search("sweet martha", limit: 20);

      final vendorHits = hits
          .where((h) => h.kind == SearchHitKind.vendor)
          .map((h) => h.vendorId)
          .toList();

      // Both distinct per-location vendor ids appear: the franchise dedupKey
      // built into the index is bypassed by the search-time _dedupKeyFor,
      // which keys off vendorId (== v.id), not franchiseId.
      expect(vendorHits, contains('sweet-marthas-north'));
      expect(vendorHits, contains('sweet-marthas-south'));
    });

    test(
        'the two franchise siblings dedupe into SEPARATE families '
        '(distinct vendorId keys), not one shared franchise family', () {
      final hits = index.search("sweet martha", limit: 20);

      // Group vendor/menu hits the way the index does at search time:
      // key = v:<vendorId ?? id>. Franchise siblings have distinct vendorIds,
      // so each forms its own family with its own count.
      final familyCounts = <String, int>{};
      for (final h in hits) {
        if (h.kind == SearchHitKind.vendor ||
            h.kind == SearchHitKind.menuItem) {
          final key = 'v:${h.vendorId ?? h.id}';
          familyCounts[key] = (familyCounts[key] ?? 0) + 1;
        }
      }

      // Two separate franchise-sibling families exist (proving NO franchise
      // collapse). If franchiseId were honored, these would be a single key.
      expect(familyCounts.containsKey('v:sweet-marthas-north'), isTrue);
      expect(familyCounts.containsKey('v:sweet-marthas-south'), isTrue);
      expect(familyCounts['v:sweet-marthas-north'], lessThanOrEqualTo(2));
      expect(familyCounts['v:sweet-marthas-south'], lessThanOrEqualTo(2));
    });
  });

  group('per-vendor menu-item collapse', () {
    test('one vendor never contributes more than 2 menu/vendor hits', () {
      // "cookies" matches Cookie Cabin's vendor doc + all four cookie menu
      // items. The dedupe should cap that single vendor family at 2 hits.
      final hits = index.search('cookies', limit: 20);

      final cabinHits = hits
          .where((h) =>
              (h.kind == SearchHitKind.vendor ||
                  h.kind == SearchHitKind.menuItem) &&
              (h.vendorId ?? h.id) == 'cookie-cabin')
          .length;

      expect(cabinHits, lessThanOrEqualTo(2),
          reason:
              'Cookie Cabin should be collapsed to at most 2 hits, got $cabinHits');
    });
  });

  group('scoring', () {
    test('hits come back sorted by score descending', () {
      final hits = index.search('cookies', limit: 20);
      expect(hits, isNotEmpty);
      for (var i = 1; i < hits.length; i++) {
        expect(hits[i - 1].score, greaterThanOrEqualTo(hits[i].score),
            reason: 'results must be sorted by score desc');
      }
    });

    test('signature menu item outranks an equivalent non-signature one', () {
      // Build a minimal two-vendor fixture where the ONLY difference is the
      // signature flag, so we can isolate the +8 signature boost.
      final sigVendor = Vendor(
        id: 'sig-vendor',
        name: 'Alpha Stand',
        category: 'food',
        subcategory: 'fried',
        location: const LatLng(44.98, -93.17),
        locationDescription: 'Plaza',
        menu: const [
          MenuItem(name: 'Deep Fried Pickle', isSignature: true),
        ],
      );
      final plainVendor = Vendor(
        id: 'plain-vendor',
        name: 'Beta Stand',
        category: 'food',
        subcategory: 'fried',
        location: const LatLng(44.97, -93.18),
        locationDescription: 'Plaza',
        menu: const [
          MenuItem(name: 'Deep Fried Pickle'),
        ],
      );
      final fixture = FairData(
        info: FairInfo.fallback(),
        buildings: const [],
        vendors: [sigVendor, plainVendor],
        events: const [],
        newFoods: const [],
      );
      final idx = SearchIndex.build(fixture);

      final hits = idx.search('deep fried pickle', limit: 20);
      final sigHit = hits.firstWhere(
        (h) => h.kind == SearchHitKind.menuItem && h.vendorId == 'sig-vendor',
      );
      final plainHit = hits.firstWhere(
        (h) => h.kind == SearchHitKind.menuItem && h.vendorId == 'plain-vendor',
      );
      expect(sigHit.score, greaterThan(plainHit.score),
          reason: 'signature item should get the +8 boost');
    });

    test('exact whole-title match earns the title boosts', () {
      // Querying the exact vendor name should score that vendor very highly
      // (literal title-word boosts + exact-title +20). It should be the top
      // vendor hit for that name.
      final hits = index.search("Cookie Cabin", limit: 20);
      final cabinVendor = hits.firstWhere(
        (h) => h.kind == SearchHitKind.vendor && h.vendorId == 'cookie-cabin',
      );
      // With both title-word boosts and the exact-title boost, the score
      // comfortably clears a base fuzzy score.
      expect(cabinVendor.score, greaterThan(60));
    });
  });

  group('kind filtering still applies on top of dedupe', () {
    test('restricting to vendor kind excludes menu-item hits', () {
      final hits = index
          .search('cookies', kinds: {SearchHitKind.vendor}, limit: 20);
      expect(hits, isNotEmpty);
      for (final h in hits) {
        expect(h.kind, SearchHitKind.vendor);
      }
    });
  });
}

import 'dart:typed_data' show ByteData;

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart' show AssetBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';

/// Loader-branching tests for [FairRepository].
///
/// These exercise the private `_loadList` fallback machinery through the
/// public `load()` surface, using a stub [AssetBundle] that returns canned
/// JSON per asset path. The branches under test:
///
///   * an *empty* primary file (e.g. the placeholder 2026 new-foods file that
///     ships as `{"new_foods":[]}`) is treated the same as a missing file and
///     falls through to the non-empty fallback;
///   * a *missing* primary file (loadString throws) also falls through to the
///     fallback;
///   * list parsing handles both the `{listKey: [...]}` map shape and a bare
///     top-level `[...]` list.
///
/// All assertions are structural (counts / ids) rather than wall-clock
/// dependent, so they remain deterministic on 2026-06-20 (pre-fair).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A single valid new-food row keyed under "new_foods".
  String newFoodsJson(List<String> ids) {
    final rows = ids
        .map((id) =>
            '{"id":"$id","name":"Food $id","vendor_id":"v-$id",'
            '"description":"a test food"}')
        .join(',');
    return '{"new_foods":[$rows]}';
  }

  // A single valid event row. `keyed` toggles between the `{"events":[...]}`
  // map shape and a bare top-level `[...]` list — both are accepted by
  // `_loadList`.
  String eventsJson(List<String> ids, {required bool keyed}) {
    final rows = ids
        .map((id) =>
            '{"id":"$id","name":"Event $id","category":"demo",'
            '"start":"2026-08-27T10:00:00","end":"2026-08-27T11:00:00",'
            '"description":""}')
        .join(',');
    return keyed ? '{"events":[$rows]}' : '[$rows]';
  }

  // Minimal valid fair_info so _loadInfo doesn't fall back (not strictly
  // required, but keeps the canned bundle complete and the test honest).
  const fairInfoJson = '{"year":2026,'
      '"dates":{"start":"2026-08-27","end":"2026-09-07"},'
      '"official_website":"https://www.mnstatefair.org/"}';

  /// A stub bundle: returns canned JSON for the supplied [files] map keyed by
  /// asset path, and throws for any path not present (mirroring how rootBundle
  /// throws for a missing asset).
  AssetBundle stubBundle(Map<String, String> files) => _StubAssetBundle(files);

  group('new_foods primary/fallback branching', () {
    test('empty primary file falls back to non-empty fallback', () async {
      final repo = FairRepository(
        bundle: stubBundle({
          'assets/data/fair_info.json': fairInfoJson,
          // Primary 2026 file is the empty placeholder shape.
          'assets/data/new_foods_2026.json': '{"new_foods":[]}',
          // Fallback 2025 file has data.
          'assets/data/new_foods_2025.json': newFoodsJson(['a', 'b', 'c']),
        }),
      );

      final data = await repo.load();

      expect(data.newFoods, hasLength(3));
      expect(
        data.newFoods.map((f) => f.id),
        containsAll(<String>['a', 'b', 'c']),
      );
    });

    test('missing primary file falls through to fallback', () async {
      final repo = FairRepository(
        bundle: stubBundle({
          'assets/data/fair_info.json': fairInfoJson,
          // No new_foods_2026.json at all → loadString throws → fallback.
          'assets/data/new_foods_2025.json': newFoodsJson(['x', 'y']),
        }),
      );

      final data = await repo.load();

      expect(data.newFoods, hasLength(2));
      expect(data.newFoods.map((f) => f.id), containsAll(<String>['x', 'y']));
    });

    test('non-empty primary file is used and fallback is ignored', () async {
      final repo = FairRepository(
        bundle: stubBundle({
          'assets/data/fair_info.json': fairInfoJson,
          'assets/data/new_foods_2026.json': newFoodsJson(['p2026']),
          'assets/data/new_foods_2025.json': newFoodsJson(['p2025']),
        }),
      );

      final data = await repo.load();

      expect(data.newFoods, hasLength(1));
      expect(data.newFoods.single.id, 'p2026');
    });

    test('both primary and fallback missing → empty list (no throw)', () async {
      final repo = FairRepository(
        bundle: stubBundle({
          'assets/data/fair_info.json': fairInfoJson,
          // Neither new_foods file is present.
        }),
      );

      final data = await repo.load();

      expect(data.newFoods, isEmpty);
    });
  });

  group('list-key vs bare-list parsing (events.json)', () {
    test('parses the {"events": [...]} map shape', () async {
      final repo = FairRepository(
        bundle: stubBundle({
          'assets/data/fair_info.json': fairInfoJson,
          'assets/data/events.json':
              eventsJson(['e1', 'e2'], keyed: true),
        }),
      );

      final data = await repo.load();

      expect(data.events, hasLength(2));
      expect(data.events.map((e) => e.id), containsAll(<String>['e1', 'e2']));
    });

    test('parses a bare top-level [...] list', () async {
      final repo = FairRepository(
        bundle: stubBundle({
          'assets/data/fair_info.json': fairInfoJson,
          'assets/data/events.json':
              eventsJson(['e3'], keyed: false),
        }),
      );

      final data = await repo.load();

      expect(data.events, hasLength(1));
      expect(data.events.single.id, 'e3');
    });

    test('events file missing → empty list, other data unaffected', () async {
      final repo = FairRepository(
        bundle: stubBundle({
          'assets/data/fair_info.json': fairInfoJson,
          'assets/data/new_foods_2026.json': newFoodsJson(['nf']),
          // No events.json.
        }),
      );

      final data = await repo.load();

      expect(data.events, isEmpty);
      expect(data.newFoods, hasLength(1));
    });
  });

  group('load() caching', () {
    test('second load() returns the cached instance', () async {
      final repo = FairRepository(
        bundle: stubBundle({
          'assets/data/fair_info.json': fairInfoJson,
          'assets/data/new_foods_2026.json': newFoodsJson(['c1']),
        }),
      );

      final first = await repo.load();
      final second = await repo.load();

      expect(identical(first, second), isTrue);
    });

    test('force: true re-hydrates a fresh instance', () async {
      final repo = FairRepository(
        bundle: stubBundle({
          'assets/data/fair_info.json': fairInfoJson,
          'assets/data/new_foods_2026.json': newFoodsJson(['c1']),
        }),
      );

      final first = await repo.load();
      final forced = await repo.load(force: true);

      expect(identical(first, forced), isFalse);
      // Same underlying data, just a fresh snapshot.
      expect(forced.newFoods.single.id, 'c1');
    });
  });
}

/// Minimal [AssetBundle] stub: serves canned strings and throws for anything
/// it wasn't given (matching rootBundle's behaviour for a missing asset).
class _StubAssetBundle extends AssetBundle {
  _StubAssetBundle(this._files);

  final Map<String, String> _files;

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    final value = _files[key];
    if (value == null) {
      throw FlutterError('Stub bundle: no asset registered for "$key"');
    }
    return value;
  }

  @override
  Future<ByteData> load(String key) async {
    throw UnimplementedError('Stub bundle does not serve binary asset "$key"');
  }
}

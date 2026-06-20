import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mn_state_fair/data/models/fair_info.dart';
import 'package:mn_state_fair/data/models/new_food.dart';
import 'package:mn_state_fair/data/models/vendor.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';
import 'package:mn_state_fair/services/intent_engine.dart';

/// These tests pin down how [IntentEngine] *labels* the new-foods list when the
/// loaded items predate the current fair year. The production data ships an
/// intentionally-empty `new_foods_2026.json` and falls back to the 2025 list,
/// so the assistant must never present last year's foods as "this year's" 2026
/// new foods — it has to call out that the current-year list isn't published.
///
/// The fallback branch lives in `lib/services/intent_engine.dart`
/// (`_resolveNewFoods` / `_newFoodsAreFallback`): it fires when
/// `data.newFoods.first.year < data.info.year`.

/// A single shared vendor so the new-food entries resolve a vendor name.
final _vendor = Vendor(
  id: 'grannys-kitchen',
  name: "Granny's Kitchen",
  category: 'food',
  subcategory: 'fried',
  location: const LatLng(44.9800, -93.1720),
  locationDescription: 'Dan Patch Ave',
  signatureItem: 'Deep Fried Twinkies',
  keywords: const ['twinkie', 'fried'],
  menu: const [],
);

/// Builds a [FairInfo] whose [FairInfo.year] is [year]. The fallback factory
/// already targets 2026, but we construct explicitly so the year under test is
/// obvious and decoupled from the default.
FairInfo _info(int year) => FairInfo(
      year: year,
      start: DateTime(year, 8, 27),
      end: DateTime(year, 9, 7),
      dailyHours: const DailyHours(openHour: 7, closeHour: 21),
    );

NewFood _food(String id, String name, int year) => NewFood(
      id: id,
      name: name,
      vendorId: _vendor.id,
      description: '$name description.',
      priceCents: 1000,
      tags: const ['fried'],
      year: year,
    );

/// FairData whose new-foods all predate `info.year` → the fallback case.
FairData _fallbackFixture() => FairData(
      info: _info(2026),
      buildings: const [],
      vendors: [_vendor],
      events: const [],
      newFoods: [
        _food('caprese-curds', 'Caprese Curds', 2025),
        _food('bison-meatball-sub', 'Bison Meatball Sub', 2025),
      ],
    );

/// FairData whose new-foods match `info.year` → the "this year" case.
FairData _currentFixture() => FairData(
      info: _info(2026),
      buildings: const [],
      vendors: [_vendor],
      events: const [],
      newFoods: [
        _food('caprese-curds', 'Caprese Curds', 2026),
        _food('bison-meatball-sub', 'Bison Meatball Sub', 2026),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('new-foods fallback labeling (year < info.year)', () {
    late IntentEngine engine;
    setUp(() => engine = IntentEngine(_fallbackFixture()));

    test('still resolves to the newFoods intent with the food entities', () {
      final r = engine.resolve('what are the new foods');
      expect(r.kind, IntentKind.newFoods);
      expect(r.entities, isNotEmpty);
      expect(r.entities.every((e) => e is NewFood), isTrue);
      // All surfaced entities are the prior-year list.
      expect(r.entities.whereType<NewFood>().every((f) => f.year == 2025),
          isTrue);
    });

    test('spoken answer frames the list as last year\'s, not as 2026', () {
      final spoken = engine.resolve('what are the new foods').spokenAnswer;
      final lower = spoken.toLowerCase();
      // It must reference the prior year and flag the current year as not-out.
      expect(lower, contains("last year's"));
      expect(spoken, contains('2025'));
      expect(spoken, contains('2026'));
      expect(lower, contains("isn't out"));
      // It must NOT claim these are simply "new foods this year".
      expect(lower, isNot(contains('new foods this year')));
    });

    test('rich answer attributes the foods to 2025 and notes 2026 is unpublished',
        () {
      final rich = engine.resolve("what's new this year").richAnswer;
      expect(rich, contains('from 2025'));
      expect(rich, contains('2026'));
      expect(rich.toLowerCase(), contains("isn't published"));
      // Must not headline them as the current year's list.
      expect(rich.toLowerCase(), isNot(contains('new foods this year')));
    });
  });

  group('new-foods current-year labeling (year == info.year)', () {
    late IntentEngine engine;
    setUp(() => engine = IntentEngine(_currentFixture()));

    test('frames the list as this year, not as a prior-year fallback', () {
      final r = engine.resolve('what are the new foods');
      expect(r.kind, IntentKind.newFoods);
      expect(r.entities, isNotEmpty);

      final spoken = r.spokenAnswer.toLowerCase();
      expect(spoken, contains('new foods this year'));
      // The fallback-only phrasing must be absent when the years match.
      expect(spoken, isNot(contains("last year's")));
      expect(r.spokenAnswer, isNot(contains('2025')));

      final rich = r.richAnswer;
      expect(rich, contains('new foods this year'));
      expect(rich, isNot(contains('from 2025')));
      expect(rich.toLowerCase(), isNot(contains("isn't published")));
    });
  });

  group('contrast: identical query, different labeling by year', () {
    test('same utterance is framed differently for fallback vs current data',
        () {
      const utterance = 'what are the new foods';
      final fallbackSpoken =
          IntentEngine(_fallbackFixture()).resolve(utterance).spokenAnswer;
      final currentSpoken =
          IntentEngine(_currentFixture()).resolve(utterance).spokenAnswer;

      expect(fallbackSpoken, isNot(equals(currentSpoken)));
      expect(fallbackSpoken.toLowerCase(), contains("last year's"));
      expect(currentSpoken.toLowerCase(), contains('new foods this year'));
    });
  });
}

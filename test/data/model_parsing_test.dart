import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/data/models/building.dart';
import 'package:mn_state_fair/data/models/vendor.dart';
import 'package:mn_state_fair/data/models/event.dart';
import 'package:mn_state_fair/core/theme/fair_colors.dart';

/// Unit tests for JSON parsing across the three core data models.
///
/// These tests are deliberately isolated from the file system — they construct
/// raw Map<String,dynamic> fixtures to exercise the fromJson factories directly,
/// ensuring parsing logic holds up through data-agent updates and refactors.
void main() {
  // ─────────────────────────────────────────────────────────────────────────
  // Building.fromJson
  // ─────────────────────────────────────────────────────────────────────────
  group('Building.fromJson', () {
    Map<String, dynamic> _base() => {
          'id': 'test-building',
          'name': 'Test Hall',
          'category': 'exhibit',
          'description': 'A test building',
          'location': [44.9765, -93.1689],
        };

    // Test 1: location from [lat, lng] array (primary format)
    test('location from [latitude, longitude] array', () {
      final b = Building.fromJson(_base());
      expect(b.location.latitude, closeTo(44.9765, 0.0001));
      expect(b.location.longitude, closeTo(-93.1689, 0.0001));
    });

    // Test 2: location falls back to separate latitude/longitude fields
    test('location falls back to latitude/longitude fields if no array', () {
      final j = {
        'id': 'b2',
        'name': 'Fallback Hall',
        'category': 'exhibit',
        'description': '',
        // no 'location' key — falls back to [j['latitude'], j['longitude']]
        'latitude': 44.9800,
        'longitude': -93.1700,
      };
      final b = Building.fromJson(j);
      expect(b.location.latitude, closeTo(44.9800, 0.0001));
      expect(b.location.longitude, closeTo(-93.1700, 0.0001));
    });

    // Test 3: altNames defaults to empty list when missing
    test('altNames defaults to empty list if missing', () {
      final b = Building.fromJson(_base());
      expect(b.altNames, isEmpty);
    });

    // altNames is populated when present (snake_case key)
    test('altNames parsed from alt_names snake_case key', () {
      final j = _base()..['alt_names'] = ['The Hall', 'Old Hall'];
      final b = Building.fromJson(j);
      expect(b.altNames, ['The Hall', 'Old Hall']);
    });

    // Test 4: wheelchairAccessible is null when not specified
    test('wheelchairAccessible is null when not specified', () {
      final b = Building.fromJson(_base());
      expect(b.wheelchairAccessible, isNull);
    });

    // Test 5: wheelchairAccessible is true when set to true
    test('wheelchairAccessible: true when set to true', () {
      final j = _base()..['wheelchair_accessible'] = true;
      final b = Building.fromJson(j);
      expect(b.wheelchairAccessible, isTrue);
    });

    // wheelchairAccessible: false is a deliberate known-inaccessible marker
    test('wheelchairAccessible: false when explicitly set to false', () {
      final j = _base()..['wheelchair_accessible'] = false;
      final b = Building.fromJson(j);
      expect(b.wheelchairAccessible, isFalse);
    });

    // Test 6: nursingRoom defaults to false
    test('nursingRoom defaults to false', () {
      final b = Building.fromJson(_base());
      expect(b.nursingRoom, isFalse);
    });

    test('nursingRoom is true when set', () {
      final j = _base()..['nursing_room'] = true;
      final b = Building.fromJson(j);
      expect(b.nursingRoom, isTrue);
    });

    // Test 7: category is lowercase (model stores it as-is; JSON should be LC)
    test('category is lowercase from JSON', () {
      final j = _base()..['category'] = 'livestock';
      final b = Building.fromJson(j);
      expect(b.category, 'livestock');
      expect(b.category, equals(b.category.toLowerCase()));
    });

    // category defaults to 'exhibit' when absent
    test('category defaults to exhibit when missing', () {
      final j = _base()..remove('category');
      final b = Building.fromJson(j);
      expect(b.category, 'exhibit');
    });

    // Missing location throws FormatException
    test('throws FormatException when location is completely absent', () {
      final j = {
        'id': 'bad',
        'name': 'No Location',
        'category': 'exhibit',
        'description': '',
        // No 'location', no 'latitude'/'longitude'
      };
      expect(() => Building.fromJson(j), throwsA(isA<FormatException>()));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // MenuItem.fromJson — critical price parsing
  // ─────────────────────────────────────────────────────────────────────────
  group('MenuItem.fromJson — price parsing', () {
    MenuItem _item(dynamic price) =>
        MenuItem.fromJson({'name': 'Test Item', 'price': price});

    // Test 8: numeric price 5.99 → priceCents 599
    test('numeric price 5.99 → priceCents 599', () {
      expect(_item(5.99).priceCents, 599);
    });

    // Test 9: string price "\$5.99" → priceCents 599
    test(r'string price "$5.99" → priceCents 599', () {
      expect(_item(r'$5.99').priceCents, 599);
    });

    // Test 10: string price "5" (no decimal) → priceCents 500
    test('string price "5" → priceCents 500', () {
      expect(_item('5').priceCents, 500);
    });

    // Test 11: missing price → priceCents null
    test('missing price → priceCents null', () {
      final item = MenuItem.fromJson({'name': 'No Price'});
      expect(item.priceCents, isNull);
    });

    // Test 12: negative price stores raw negative cents (model is transparent)
    // The fromJson parser multiplies by 100 without a floor; result is -100.
    // This documents current behaviour so callers know to guard on > 0.
    test('negative price stores raw negative cents (model is transparent)', () {
      final item = _item(-1.0);
      expect(item.priceCents, isNotNull);
      expect(item.priceCents!, isNegative);
    });

    // Bonus: integer num price
    test('integer num price 6 → priceCents 600', () {
      expect(_item(6).priceCents, 600);
    });

    // Bonus: string with trailing space and dollar sign
    test(r'string price " $12.50 " → priceCents 1250', () {
      expect(_item(r' $12.50 ').priceCents, 1250);
    });

    // formattedPrice round-trip
    test(r'formattedPrice formats 599 → "$5.99"', () {
      const item = MenuItem(name: 'Cheese Curds', priceCents: 599);
      expect(item.formattedPrice, r'$5.99');
    });

    test(r'formattedPrice formats 500 → "$5"', () {
      const item = MenuItem(name: 'Cookie', priceCents: 500);
      expect(item.formattedPrice, r'$5');
    });

    test('formattedPrice returns empty string for null priceCents', () {
      const item = MenuItem(name: 'Free Sample');
      expect(item.formattedPrice, '');
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // Vendor.fromJson
  // ─────────────────────────────────────────────────────────────────────────
  group('Vendor.fromJson', () {
    Map<String, dynamic> _base() => {
          'id': 'v-test',
          'name': 'Test Vendor',
          'category': 'food',
          'subcategory': 'fried',
          'location': [44.9770, -93.1680],
          'location_description': 'Near the west gate',
          'menu': [],
        };

    // Test 13: empty menu list → empty list, no crash
    test('empty menu list [] → empty list, no crash', () {
      final v = Vendor.fromJson(_base());
      expect(v.menu, isEmpty);
    });

    // Test 14: cashOnly defaults to false if missing
    test('cashOnly defaults to false if missing', () {
      final v = Vendor.fromJson(_base());
      expect(v.cashOnly, isFalse);
    });

    // Test 15: acceptsCards defaults to true if missing (Sweet Martha's guard)
    test('acceptsCards defaults to true if missing', () {
      final v = Vendor.fromJson(_base());
      expect(v.acceptsCards, isTrue);
    });

    // cashOnly can be explicitly set to true
    test('cashOnly is true when set to true', () {
      final j = _base()..['cash_only'] = true;
      final v = Vendor.fromJson(j);
      expect(v.cashOnly, isTrue);
    });

    // acceptsCards can be explicitly set to false
    test('acceptsCards is false when explicitly set to false', () {
      final j = _base()..['accepts_cards'] = false;
      final v = Vendor.fromJson(j);
      expect(v.acceptsCards, isFalse);
    });

    // Test 16: keywords parsed from array
    test('keywords parsed correctly from array', () {
      final j = _base()..['keywords'] = ['bucket', 'cookies', 'dessert'];
      final v = Vendor.fromJson(j);
      expect(v.keywords, ['bucket', 'cookies', 'dessert']);
    });

    // keywords default to empty list
    test('keywords default to empty list if absent', () {
      final v = Vendor.fromJson(_base());
      expect(v.keywords, isEmpty);
    });

    // menu items are parsed correctly
    test('menu items parsed from array with prices', () {
      final j = _base()
        ..['menu'] = [
          {'name': 'Cookie Bucket', 'price': 14.00},
          {'name': 'Single Cookie', 'price': r'$2.50'},
        ];
      final v = Vendor.fromJson(j);
      expect(v.menu.length, 2);
      expect(v.menu[0].name, 'Cookie Bucket');
      expect(v.menu[0].priceCents, 1400);
      expect(v.menu[1].priceCents, 250);
    });

    // Missing location throws FormatException
    test('throws FormatException when location is absent', () {
      final j = {
        'id': 'bad-vendor',
        'name': 'Nowhere',
        'category': 'food',
        'subcategory': 'fried',
        'location_description': '',
        'menu': [],
      };
      expect(() => Vendor.fromJson(j), throwsA(isA<FormatException>()));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // FairEvent.fromJson
  // ─────────────────────────────────────────────────────────────────────────
  group('FairEvent.fromJson', () {
    Map<String, dynamic> _base() => {
          'id': 'evt-test',
          'name': 'Test Concert',
          'category': 'concert',
          'start': '2026-08-27T19:00:00',
          'end': '2026-08-27T22:00:00',
          'description': 'A test event',
        };

    // Test 17: ISO datetime parsed to correct local hour
    test('ISO datetime "2026-08-27T19:00:00" → correct start hour', () {
      final e = FairEvent.fromJson(_base());
      final expected = DateTime.parse('2026-08-27T19:00:00').toLocal();
      expect(e.start, expected);
      expect(e.start.hour, expected.hour);
    });

    // Test 18: date + start_time fallback → Aug 27 at 7 PM
    test('date + start_time fallback: "2026-08-27" + "19:00" → Aug 27 19:00',
        () {
      final j = {
        'id': 'evt-2',
        'name': 'Parade',
        'category': 'parade',
        'date': '2026-08-27',
        'start_time': '19:00',
        'end_time': '20:00',
        'description': '',
      };
      final e = FairEvent.fromJson(j);
      expect(e.start.year, 2026);
      expect(e.start.month, 8);
      expect(e.start.day, 27);
      expect(e.start.hour, 19);
      expect(e.start.minute, 0);
    });

    // Test 19: date only → midnight start (DateTime.parse of date string)
    test('date only → midnight start (no time component)', () {
      final j = {
        'id': 'evt-3',
        'name': 'All Day',
        'category': 'special_day',
        'date': '2026-08-28',
        'description': '',
      };
      final e = FairEvent.fromJson(j);
      expect(e.start.year, 2026);
      expect(e.start.month, 8);
      expect(e.start.day, 28);
      expect(e.start.hour, 0);
      expect(e.start.minute, 0);
    });

    // Test 20: invalid date string → default to fair opening day 2026-08-27 09:00
    test('invalid date string → default to 2026-08-27 09:00', () {
      final j = {
        'id': 'evt-4',
        'name': 'Bad Date',
        'category': 'other',
        'start': 'not-a-date',
        'end': 'also-bad',
        'description': '',
      };
      final e = FairEvent.fromJson(j);
      expect(e.start, DateTime(2026, 8, 27, 9));
    });

    // end: when end_time is absent but date is present, _parseDateTime falls
    // through to DateTime.parse(dateStr) which yields midnight on that date.
    // The `fallback: start` only fires when the date field itself is missing.
    test('end is midnight on the date when end_time is absent', () {
      final j = {
        'id': 'evt-5',
        'name': 'No End',
        'category': 'demo',
        'date': '2026-09-01',
        'start_time': '10:00',
        'description': '',
      };
      final e = FairEvent.fromJson(j);
      expect(e.start, DateTime(2026, 9, 1, 10, 0));
      // end_time absent → _parseDateTime falls to DateTime.parse('2026-09-01')
      expect(e.end, DateTime(2026, 9, 1, 0, 0));
    });

    // fallback: start fires when both date and time fields are absent
    test('end falls back to start when all end fields are absent', () {
      final j = {
        'id': 'evt-6',
        'name': 'No Date No End',
        'category': 'demo',
        // No 'date', no 'start', no 'end' → everything defaults
        'description': '',
      };
      final e = FairEvent.fromJson(j);
      // Both start and end default to 2026-08-27 09:00
      expect(e.start, DateTime(2026, 8, 27, 9));
      expect(e.end, equals(e.start));
    });

    // occursOn helper correctness
    test('occursOn returns true for the event\'s own day', () {
      final e = FairEvent.fromJson(_base());
      expect(e.occursOn(DateTime(2026, 8, 27)), isTrue);
      expect(e.occursOn(DateTime(2026, 8, 26)), isFalse);
    });

    // ticketed defaults to false
    test('ticketed defaults to false when not specified', () {
      final e = FairEvent.fromJson(_base());
      expect(e.ticketed, isFalse);
    });

    // free_or_ticketed string mapping
    test('free_or_ticketed "Ticketed" → ticketed: true', () {
      final j = _base()..['free_or_ticketed'] = 'Ticketed';
      final e = FairEvent.fromJson(j);
      expect(e.ticketed, isTrue);
    });

    // sensoryTags parsed
    test('sensoryTags parsed correctly from list', () {
      final j = _base()..['sensory_tags'] = ['noise', 'crowd'];
      final e = FairEvent.fromJson(j);
      expect(e.sensoryTags, ['noise', 'crowd']);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // FairColors.category coverage
  // ─────────────────────────────────────────────────────────────────────────
  group('FairColors.category — complete coverage for buildings.json keys', () {
    // All unique category values extracted from assets/data/buildings.json:
    // python3 -c "
    //   import json
    //   d = json.load(open('assets/data/buildings.json'))
    //   print(sorted({b['category'] for b in d['buildings']}))
    // "
    // → ['atm', 'entertainment', 'exhibit', 'firstaid', 'food', 'gate',
    //    'info', 'landmark', 'livestock', 'parking', 'restroom', 'ride',
    //    'service', 'shopping', 'stage']
    const buildingCategories = [
      'atm',
      'entertainment',
      'exhibit',
      'firstaid',
      'food',
      'gate',
      'info',
      'landmark',
      'livestock',
      'parking',
      'restroom',
      'ride',
      'service',
      'shopping',
      'stage',
    ];

    // Test 21: every category key from buildings.json has a defined color
    for (final cat in buildingCategories) {
      test('FairColors.category has entry for "$cat"', () {
        expect(
          FairColors.category.containsKey(cat),
          isTrue,
          reason: 'Category "$cat" appears in buildings.json but has no color '
              'defined in FairColors.category — map pins and chips will '
              'fall back to the default color.',
        );
      });
    }
  });
}

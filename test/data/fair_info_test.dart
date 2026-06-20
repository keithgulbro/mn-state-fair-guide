import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/data/models/fair_info.dart';

/// Regression tests for the fair-window / hours / ticket-price logic.
///
/// These guard three bugs the app shipped with:
///   * the final day (Labor Day) being treated as "after the fair";
///   * Labor Day's earlier close (7 PM) not being modelled; and
///   * ticket prices never parsing from the shipped `tickets.*` shape.
void main() {
  // The exact shape shipped in assets/data/fair_info.json (trimmed).
  Map<String, dynamic> shippedJson() => {
        'year': 2026,
        'dates': {'start': '2026-08-27', 'end': '2026-09-07'},
        'hours': {
          'general_admission': {
            'regular_days': '7:00 AM - 9:00 PM',
            'labor_day': '7:00 AM - 7:00 PM',
          },
        },
        'tickets': {
          'gate_admission_regular': {
            'adult_13_to_64': 20.0,
            'senior_65_plus': 18.0,
            'kids_5_to_12': 18.0,
          },
        },
        'official_website': 'https://www.mnstatefair.org/',
      };

  group('FairInfo date window', () {
    final info = FairInfo.fromJson(shippedJson());

    test('coversDate includes the entire final day (Labor Day, Sep 7)', () {
      // The original bug: any time on Sep 7 read as "after the fair".
      expect(info.coversDate(DateTime(2026, 9, 7, 0, 1)), isTrue);
      expect(info.coversDate(DateTime(2026, 9, 7, 18, 30)), isTrue);
      expect(info.coversDate(DateTime(2026, 9, 7, 23, 59)), isTrue);
    });

    test('coversDate includes opening day and excludes the boundaries', () {
      expect(info.coversDate(DateTime(2026, 8, 27, 6, 0)), isTrue);
      expect(info.coversDate(DateTime(2026, 8, 26, 23, 59)), isFalse);
      expect(info.coversDate(DateTime(2026, 9, 8, 0, 1)), isFalse);
    });

    test('isLastDay is true only on the end date', () {
      expect(info.isLastDay(DateTime(2026, 9, 7, 10)), isTrue);
      expect(info.isLastDay(DateTime(2026, 9, 6, 10)), isFalse);
    });
  });

  group('FairInfo hours', () {
    final info = FairInfo.fromJson(shippedJson());

    test('regular days use 7 AM - 9 PM', () {
      final h = info.hoursOn(DateTime(2026, 8, 28));
      expect(h.openHour, 7);
      expect(h.closeHour, 21);
    });

    test('Labor Day closes at 7 PM, not 9 PM', () {
      final h = info.hoursOn(DateTime(2026, 9, 7));
      expect(h.openHour, 7);
      expect(h.closeHour, 19);
      // 6:30 PM open, 7:30 PM closed on the final day.
      expect(h.isOpenAt(DateTime(2026, 9, 7, 18, 30)), isTrue);
      expect(h.isOpenAt(DateTime(2026, 9, 7, 19, 30)), isFalse);
    });
  });

  group('FairInfo ticket parsing', () {
    test('parses prices from the shipped tickets.gate_admission_regular shape',
        () {
      final info = FairInfo.fromJson(shippedJson());
      expect(info.adultTicketCents, 2000);
      expect(info.seniorTicketCents, 1800);
      expect(info.kidTicketCents, 1800);
    });

    test('reads official_website into officialUrl', () {
      final info = FairInfo.fromJson(shippedJson());
      expect(info.officialUrl, 'https://www.mnstatefair.org/');
    });

    test('falls back cleanly when prices are absent', () {
      final info = FairInfo.fromJson({
        'dates': {'start': '2026-08-27', 'end': '2026-09-07'},
      });
      expect(info.adultTicketCents, isNull);
      expect(info.laborDayHours, isNull);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/data/models/event.dart';

/// Regression test for daily-recurring events. The shipped data marks all-fair
/// exhibits/shows with `recurrence: "daily"` + `recurrence_end`, but a single
/// seed record dated opening day. Before the fix, `occursOn` only matched the
/// seed day, so daily exhibits vanished after Aug 27.
void main() {
  FairEvent dailyEvent() => FairEvent.fromJson({
        'id': 'timberworks-lumberjack-show',
        'name': 'Timberworks Lumberjack Show',
        'category': 'demo',
        'date': '2026-08-27',
        'start_time': '11:00',
        'end_time': '11:45',
        'recurrence': 'daily',
        'recurrence_end': '2026-09-07',
      });

  test('daily event occurs on every fair day through recurrence_end', () {
    final e = dailyEvent();
    expect(e.recurrence, 'daily');
    expect(e.occursOn(DateTime(2026, 8, 27)), isTrue, reason: 'seed/opening day');
    expect(e.occursOn(DateTime(2026, 9, 2)), isTrue, reason: 'mid-fair');
    expect(e.occursOn(DateTime(2026, 9, 7)), isTrue, reason: 'final day');
  });

  test('daily event does not occur outside the recurrence window', () {
    final e = dailyEvent();
    expect(e.occursOn(DateTime(2026, 8, 26)), isFalse);
    expect(e.occursOn(DateTime(2026, 9, 8)), isFalse);
  });

  test('one-off event still occurs only on its own day', () {
    final e = FairEvent.fromJson({
      'id': 'bonnie-raitt',
      'name': 'Bonnie Raitt',
      'category': 'concert',
      'date': '2026-08-28',
      'start_time': '19:30',
      'end_time': '22:00',
    });
    expect(e.recurrence, isNull);
    expect(e.occursOn(DateTime(2026, 8, 28)), isTrue);
    expect(e.occursOn(DateTime(2026, 8, 29)), isFalse);
  });
}

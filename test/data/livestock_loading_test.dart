import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';

/// Regression: livestock.json (breeds, judging schedules, fun facts) and the
/// LivestockExhibit model existed but the repository never loaded them, so the
/// data was orphaned and "Animals here" never rendered. This locks in the wiring.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('repository loads livestock exhibits from the shipped data', () async {
    final data = await FairRepository().load();
    expect(data.livestock, isNotEmpty,
        reason: 'livestock.json should hydrate into FairData.livestock');
    // Every exhibit is reachable via its barn building id (grouped — a barn
    // can house several animal types).
    expect(data.livestockByBuildingId, isNotEmpty);
    for (final e in data.livestock) {
      expect(data.livestockByBuildingId[e.buildingId], contains(e));
    }
  });

  test('the cattle barn exposes breeds and a judging schedule', () async {
    final data = await FairRepository().load();
    final cattle = data.livestockByBuildingId['cattle-barn'];
    expect(cattle, isNotNull, reason: 'cattle-barn should have an exhibit');
    expect(cattle!, isNotEmpty);
    final exhibit = cattle.first;
    expect(exhibit.breeds, isNotEmpty);
    expect(exhibit.judgingSchedule, isNotEmpty);
    // Judging entries carry parsed dates within the fair window.
    expect(exhibit.judgingSchedule.any((j) => j.dates.isNotEmpty), isTrue);
  });

  test('a shared barn keeps all its animal types', () async {
    final data = await FairRepository().load();
    // The Sheep & Poultry Barn houses multiple exhibits sharing one building.
    final shared = data.livestockByBuildingId.values
        .firstWhere((list) => list.length > 1, orElse: () => const []);
    expect(shared.length, greaterThan(1),
        reason: 'a barn with multiple animal types should keep them all');
  });
}

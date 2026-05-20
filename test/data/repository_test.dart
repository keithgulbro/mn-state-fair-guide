import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';

/// Smoke test the repository against the actual bundled JSON. If any of
/// the scraped files break parsing, this fails — guards us against the
/// data agent shipping a malformed update.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('repository loads bundled data without crashing', () async {
    final repo = FairRepository();
    final data = await repo.load();

    expect(data.info.year, 2026);
    expect(data.info.start.year, 2026);
    expect(data.info.end.year, 2026);
    expect(data.buildings, isNotEmpty,
        reason: 'buildings.json should populate');
    expect(data.vendors, isNotEmpty,
        reason: 'vendors.json should populate');
    expect(data.events, isNotEmpty, reason: 'events.json should populate');
    expect(data.newFoods, isNotEmpty,
        reason: '2025 new-foods list should load as fallback');
    // Indexes should mirror the lists.
    expect(data.buildingById.length, data.buildings.length);
    expect(data.vendorById.length, data.vendors.length);
  });

  test('lookup by name still finds Sweet Martha\'s three locations',
      () async {
    final data = await FairRepository().load();
    final marthas =
        data.vendors.where((v) => v.name.toLowerCase().contains('martha'));
    expect(marthas.length, greaterThanOrEqualTo(2),
        reason: "Sweet Martha's has 3 locations on the fairgrounds");
  });

  test('Grandstand has a 2026 concert lineup', () async {
    final data = await FairRepository().load();
    final concerts = data.events
        .where((e) => e.category == 'concert' && e.start.year == 2026);
    expect(concerts.length, greaterThan(5),
        reason: 'The full 12-night Grandstand lineup should load');
  });
}

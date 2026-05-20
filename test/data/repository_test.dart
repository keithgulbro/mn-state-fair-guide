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
    // Buildings should exist after the scraper populates them.
    expect(data.buildings, isNotEmpty);
    // Indexes should mirror the lists.
    expect(data.buildingById.length, data.buildings.length);
  });
}

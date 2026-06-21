import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mn_state_fair/data/models/building.dart';
import 'package:mn_state_fair/data/models/fair_info.dart';
import 'package:mn_state_fair/data/models/livestock_exhibit.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';
import 'package:mn_state_fair/services/intent_engine.dart';

/// The animals intent is powered by the loaded livestock exhibits.
void main() {
  FairData fixture() {
    final cattleBarn = Building(
      id: 'cattle-barn',
      name: 'Cattle Barn',
      category: 'livestock',
      description: 'Houses the dairy and beef cattle.',
      location: const LatLng(44.97811, -93.17633),
    );
    final rabbitPoultry = Building(
      id: 'rabbit-poultry',
      name: 'Rabbit & Poultry Barn',
      category: 'livestock',
      description: 'Chickens, ducks, turkeys and rabbits.',
      location: const LatLng(44.97905, -93.17448),
    );
    return FairData(
      info: FairInfo.fallback(),
      buildings: [cattleBarn, rabbitPoultry],
      vendors: const [],
      events: const [],
      newFoods: const [],
      livestock: [
        LivestockExhibit(
          id: 'beef-cattle',
          animalType: 'beef cattle',
          buildingId: 'cattle-barn',
          description: 'Beef breeds.',
          breeds: const ['Angus', 'Hereford', 'Charolais'],
          judgingSchedule: [
            JudgingEntry(eventName: '4-H Beef Show', dates: [
              DateTime(2026, 8, 27),
              DateTime(2026, 8, 30),
            ]),
          ],
          funFacts: const ['A grown bull can weigh over 2,000 pounds.'],
        ),
        const LivestockExhibit(
          id: 'chickens',
          animalType: 'chicken',
          buildingId: 'rabbit-poultry',
          description: 'Exhibition chickens.',
          breeds: ['Plymouth Rock', 'Leghorn', 'Silkie'],
          funFacts: ['Hens can lay an egg roughly once a day.'],
        ),
      ],
    );
  }

  late IntentEngine engine;
  setUp(() => engine = IntentEngine(fixture()));

  test('"where are the chickens" routes to the animals intent + their barn',
      () {
    final r = engine.resolve('where are the chickens');
    expect(r.kind, IntentKind.animals);
    expect(r.richAnswer.toLowerCase(), contains('rabbit & poultry'));
    expect(r.richAnswer.toLowerCase(), contains('leghorn'));
    // Offers a show-on-map action to that barn.
    expect(r.actions.any((a) => a.kind == 'show_on_map'), isTrue);
  });

  test('"beef cattle breeds" surfaces the cattle barn breeds + show date', () {
    final r = engine.resolve('beef cattle breeds');
    expect(r.kind, IntentKind.animals);
    expect(r.richAnswer, contains('Angus'));
    expect(r.richAnswer.toLowerCase(), contains('beef show'));
  });

  test('"what animals are at the fair" gives a roundup by barn', () {
    final r = engine.resolve('what animals are at the fair');
    expect(r.kind, IntentKind.animals);
    expect(r.richAnswer.toLowerCase(), contains('cattle barn'));
    expect(r.richAnswer.toLowerCase(), contains('rabbit & poultry'));
  });

  test('a food query is not hijacked by the animals intent', () {
    // "pork chop on a stick" must not route to animals.
    final r = engine.resolve('pork chop on a stick');
    expect(r.kind, isNot(IntentKind.animals));
  });
}

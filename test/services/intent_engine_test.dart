import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mn_state_fair/core/constants/fair_constants.dart';
import 'package:mn_state_fair/data/models/building.dart';
import 'package:mn_state_fair/data/models/event.dart';
import 'package:mn_state_fair/data/models/fair_info.dart';
import 'package:mn_state_fair/data/models/new_food.dart';
import 'package:mn_state_fair/data/models/vendor.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';
import 'package:mn_state_fair/services/intent_engine.dart';

/// Builds a deterministic [FairData] fixture for intent-engine tests.
///
/// We intentionally don't read JSON here — the actual JSON shapes are
/// covered in `test/data/repository_test.dart`. These fixtures focus on
/// "given this universe of buildings/vendors, does the engine resolve
/// utterances correctly?" without coupling to data-agent updates.
FairData _fixture() {
  final foodBuilding = Building(
    id: 'food-building',
    name: 'Food Building',
    category: 'food',
    description:
        'The historic food hall on Underwood Street with dozens of vendors '
        'including Sweet Martha\'s Cookies and Tom Thumb Mini Donuts.',
    location: const LatLng(44.9805, -93.1700),
    altNames: const ['Food Hall'],
  );
  final cattleBarn = Building(
    id: 'cattle-barn',
    name: 'Cattle Barn',
    category: 'livestock',
    description: 'A massive 1920 brick barn that houses 1,000 cattle.',
    location: const LatLng(44.9792, -93.1727),
    altNames: const ['Dairy Barn'],
  );
  final restroom = Building(
    id: 'restroom-cosgrove',
    name: 'Cosgrove Restroom',
    category: 'restroom',
    description: 'Public restroom near Cosgrove & Carnes.',
    location: const LatLng(44.9806, -93.1697),
  );
  final firstAid = Building(
    id: 'first-aid-north',
    name: 'North First Aid Station',
    category: 'firstaid',
    description: 'Staffed first-aid station with EMTs on duty.',
    location: const LatLng(44.9818, -93.1685),
  );
  final mob = Building(
    id: 'miracle-of-birth',
    name: 'CHS Miracle of Birth Center',
    category: 'livestock',
    description:
        'Watch baby calves, lambs, goats, and piglets being born during the fair.',
    location: const LatLng(44.9792, -93.1712),
  );
  final lostFound = Building(
    id: 'lost-and-found',
    name: 'Lost & Found',
    category: 'info',
    description: "Where your lost keys and phones end up.",
    location: const LatLng(44.9806, -93.1697),
    altNames: const ['Lost and found'],
  );
  final adaParking = Building(
    id: 'accessible-parking-como',
    name: 'Accessible Parking (Como Lot)',
    category: 'parking',
    description: 'ADA parking near the Como Ave gate.',
    location: const LatLng(44.9824, -93.1735),
    altNames: const ['Accessible parking', 'ADA parking'],
    wheelchairAccessible: true,
  );

  final marthasFar = Vendor(
    id: 'sweet-marthas-far',
    franchiseId: 'sweet-marthas',
    name: 'Sweet Martha\'s Cookie Jar (Grandstand)',
    category: 'food',
    subcategory: 'sweet',
    location: const LatLng(44.9760, -93.1715),
    locationDescription: 'Near the Grandstand',
    nearestBuildingId: null,
    signatureItem: 'Chocolate Chip Cookies',
    keywords: const ['cookies', 'chocolate chip', 'martha'],
    menu: const [
      MenuItem(name: 'Bucket of Cookies', priceCents: 1500, tags: ['cookie']),
    ],
  );
  final marthasNear = Vendor(
    id: 'sweet-marthas-foodbldg',
    franchiseId: 'sweet-marthas',
    name: 'Sweet Martha\'s Cookies (Food Building)',
    category: 'food',
    subcategory: 'sweet',
    location: const LatLng(44.9806, -93.1700),
    locationDescription: 'Inside the Food Building',
    nearestBuildingId: 'food-building',
    signatureItem: 'Chocolate Chip Cookies',
    keywords: const ['cookies', 'chocolate chip', 'martha'],
    menu: const [
      MenuItem(name: 'Bucket of Cookies', priceCents: 1500, tags: ['cookie']),
    ],
  );
  final grannys = Vendor(
    id: 'grannys-kitchen',
    name: 'Granny\'s Kitchen',
    category: 'food',
    subcategory: 'fried',
    location: const LatLng(44.9800, -93.1720),
    locationDescription: 'Dan Patch Ave',
    signatureItem: 'Deep Fried Twinkies',
    keywords: const ['twinkie', 'fried'],
    menu: const [
      MenuItem(
        name: 'Deep Fried Twinkie',
        priceCents: 700,
        tags: ['fried', 'sweet'],
      ),
    ],
  );

  final concertOpening = FairEvent(
    id: 'concert-opening',
    name: 'Bonnie Raitt: Live 2026',
    category: 'concert',
    start: DateTime(2026, 8, 27, 19, 0),
    end: DateTime(2026, 8, 27, 22, 30),
    description: 'Bonnie Raitt opens the Grandstand season.',
    buildingId: 'grandstand',
    priceRange: r'$46 - $99.25',
  );

  final newFood1 = NewFood(
    id: 'caprese-curds',
    name: 'Caprese Curds',
    vendorId: 'grannys-kitchen',
    description: 'Italian-seasoned cheese curds.',
    priceCents: 1000,
    tags: const ['fried', 'cheese', 'new_2025'],
  );
  final newFood2 = NewFood(
    id: 'bison-meatball-sub',
    name: 'Bison Meatball Sub',
    vendorId: 'grannys-kitchen',
    description: 'Bison and bacon meatballs.',
    priceCents: 1200,
    tags: const ['savory', 'meat', 'new_2025'],
  );

  return FairData(
    info: FairInfo.fallback(),
    buildings: [
      foodBuilding,
      cattleBarn,
      restroom,
      firstAid,
      mob,
      lostFound,
      adaParking,
    ],
    vendors: [marthasFar, marthasNear, grannys],
    events: [concertOpening],
    newFoods: [newFood1, newFood2],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('IntentEngine', () {
    late IntentEngine engine;
    setUp(() {
      engine = IntentEngine(_fixture());
    });

    test("closest sweet martha's picks the nearest of multiple branches",
        () {
      final result = engine.resolve(
        "where's the closest sweet martha's",
        userLocation: FairConstants.fairCenter,
      );
      expect(result.kind, IntentKind.findVendor);
      expect(result.entities, isNotEmpty);
      final first = result.entities.first as Vendor;
      // Of the two branches, the Food Building one (44.9806, -93.1700) is
      // closer to the fair center (44.9806, -93.1697) than the Grandstand
      // location (44.9760, -93.1715).
      expect(first.id, 'sweet-marthas-foodbldg');
      expect(result.actions.any((a) => a.kind == 'show_on_map'), isTrue);
      expect(result.actions.any((a) => a.kind == 'open_directions'), isTrue);
      expect(result.confidence, greaterThan(0.3));
    });

    test('"where can i get cookies" routes to a cookie vendor', () {
      // Spec allows either kind here — we just need a vendor whose
      // signature item mentions cookies.
      final result = engine.resolve(
        'where can i get cookies',
        userLocation: FairConstants.fairCenter,
      );
      expect(result.kind, anyOf(IntentKind.findVendor, IntentKind.findFood));
      final vendor = result.entities.whereType<Vendor>().first;
      expect(
        vendor.signatureItem?.toLowerCase().contains('cookie') ?? false,
        isTrue,
      );
    });

    test('"deep fried twinkie" identifies the specific menu item', () {
      final result = engine.resolve(
        'where can I get a deep fried twinkie',
        userLocation: FairConstants.fairCenter,
      );
      expect(result.kind, IntentKind.findFood);
      // First entity should be the vendor that sells twinkies.
      final first = result.entities.first as Vendor;
      expect(first.id, 'grannys-kitchen');
      expect(result.spokenAnswer.toLowerCase(), contains('twinkie'));
    });

    test("\"where's the cattle barn\" resolves to a building", () {
      final result = engine.resolve(
        "where's the cattle barn",
        userLocation: FairConstants.fairCenter,
      );
      expect(result.kind, IntentKind.findBuilding);
      final first = result.entities.first as Building;
      expect(first.id, 'cattle-barn');
    });

    test("\"what's new this year\" returns new-food entities", () {
      final result = engine.resolve("what's new this year");
      expect(result.kind, IntentKind.newFoods);
      expect(result.entities, isNotEmpty);
      expect(result.entities.first, isA<NewFood>());
    });

    test('"where\'s the bathroom" returns a restroom intent', () {
      final result = engine.resolve(
        "where's the bathroom",
        userLocation: FairConstants.fairCenter,
      );
      expect(result.kind, IntentKind.bathroomNearby);
      final first = result.entities.first as Building;
      expect(first.id, 'restroom-cosgrove');
    });

    test('"i need first aid" returns a firstAid intent', () {
      final result = engine.resolve(
        'i need first aid',
        userLocation: FairConstants.fairCenter,
      );
      expect(result.kind, IntentKind.firstAidNearby);
      final first = result.entities.first as Building;
      expect(first.id, 'first-aid-north');
    });

    test('"any concerts tonight" resolves to the opening concert before fair',
        () {
      final result = engine.resolve('any concerts tonight');
      expect(result.kind, IntentKind.whensTheConcert);
      final first = result.entities.first as FairEvent;
      expect(first.name, contains('Bonnie Raitt'));
      // Before the fair starts, the engine should call that out.
      expect(result.spokenAnswer.toLowerCase(), contains('opening'));
    });

    test('"what time does the fair open" returns hours intent', () {
      final result = engine.resolve('what time does the fair open');
      expect(result.kind, IntentKind.askFairHours);
      expect(result.richAnswer, contains('Daily hours'));
    });

    test('unknown utterance yields the search-instead fallback', () {
      final result = engine.resolve('teleport me to the moon');
      expect(result.kind, IntentKind.unknown);
      expect(result.confidence, lessThan(0.3));
      expect(result.actions.first.kind, 'search_instead');
    });

    test('empty utterance is treated as unknown', () {
      final result = engine.resolve('');
      expect(result.kind, IntentKind.unknown);
    });

    test('"where can my kid see baby animals" routes to Miracle of Birth',
        () {
      final result = engine.resolve(
        'where can my kid see baby animals',
        userLocation: FairConstants.fairCenter,
      );
      expect(result.kind, IntentKind.babyAnimals);
      final first = result.entities.first as Building;
      expect(first.id, 'miracle-of-birth');
    });

    test('"i lost my keys" routes to Lost & Found', () {
      final result = engine.resolve(
        'i lost my keys',
        userLocation: FairConstants.fairCenter,
      );
      expect(result.kind, IntentKind.lostAndFound);
      final first = result.entities.first as Building;
      expect(first.id, 'lost-and-found');
    });

    test("\"where's accessible parking\" routes to ADA lot", () {
      final result = engine.resolve(
        "where's accessible parking",
        userLocation: FairConstants.fairCenter,
      );
      expect(result.kind, IntentKind.accessibleParking);
      final first = result.entities.first as Building;
      expect(first.id, 'accessible-parking-como');
    });

    test('"where do i see bonnie raitt" resolves to her concert', () {
      final result = engine.resolve(
        'where do i see bonnie raitt',
        userLocation: FairConstants.fairCenter,
      );
      expect(result.kind, IntentKind.whensTheConcert);
      final first = result.entities.first as FairEvent;
      expect(first.name, contains('Bonnie Raitt'));
    });

    test('"is the fair open right now" routes to fair hours', () {
      final result = engine.resolve('is the fair open right now');
      expect(result.kind, IntentKind.askFairHours);
    });

    test('"where can i sit down" routes to restBreak', () {
      final result = engine.resolve(
        'where can i sit down',
        userLocation: FairConstants.fairCenter,
      );
      expect(result.kind, IntentKind.restBreak);
    });

    test('proximity sort changes the winner when user location moves', () {
      // From the Grandstand corner, the "far" Sweet Martha's at the
      // Grandstand should now be the closest. This guards against a
      // hard-coded winner.
      final result = engine.resolve(
        "where's the closest sweet martha's",
        userLocation: const LatLng(44.9760, -93.1715),
      );
      final first = result.entities.first as Vendor;
      expect(first.id, 'sweet-marthas-far');
    });
  });

  group('IntentEngine against real bundled data', () {
    test('engine constructs without crashing on real FairData', () async {
      // Sanity check: even with whatever the data agent has shipped, the
      // engine must instantiate and handle a benign query without throwing.
      final repo = FairRepository();
      final data = await repo.load();
      final engine = IntentEngine(data);
      final result = engine.resolve('hello');
      expect(result, isNotNull);
      expect(result.kind, anyOf(IntentKind.smalltalk, IntentKind.unknown));
    });
  });
}

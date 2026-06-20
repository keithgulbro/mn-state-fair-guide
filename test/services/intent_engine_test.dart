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

    test('distress / quiet-space phrasing routes to restBreak', () {
      // The restBreak resolver already surfaces quiet/sensory spaces, but the
      // routing regex used to only match "sit/rest/tired/bench". A panicking,
      // overstimulated, or ESL visitor types the words below — they must reach
      // the same lifeline, not fall through to the search-instead fallback.
      for (final phrase in const [
        "i'm overwhelmed",
        'where is a quiet space',
        'it is too loud',
        'too many people',
        'i need somewhere quiet',
        'i feel a panic attack',
        'sensory room',
        'i need to calm down',
      ]) {
        final result = engine.resolve(
          phrase,
          userLocation: FairConstants.fairCenter,
        );
        expect(result.kind, IntentKind.restBreak,
            reason: '"$phrase" should route to restBreak');
      }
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

    // -------------------------------------------------------------------------
    // Extended fixture with extra buildings/vendors for intents that need them
    // -------------------------------------------------------------------------

    FairData _extendedFixture() {
      final base = _fixture();

      // Nursing room
      final nursingPavilion = Building(
        id: 'nursing-room-warner',
        name: "Nursing Mothers' Pavilion",
        category: 'info',
        description: 'Private nursing rooms with rockers near Warner Coliseum.',
        location: const LatLng(44.9795, -93.1710),
        nursingRoom: true,
      );

      // Family restroom with changing table (description contains keywords)
      final familyRestroom = Building(
        id: 'family-restroom-main',
        name: 'Family Restroom (Main Gate)',
        category: 'restroom',
        description: 'Family restroom with changing table near the main gate.',
        location: const LatLng(44.9808, -93.1695),
      );

      // ATM
      final atm = Building(
        id: 'atm-gate5',
        name: 'ATM – Gate 5 Plaza',
        category: 'atm',
        description: 'Cash machine at the Gate 5 plaza.',
        location: const LatLng(44.9812, -93.1690),
      );

      // Kidway
      final kidway = Building(
        id: 'kidway',
        name: 'Kidway',
        category: 'kidway',
        description: 'Pint-sized carnival rides for young children.',
        location: const LatLng(44.9800, -93.1705),
      );

      // Grandstand + a Gate so closestGateToGrandstand can compute real data
      final grandstand = Building(
        id: 'grandstand',
        name: 'Grandstand',
        category: 'concert',
        description: 'The legendary Grandstand concert venue.',
        location: const LatLng(44.9765, -93.1715),
      );
      final gate5 = Building(
        id: 'gate-5',
        name: 'Gate 5 (Snelling & Como)',
        category: 'gate',
        description: 'Main Snelling Ave entry, closest to the Grandstand.',
        location: const LatLng(44.9770, -93.1690),
      );

      // Water fountain / refill station — description mentions "water bottle refill"
      final waterStation = Building(
        id: 'water-dnr',
        name: 'DNR Building',
        category: 'exhibit',
        description:
            'DNR exhibit hall with a water bottle refill station near the pond.',
        location: const LatLng(44.9802, -93.1720),
      );

      // Beer vendor
      final beerVendor = Vendor(
        id: 'summit-beer-garden',
        name: 'Summit Beer Garden',
        category: 'drink',
        subcategory: 'beer',
        location: const LatLng(44.9806, -93.1700),
        locationDescription: 'Dan Patch Ave',
        keywords: const ['beer', 'craft', 'summit', 'ipa'],
        menu: const [],
      );

      // Cocktail vendor
      final cocktailVendor = Vendor(
        id: 'fair-bar',
        name: 'The Fair Bar',
        category: 'drink',
        subcategory: 'cocktail',
        location: const LatLng(44.9803, -93.1700),
        locationDescription: 'Carnes Ave',
        keywords: const ['cocktail', 'bar', 'margarita', 'mixed drink'],
        menu: const [],
      );

      // Wine vendor
      final wineVendor = Vendor(
        id: 'mn-wine',
        name: 'Minnesota Wine Garden',
        category: 'drink',
        subcategory: 'wine',
        location: const LatLng(44.9804, -93.1702),
        locationDescription: 'Judson Ave',
        keywords: const ['wine', 'rosé', 'tasting'],
        menu: const [],
      );

      // On-a-stick vendor
      final stickVendor = Vendor(
        id: 'pronto-pup',
        name: 'Pronto Pup',
        category: 'food',
        subcategory: 'on_a_stick',
        location: const LatLng(44.9801, -93.1701),
        locationDescription: 'Dan Patch Ave',
        keywords: const ['corn dog', 'stick'],
        menu: const [
          MenuItem(name: 'Corn Dog', priceCents: 600, tags: ['on_a_stick']),
        ],
      );

      // Vegetarian vendor
      final vegVendor = Vendor(
        id: 'green-scene',
        name: 'The Green Scene',
        category: 'food',
        subcategory: 'vegetarian',
        location: const LatLng(44.9807, -93.1699),
        locationDescription: 'Underwood St',
        keywords: const ['vegetarian', 'vegan', 'plant-based'],
        menu: const [
          MenuItem(
              name: 'Veggie Wrap',
              priceCents: 1100,
              tags: ['vegetarian', 'vegan']),
        ],
      );

      // Gluten-free vendor
      final gfVendor = Vendor(
        id: 'gf-bites',
        name: 'GF Bites',
        category: 'food',
        subcategory: 'gluten_free',
        location: const LatLng(44.9805, -93.1698),
        locationDescription: 'Lee Ave',
        keywords: const ['gluten free', 'celiac', 'wheat free'],
        menu: const [
          MenuItem(
              name: 'GF Cookie', priceCents: 500, tags: ['gluten_free']),
        ],
      );

      // Parking lot (non-ADA) for parkingInfo
      final parkingLot = Building(
        id: 'parking-snelling',
        name: 'Snelling Main Parking',
        category: 'parking',
        description: 'Paid parking lot at Gate 5 on Snelling Ave.',
        location: const LatLng(44.9820, -93.1670),
        wheelchairAccessible: false,
      );

      // 4-H building
      final fourHBuilding = Building(
        id: '4h-building',
        name: '4-H Building',
        category: 'exhibit',
        description: '4-H exhibits and Erickson Stage performances.',
        location: const LatLng(44.9800, -93.1695),
      );

      return FairData(
        info: base.info,
        buildings: [
          ...base.buildings,
          nursingPavilion,
          familyRestroom,
          atm,
          kidway,
          grandstand,
          gate5,
          waterStation,
          parkingLot,
          fourHBuilding,
        ],
        vendors: [
          ...base.vendors,
          beerVendor,
          cocktailVendor,
          wineVendor,
          stickVendor,
          vegVendor,
          gfVendor,
        ],
        events: base.events,
        newFoods: base.newFoods,
      );
    }

    // -------------------------------------------------------------------------
    group('untested intents', () {
      late IntentEngine ext;
      setUp(() => ext = IntentEngine(_extendedFixture()));

      // smalltalk
      test('"hello" resolves to smalltalk', () {
        expect(
          ext.resolve('hello', userLocation: FairConstants.fairCenter).kind,
          IntentKind.smalltalk,
        );
      });

      test('"hi there" resolves to smalltalk', () {
        expect(
          ext.resolve('hi there', userLocation: FairConstants.fairCenter).kind,
          IntentKind.smalltalk,
        );
      });

      test('"thanks" resolves to smalltalk', () {
        expect(
          ext.resolve('thanks', userLocation: FairConstants.fairCenter).kind,
          IntentKind.smalltalk,
        );
      });

      // nursingRoom
      test('"where is the nursing room" resolves to nursingRoom', () {
        final r = ext.resolve('where is the nursing room',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.nursingRoom);
        expect(r.entities.first, isA<Building>());
        expect((r.entities.first as Building).id, 'nursing-room-warner');
      });

      test('"where can I breastfeed" resolves to nursingRoom', () {
        expect(
          ext
              .resolve('where can I breastfeed',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.nursingRoom,
        );
      });

      test('"lactation room" resolves to nursingRoom', () {
        expect(
          ext
              .resolve('lactation room', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.nursingRoom,
        );
      });

      // changingTable
      test('"where is a changing table" resolves to changingTable', () {
        final r = ext.resolve('where is a changing table',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.changingTable);
        expect(r.entities, isNotEmpty);
      });

      test('"diaper change" resolves to changingTable', () {
        expect(
          ext
              .resolve('diaper change', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.changingTable,
        );
      });

      test('"family restroom" resolves to changingTable', () {
        expect(
          ext
              .resolve('family restroom',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.changingTable,
        );
      });

      // waterFountain
      test('"water fountain" resolves to waterFountain', () {
        final r = ext.resolve('water fountain',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.waterFountain);
        // The DNR building description mentions "water bottle refill"
        // so the data-backed branch should fire and return an entity.
        expect(r.entities, isNotEmpty);
        expect((r.entities.first as Building).id, 'water-dnr');
      });

      test('"refill water bottle" resolves to waterFountain', () {
        expect(
          ext
              .resolve('refill water bottle',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.waterFountain,
        );
      });

      test('"drinking water" resolves to waterFountain', () {
        expect(
          ext
              .resolve('drinking water', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.waterFountain,
        );
      });

      // atmNearby — base fixture has no ATM building, test fallback first
      test('"where is the ATM" resolves to atmNearby (fallback, no data)', () {
        final baseEngine = IntentEngine(_fixture());
        expect(
          baseEngine
              .resolve('where is the ATM',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.atmNearby,
        );
      });

      test('"cash machine" resolves to atmNearby with entity in extended data',
          () {
        final r = ext.resolve('cash machine',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.atmNearby);
        expect(r.entities.first, isA<Building>());
        expect((r.entities.first as Building).id, 'atm-gate5');
      });

      test('"I need cash" resolves to atmNearby', () {
        expect(
          ext
              .resolve('I need cash', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.atmNearby,
        );
      });

      // kidwayRide — base fixture has no kidway, test fallback + ext data
      test('"kidway" resolves to kidwayRide (fallback, no building data)', () {
        final baseEngine = IntentEngine(_fixture());
        expect(
          baseEngine
              .resolve('kidway', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.kidwayRide,
        );
      });

      test('"rides for toddlers" resolves to kidwayRide', () {
        expect(
          ext
              .resolve('rides for toddlers',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.kidwayRide,
        );
      });

      test('"best ride for a 4 year old" resolves to kidwayRide with entity',
          () {
        final r = ext.resolve('best ride for a 4 year old',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.kidwayRide);
        expect(r.entities, isNotEmpty);
        expect((r.entities.first as Building).id, 'kidway');
      });

      // closestGateToGrandstand
      test(
          '"closest gate to the grandstand" resolves and returns gate entity',
          () {
        final r = ext.resolve('closest gate to the grandstand',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.closestGateToGrandstand);
        expect(r.entities, isNotEmpty);
        expect((r.entities.first as Building).id, 'gate-5');
      });

      test('"park for tonight\'s show" resolves to closestGateToGrandstand',
          () {
        expect(
          ext
              .resolve("park for tonight's show",
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.closestGateToGrandstand,
        );
      });

      test(
          'closestGateToGrandstand fallback still returns correct intent '
          'when no gate data', () {
        final baseEngine = IntentEngine(_fixture());
        expect(
          baseEngine
              .resolve('closest gate to the grandstand',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.closestGateToGrandstand,
        );
      });

      // findBeer
      test('"craft beer near me" resolves to findBeer', () {
        final r = ext.resolve('craft beer near me',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.findBeer);
        expect(r.entities, isNotEmpty);
        expect((r.entities.first as Vendor).id, 'summit-beer-garden');
      });

      test('"where can I get a beer" resolves to findBeer', () {
        expect(
          ext
              .resolve('where can I get a beer',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.findBeer,
        );
      });

      // findCocktail
      test('"cocktails" resolves to findCocktail', () {
        final r =
            ext.resolve('cocktails', userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.findCocktail);
        expect(r.entities, isNotEmpty);
        expect((r.entities.first as Vendor).id, 'fair-bar');
      });

      test('"bar near me" resolves to findCocktail', () {
        expect(
          ext
              .resolve('bar near me', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.findCocktail,
        );
      });

      test('"margarita" resolves to findCocktail', () {
        expect(
          ext
              .resolve('margarita', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.findCocktail,
        );
      });

      // findWine
      test('"where is the wine bar" resolves to findWine', () {
        final r = ext.resolve('where is the wine bar',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.findWine);
        expect(r.entities, isNotEmpty);
        expect((r.entities.first as Vendor).id, 'mn-wine');
      });

      test('"wine tasting" resolves to findWine', () {
        expect(
          ext
              .resolve('wine tasting', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.findWine,
        );
      });

      // foodOnAStick
      test('"food on a stick" resolves to foodOnAStick', () {
        final r = ext.resolve('food on a stick',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.foodOnAStick);
        expect(r.entities, isNotEmpty);
        expect((r.entities.first as Vendor).id, 'pronto-pup');
      });

      test('"what\'s on a stick" resolves to foodOnAStick', () {
        expect(
          ext
              .resolve("what's on a stick",
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.foodOnAStick,
        );
      });

      test('"food on a stick" fallback when no tagged vendors', () {
        final baseEngine = IntentEngine(_fixture());
        expect(
          baseEngine
              .resolve('food on a stick',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.foodOnAStick,
        );
      });

      // scooterRental
      test('"rent a scooter" resolves to scooterRental', () {
        expect(
          ext
              .resolve('rent a scooter', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.scooterRental,
        );
      });

      test('"mobility scooter rental" resolves to scooterRental', () {
        expect(
          ext
              .resolve('mobility scooter rental',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.scooterRental,
        );
      });

      test('scooterRental response mentions e-scooter restriction', () {
        final r = ext.resolve('rent a scooter',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.scooterRental);
        expect(r.richAnswer.toLowerCase(), contains('e-scooter'));
      });

      // strollerParking
      test('"stroller parking" resolves to strollerParking', () {
        expect(
          ext
              .resolve('stroller parking',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.strollerParking,
        );
      });

      test('"where do I park my stroller" resolves to strollerParking', () {
        expect(
          ext
              .resolve('where do I park my stroller',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.strollerParking,
        );
      });

      test('strollerParking response reassures strollers are welcome', () {
        final r = ext.resolve('stroller parking',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.strollerParking);
        expect(r.richAnswer.toLowerCase(), contains('welcome'));
      });

      // vegetarianFood
      test('"vegetarian options" resolves to vegetarianFood', () {
        final r = ext.resolve('vegetarian options',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.vegetarianFood);
        expect(r.entities, isNotEmpty);
        expect((r.entities.first as Vendor).id, 'green-scene');
      });

      test('"vegan food" resolves to vegetarianFood', () {
        expect(
          ext
              .resolve('vegan food', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.vegetarianFood,
        );
      });

      test('"plant-based" resolves to vegetarianFood', () {
        expect(
          ext
              .resolve('plant-based', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.vegetarianFood,
        );
      });

      // glutenFreeFood
      test('"gluten free food" resolves to glutenFreeFood', () {
        final r = ext.resolve('gluten free food',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.glutenFreeFood);
        expect(r.entities, isNotEmpty);
        expect((r.entities.first as Vendor).id, 'gf-bites');
      });

      test('"celiac" resolves to glutenFreeFood', () {
        expect(
          ext.resolve('celiac', userLocation: FairConstants.fairCenter).kind,
          IntentKind.glutenFreeFood,
        );
      });

      test('"no gluten" resolves to glutenFreeFood', () {
        expect(
          ext
              .resolve('no gluten', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.glutenFreeFood,
        );
      });

      // parkingInfo
      test('"where can I park" resolves to parkingInfo', () {
        expect(
          ext
              .resolve('where can I park',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.parkingInfo,
        );
      });

      test('"parking cost" resolves to parkingInfo', () {
        expect(
          ext
              .resolve('parking cost', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.parkingInfo,
        );
      });

      test('parkingInfo response lists lot prices', () {
        final r = ext.resolve('where can I park',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.parkingInfo);
        expect(r.richAnswer, contains('\$25'));
      });

      // parkAndRide
      test('"free park and ride" resolves to parkAndRide', () {
        expect(
          ext
              .resolve('free park and ride',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.parkAndRide,
        );
      });

      test('"bus to the fair" resolves to parkAndRide', () {
        expect(
          ext
              .resolve('bus to the fair',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.parkAndRide,
        );
      });

      test('"shuttle to the fair" resolves to parkAndRide', () {
        expect(
          ext
              .resolve('shuttle to the fair',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.parkAndRide,
        );
      });

      test('parkAndRide response mentions Gate 16', () {
        final r = ext.resolve('free park and ride',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.parkAndRide);
        expect(r.richAnswer, contains('Gate 16'));
      });

      // fourHInfo
      test('"where is 4-H" resolves to fourHInfo', () {
        final r = ext.resolve('where is 4-H',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.fourHInfo);
        expect(r.entities, isNotEmpty);
        expect((r.entities.first as Building).id, '4h-building');
      });

      test('"youth livestock" resolves to fourHInfo', () {
        expect(
          ext
              .resolve('youth livestock',
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.fourHInfo,
        );
      });

      test('"4-H building" resolves to fourHInfo with spoken answer', () {
        final r = ext.resolve('4-H building',
            userLocation: FairConstants.fairCenter);
        expect(r.kind, IntentKind.fourHInfo);
        expect(r.spokenAnswer.toLowerCase(), contains('4-h'));
      });

      // whatsHappening
      test('"what\'s happening today" resolves to whatsHappening', () {
        expect(
          ext
              .resolve("what's happening today",
                  userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.whatsHappening,
        );
      });

      test('"events today" resolves to whatsHappening', () {
        expect(
          ext
              .resolve('events today', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.whatsHappening,
        );
      });

      test('"things to do" resolves to whatsHappening', () {
        expect(
          ext
              .resolve('things to do', userLocation: FairConstants.fairCenter)
              .kind,
          IntentKind.whatsHappening,
        );
      });
    }); // group('untested intents')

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

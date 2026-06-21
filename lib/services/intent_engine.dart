import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../core/constants/fair_constants.dart';
import '../data/models/building.dart';
import '../data/models/event.dart';
import '../data/models/livestock_exhibit.dart';
import '../data/models/new_food.dart';
import '../data/models/vendor.dart';
import '../data/repositories/fair_repository.dart';

/// Categories the assistant understands. New kinds should be added with a
/// matching branch in [IntentEngine.resolve] and an accompanying test case
/// in `test/services/intent_engine_test.dart`.
enum IntentKind {
  findVendor,
  findBuilding,
  findFood,
  whatsHappening,
  whensTheConcert,
  bathroomNearby,
  firstAidNearby,
  newFoods,
  askFairHours,
  smalltalk,
  /// "Where can I sit down" / "I need a break" — rest/seating guidance.
  restBreak,
  /// "I lost my keys / phone / kid" — points to Lost & Found.
  lostAndFound,
  /// "Where's the accessible parking?" — points to ADA parking lots.
  accessibleParking,
  /// "Where can my kid see baby animals?" — points to Miracle of Birth.
  babyAnimals,
  /// "Where's the closest changing table?" / "diaper" / "family restroom".
  /// Returns family restrooms (typically tagged with a nursing space).
  changingTable,
  /// "Where's a nursing room?" / "lactation" / "nurse my baby" — routes
  /// to a building with [Building.nursingRoom] == true.
  nursingRoom,
  /// "Water fountain" / "water bottle filler" / "drinking water" — surfaces
  /// known refill locations across the grounds.
  waterFountain,
  /// "Where's an ATM?" / "cash machine" / "I need cash" — buildings with
  /// category == 'atm'.
  atmNearby,
  /// "Best ride for a 4-year-old" / "kidway" / "toddler rides" — surfaces
  /// the Kidway anchor plus a short list of pint-sized rides.
  kidwayRide,
  /// "Closest gate to the Grandstand" / "where do I park for tonight's
  /// show" — names the nearest gate to the Grandstand by haversine
  /// distance, with a walking-time estimate. Persona-flagged for music
  /// fans who park around the show.
  closestGateToGrandstand,
  /// "Beer near me" / "craft beer" / "IPA" — beer vendors by proximity.
  findBeer,
  /// "Cocktail" / "margarita" / "mixed drink" — cocktail/bar vendors.
  findCocktail,
  /// "Wine" / "rosé" — wine vendors.
  findWine,
  /// "Food on a stick" / "what's on a stick" — the marquee fair food format.
  foodOnAStick,
  /// "Scooter rental" / "mobility scooter" — on-grounds rental locations.
  scooterRental,
  /// "Stroller parking" / "stroller check" — stroller policy + check areas.
  strollerParking,
  /// "Vegetarian" / "vegan" / "plant-based" — dietary food query.
  vegetarianFood,
  /// "Gluten free" / "celiac" — gluten-free food query.
  glutenFreeFood,
  /// "Where to park" / "parking cost" — on-site parking info.
  parkingInfo,
  /// "Park and ride" / "free bus" / "shuttle to fair" — transit hub + P&R.
  parkAndRide,
  /// "4-H" / "4H" / "youth exhibits" / "kids livestock" — routes to the
  /// 4-H Building and surfaces key 4-H events and shows.
  fourHInfo,
  /// "What animals are at the fair" / "where are the chickens / cattle / sheep"
  /// — surfaces the livestock exhibits (breeds, barn, judging) from the data.
  animals,
  unknown,
}

/// A side-effect the UI may carry out after rendering an assistant turn —
/// for example navigating to the map or opening a maps URL for directions.
class AssistantAction {
  const AssistantAction({
    required this.kind,
    required this.label,
    this.targetId,
    this.location,
    this.url,
    this.title,
  });

  /// `show_on_map` | `open_directions` | `open_url` | `open_menu` |
  /// `search_instead` | `add_favorite`
  final String kind;
  final String label;

  /// Stable id (building or vendor) the map view should focus on.
  final String? targetId;

  /// Coordinates the action operates on (directions, map focus).
  final LatLng? location;

  /// External URL to open via `url_launcher`.
  final String? url;

  /// Human-readable name of the destination, used in maps URLs and labels.
  final String? title;
}

class IntentResult {
  const IntentResult({
    required this.kind,
    required this.entities,
    required this.spokenAnswer,
    required this.richAnswer,
    this.actions = const [],
    this.confidence = 1.0,
  });

  /// Convenience for the "we genuinely don't know" branch — keeps the UI
  /// honest by routing the user back to manual search.
  factory IntentResult.unknown(String utterance) => IntentResult(
        kind: IntentKind.unknown,
        entities: const [],
        spokenAnswer:
            "I'm not sure I caught that — try searching for it in Find.",
        richAnswer:
            "I'm not sure how to help with that yet. You can try the Find tab to search the directory.",
        actions: const [
          AssistantAction(kind: 'search_instead', label: 'Search instead'),
        ],
        confidence: 0.0,
      );

  final IntentKind kind;
  final List<Object> entities;
  final String spokenAnswer;
  final String richAnswer;
  final List<AssistantAction> actions;
  final double confidence;
}

/// Deterministic, on-device NLU for the assistant. No external API calls —
/// pattern-matches the utterance against keywords and then queries the
/// already-loaded [FairData]. The shape (utterance → [IntentResult]) is
/// designed so a future remote-LLM path can drop in behind the same API.
class IntentEngine {
  IntentEngine(this.data);

  final FairData data;

  /// Returns the best-effort intent + retrieval for [utterance]. When
  /// [userLocation] is non-null we sort by walking distance; otherwise we
  /// fall back to distance from [FairConstants.fairCenter] so the user
  /// still gets a sensible ordering before granting location permission.
  IntentResult resolve(String utterance, {LatLng? userLocation}) {
    final raw = utterance.trim();
    if (raw.isEmpty) {
      return IntentResult.unknown(raw);
    }
    final text = _normalize(raw);
    final origin = userLocation ?? FairConstants.fairCenter;

    // Order matters — more specific intents are checked first so e.g.
    // "what concerts are happening tonight" routes to whensTheConcert, not
    // the more general whatsHappening branch.
    if (_isFairHours(text)) return _resolveFairHours();
    if (_isFirstAid(text)) return _resolveFirstAid(origin);
    if (_isLost(text)) return _resolveLostAndFound(origin);
    // Parking intents — accessible parking before generic parking so
    // "accessible parking" doesn't fall into the generic branch.
    if (_isAccessibleParking(text)) return _resolveAccessibleParking(origin);
    if (_isParkAndRide(text)) return _resolveParkAndRide();
    if (_isFourH(text)) return _resolveFourH(origin);
    if (_isParkingInfo(text)) return _resolveParkingInfo();
    if (_isBabyAnimals(text)) return _resolveBabyAnimals(origin);
    if (_isAnimals(text)) return _resolveAnimals(text, origin);
    if (_isRestBreak(text)) return _resolveRestBreak(origin);
    if (_isScooterRental(text)) return _resolveScooterRental(origin);
    if (_isStrollerParking(text)) return _resolveStrollerParking();
    // Family / accessibility intents are more specific than the generic
    // bathroom branch — keep them above it so "changing table" doesn't
    // get swallowed by the "restroom" pattern.
    if (_isChangingTable(text)) return _resolveChangingTable(origin);
    if (_isNursingRoom(text)) return _resolveNursingRoom(origin);
    if (_isWaterFountain(text)) return _resolveWaterFountain(origin);
    if (_isAtm(text)) return _resolveAtm(origin);
    if (_isKidwayRide(text)) return _resolveKidwayRide(origin);
    if (_isBathroom(text)) return _resolveBathroom(origin);
    if (_isNewFoods(text)) return _resolveNewFoods();
    // On-a-stick is checked before generic food so "food on a stick"
    // returns the full themed list, not a single item match.
    if (_isOnAStick(text)) return _resolveOnAStick(origin);
    // Dietary queries before generic food so "vegetarian food near me"
    // returns diet-filtered results, not the first item that matches.
    if (_isVegetarian(text)) return _resolveDietaryFood(text, origin, 'vegetarian');
    if (_isGlutenFree(text)) return _resolveDietaryFood(text, origin, 'gluten_free');
    // Beverage intents before generic vendor/food so "beer near me"
    // routes to beer vendors, not a food vendor that sells beer as a side.
    if (_isBeer(text)) return _resolveBeverage(origin, 'beer');
    if (_isCocktail(text)) return _resolveBeverage(origin, 'cocktail');
    if (_isWine(text)) return _resolveBeverage(origin, 'wine');
    // Concert-goer parking takes precedence over the generic concert branch
    // so "park for tonight's show" routes to a gate, not a setlist.
    if (_isClosestGateToGrandstand(text)) {
      return _resolveClosestGateToGrandstand(origin);
    }
    if (_isConcert(text)) return _resolveConcert(text);
    if (_isWhatsHappening(text)) return _resolveWhatsHappening();
    if (_isSmalltalk(text)) return _resolveSmalltalk(text);

    // Specific menu-item / food queries (e.g. "deep fried twinkie") are
    // tried before generic vendor lookups so the answer can name the dish.
    final foodHit = _resolveFood(text, origin);
    if (foodHit != null) return foodHit;

    final eventHit = _resolveEventByName(text);
    if (eventHit != null) return eventHit;

    final vendorHit = _resolveVendor(text, origin);
    if (vendorHit != null) return vendorHit;

    final buildingHit = _resolveBuilding(text, origin);
    if (buildingHit != null) return buildingHit;

    return IntentResult.unknown(raw);
  }

  /// Catches "where do I see Bonnie Raitt" / "when is Weird Al" — utterances
  /// that name a specific performer (or event title) without using any of
  /// the concert keywords. Scans the events list for a name match.
  IntentResult? _resolveEventByName(String text) {
    if (data.events.isEmpty) return null;
    FairEvent? best;
    double bestScore = 0.0;
    for (final e in data.events) {
      final n = _normalize(e.name);
      if (n.isEmpty) continue;
      // Direct phrase match (full event name) is a slam-dunk.
      if (text.contains(n)) {
        return _formatConcertHit(e);
      }
      // Otherwise try token overlap, requiring at least 2 meaningful tokens
      // to avoid matching on the word "live" alone.
      final overlap = _tokenOverlap(text, n);
      if (overlap >= 2 && overlap > bestScore) {
        bestScore = overlap;
        best = e;
      }
    }
    if (best != null) return _formatConcertHit(best);
    return null;
  }

  IntentResult _formatConcertHit(FairEvent e) {
    final building = e.buildingId == null ? null : data.buildingById[e.buildingId];
    final actions = <AssistantAction>[];
    if (e.ticketUrl != null) {
      actions.add(AssistantAction(
        kind: 'open_url',
        label: 'Tickets',
        url: e.ticketUrl,
      ));
    }
    if (building != null) {
      actions.add(AssistantAction(
        kind: 'show_on_map',
        label: 'Show on map',
        targetId: building.id,
        location: building.location,
        title: building.name,
      ));
    }
    final richBuf = StringBuffer('**${e.name}**\n')
      ..writeln('${_formatMonthDay(e.start)} · ${_formatTime(e.start)}');
    if (building != null) richBuf.writeln('at ${building.name}');
    if (e.priceRange != null) richBuf.writeln('\n_Tickets: ${e.priceRange}_');
    if (e.description.isNotEmpty) {
      richBuf.writeln('');
      richBuf.writeln(e.description);
    }
    return IntentResult(
      kind: IntentKind.whensTheConcert,
      entities: [e],
      spokenAnswer:
          '${e.name} is on ${_formatMonthDay(e.start)} at '
          '${_formatTime(e.start)}'
          '${building != null ? ', at ${building.name}' : ''}.',
      richAnswer: richBuf.toString().trimRight(),
      actions: actions,
      confidence: 0.9,
    );
  }

  // ---------------------------------------------------------------------------
  // Intent detectors
  // ---------------------------------------------------------------------------

  static final RegExp _bathroomRe = RegExp(
    r'\b(bathroom|restroom|toilet|potty|wc|loo|washroom|porta\s*potty)\b',
  );

  static final RegExp _firstAidRe = RegExp(
    r'\b(first\s*aid|emergency|medic|nurse|hurt|injur(?:ed|y)|help\s*me|ambulance)\b',
  );

  static final RegExp _hoursRe = RegExp(
    r'\b(open|close|closing|opening|hours?|what\s*time)\b',
  );

  static final RegExp _newFoodsRe = RegExp(
    r"\b(new\s*foods?|what'?s\s*new|new\s*this\s*year|new\s*menu|trying\s*new)\b",
  );

  static final RegExp _concertRe = RegExp(
    r'\b(concert|show|grandstand|band|performing|playing|tonight)\b',
  );

  static final RegExp _happeningRe = RegExp(
    r"\b(what'?s\s*happening|going\s*on|events?\s*today|things?\s*to\s*do|schedule)\b",
  );

  static final RegExp _hiRe = RegExp(
    r'^(hi|hello|hey|howdy|yo|hiya|good\s*(morning|afternoon|evening))\b',
  );

  /// "Lost my keys / phone / wallet / kid", "I can't find", "where is lost
  /// and found", etc. We intentionally don't match "lost in a maze" or
  /// "lost track" — the verb has to come with an object that names a
  /// belonging.
  static final RegExp _lostRe = RegExp(
    r"\b(lost\s+(and\s+found|my|a)|i\s+lost|can'?t\s+find|missing\s+(my|a)|lost\s+(keys?|phone|wallet|purse|bag|kid|child|jacket|hat))\b",
  );

  static final RegExp _accessibleParkingRe = RegExp(
    r'\b((accessible|ada|handicap(?:ped)?|disability|disabled)\s*(parking|lot|spot)|wheelchair\s*(parking|spot)|park(ing)?\s*for\s*(disab|wheelchair|ada))\b',
  );

  /// "Baby animals", "baby calves", "miracle of birth", "newborn".
  static final RegExp _babyAnimalsRe = RegExp(
    r'\b(baby\s*(animal|calf|calves|lamb|piglet|chick|goat|cow)s?|miracle\s*of\s*birth|newborn|kids?\s*see\s*(baby|animals?))\b',
  );

  /// "Where can I sit down", "I need a rest", "tired", "bench" — plus the
  /// distress / sensory phrasing a panicking, overstimulated, or ESL visitor
  /// actually types. All route to [_resolveRestBreak], which surfaces the
  /// geocoded quiet/sensory spaces first and benches as a fallback.
  static final RegExp _restBreakRe = RegExp(
    r"\b(sit\s*down|somewhere\s*to\s*sit|seat(ing)?\s*area|rest\s*(area|spot)|i'?m\s*tired|need\s*a\s*(rest|break|seat|sit)|bench|put\s*my\s*feet\s*up|quiet\s*(space|place|room|spot)|calm\s*(space|place|down)|sensory|decompress|overstimulat(ed|ing)|overwhelm(ed|ing)?|too\s*(loud|much|many\s*people|noisy|crowded)|need\s*(somewhere\s*)?quiet|panic(king)?|anxious|anxiety|freaking\s*out|melt\s*down|meltdown)\b",
  );

  /// "Changing table", "diaper", "family restroom", "changing station" —
  /// caregivers needing a flat surface to change a baby. Family restrooms
  /// double as the canonical answer here.
  static final RegExp _changingTableRe = RegExp(
    r'\b(changing\s*(table|station|room)|diaper(?:\s*change)?|family\s*(restroom|bathroom))\b',
  );

  /// "Nursing room", "lactation room", "nurse my baby", "breastfeed".
  /// We deliberately don't match the bare verb "nurse" — it collides with
  /// the first-aid "nurse" keyword.
  static final RegExp _nursingRoomRe = RegExp(
    r"\b(nursing\s*(room|space|mother|pavilion)|lactation(?:\s*room)?|nurse\s*my\s*baby|breast\s*feed|breastfeed(?:ing)?|pump(?:ing)?\s*room)\b",
  );

  /// "Water fountain", "water bottle filler", "drinking water", "refill
  /// my water", "thirsty".
  static final RegExp _waterFountainRe = RegExp(
    r"\b(water\s*(fountain|bottle|refill|filler|station)|drinking\s*(water|fountain)|bottle\s*fill|refill\s*(my\s*)?(water|bottle))\b",
  );

  /// "ATM", "cash machine", "need cash", "where can i get cash". We avoid
  /// matching the standalone word "cash" because it shows up in vendor
  /// names ("cash only") and food chatter.
  static final RegExp _atmRe = RegExp(
    r'\b(atm|cash\s*machine|cashpoint|cash\s*(point|stop)|need\s*cash|get\s*cash|withdraw\s*(money|cash))\b',
  );

  /// "Kidway", "rides for a 4-year-old", "toddler rides", "kid rides",
  /// "little kids rides". We treat anything that combines an age cue
  /// ("4 year old", "toddler", "preschool") with the word "ride" as a
  /// match too.
  static final RegExp _kidwayRideRe = RegExp(
    r'\b(kidway|toddler\s*rides?|kid(?:die)?\s*rides?|rides?\s*for\s*(a\s*)?(toddlers?|preschool|little\s*kid|kid|child|\d+\s*[-\s]*year[-\s]*old)|best\s*rides?\s*for\s*(a\s*)?(4|four|3|three|five|5)\s*[-\s]*year[-\s]*old|little\s*kids?\s*rides?)\b',
  );

  /// "Closest gate to the Grandstand" / "which gate for grandstand" /
  /// "park for tonight's show" — concert-goer parking guidance. Kept
  /// distinct from the generic concert intent so a music fan asking
  /// about parking gets a gate, not a setlist.
  static final RegExp _closestGateToGrandstandRe = RegExp(
    r"\b(closest\s*gate\s*to\s*(the\s*)?grandstand|which\s*gate\s*for\s*(the\s*)?grandstand|gate\s*for\s*the\s*show|grandstand\s*gate|where\s*to\s*park\s*for\s*the\s*show|park\s*for\s*(the\s*)?grandstand|park\s*for\s*tonights?\s*show)\b",
  );

  /// "Beer" / "craft beer" / "IPA" / "lager" / "pint" — not the standalone
  /// word "beer" in a food name context, but a request for beer vendors.
  static final RegExp _beerRe = RegExp(
    r'\b(craft\s*beer|local\s*beer|ipa|lager|pale\s*ale|stout|porter|sour\s*beer|where.*beer|beer\s*(near|close|around)|get\s*a\s*beer|grab\s*a\s*beer)\b',
  );

  /// "Cocktail" / "margarita" / "old fashioned" / "mixed drink" / "bar".
  static final RegExp _cocktailRe = RegExp(
    r'\b(cocktails?|margarita|mojito|old\s*fashioned|mixed\s*drink|craft\s*cocktail|bar\s*near|where.*cocktail|frozen\s*drink|daiquiri|sangria)\b',
  );

  /// "Wine" / "rosé" / "red wine" / "white wine" — wine-specific.
  static final RegExp _wineRe = RegExp(
    r'\b(wine\s*(bar|near|glass)?|ros[ée]|chardonnay|cabernet|pinot|merlot|red\s*wine|white\s*wine|wine\s*tasting)\b',
  );

  /// "Food on a stick" / "what's on a stick" / "on a stick" / "stick food".
  static final RegExp _onAStickRe = RegExp(
    r'\b(food\s*on\s*a\s*stick|on\s*a\s*stick|stick\s*food|what.*stick|things.*stick|everything.*stick)\b',
  );

  /// "Scooter rental" / "rent a scooter" / "mobility scooter" / "electric
  /// scooter" — on-grounds mobility scooter rental only (not personal
  /// e-scooters, which are prohibited on the fairgrounds).
  static final RegExp _scooterRentalRe = RegExp(
    r'\b(scooter\s*(rental|rent|hire)|rent\s*(a\s*)?scooter|mobility\s*scooter|electric\s*wheelchair|power\s*(chair|wheelchair)|where.*rent\s*scooter)\b',
  );

  /// "Stroller parking" / "stroller check" / "where to park my stroller" /
  /// "stroller zone".
  static final RegExp _strollerParkingRe = RegExp(
    r'\b(stroller\s*(parking|check|zone|area|storage|corral)|park\s*(my\s*)?stroller|where.*stroller|stroller\s*drop\s*off)\b',
  );

  /// "Vegetarian" / "vegan" / "plant-based" / "no meat" food queries.
  static final RegExp _vegetarianRe = RegExp(
    r'\b(vegetarian|vegan|plant[\s\-]based|meatless|no\s*meat|veggie\s*(food|option|vendor|eat)|dairy[\s\-]free|egg[\s\-]free)\b',
  );

  /// "Gluten free" / "celiac" / "no wheat" / "gluten-free".
  static final RegExp _glutenFreeRe = RegExp(
    r'\b(gluten[\s\-]free|celiac|no\s*gluten|wheat[\s\-]free|gf\s*(food|option|vendor))\b',
  );

  /// "Where to park" / "how much is parking" / "parking lots" / "fairgrounds
  /// parking" — general parking info, distinct from `accessibleParking`.
  static final RegExp _parkingInfoRe = RegExp(
    r'\b(where\s*(can\s*\w+\s*)?(to\s*)?park|parking\s*(lot|cost|price|fee|near|on\s*site)|how\s*much.*park|fairground\s*parking|on[\s\-]site\s*parking|drive\s+and\s+park|park\s+and\s+walk)\b',
  );

  /// "Park and ride" / "free shuttle" / "free bus to fair" / "transit to
  /// fair" / "metro transit" (context: getting to the fair, not a ride
  /// at the midway).
  static final RegExp _parkAndRideRe = RegExp(
    r'\b(park\s*and\s*ride|free\s*(bus|shuttle|transit)(\s*to\s*(the\s*)?fair)?|shuttle\s*(to|from)\s*(the\s*)?fair|metro\s*transit\s*(to|for|at)\s*(the\s*)?fair|bus\s*(to|from)\s*(the\s*)?fair|transit\s*hub|gate\s*16)\b',
  );

  bool _isBathroom(String t) => _bathroomRe.hasMatch(t);
  bool _isFirstAid(String t) => _firstAidRe.hasMatch(t);
  bool _isFairHours(String t) =>
      _hoursRe.hasMatch(t) && RegExp(r'\b(fair|gates?)\b').hasMatch(t);
  bool _isNewFoods(String t) => _newFoodsRe.hasMatch(t);
  bool _isConcert(String t) => _concertRe.hasMatch(t);
  bool _isWhatsHappening(String t) => _happeningRe.hasMatch(t);
  bool _isSmalltalk(String t) =>
      _hiRe.hasMatch(t) ||
      RegExp(r'\b(thanks?|thank\s*you|cool|nice|awesome)\b').hasMatch(t);
  bool _isLost(String t) => _lostRe.hasMatch(t);
  bool _isAccessibleParking(String t) => _accessibleParkingRe.hasMatch(t);
  bool _isBabyAnimals(String t) => _babyAnimalsRe.hasMatch(t);
  bool _isRestBreak(String t) => _restBreakRe.hasMatch(t);
  bool _isChangingTable(String t) => _changingTableRe.hasMatch(t);
  bool _isNursingRoom(String t) => _nursingRoomRe.hasMatch(t);
  bool _isWaterFountain(String t) => _waterFountainRe.hasMatch(t);
  bool _isAtm(String t) => _atmRe.hasMatch(t);
  bool _isKidwayRide(String t) => _kidwayRideRe.hasMatch(t);
  bool _isClosestGateToGrandstand(String t) =>
      _closestGateToGrandstandRe.hasMatch(t);
  bool _isBeer(String t) => _beerRe.hasMatch(t);
  bool _isCocktail(String t) => _cocktailRe.hasMatch(t);
  bool _isWine(String t) => _wineRe.hasMatch(t);
  bool _isOnAStick(String t) => _onAStickRe.hasMatch(t);
  bool _isScooterRental(String t) => _scooterRentalRe.hasMatch(t);
  bool _isStrollerParking(String t) => _strollerParkingRe.hasMatch(t);
  bool _isVegetarian(String t) => _vegetarianRe.hasMatch(t);
  bool _isGlutenFree(String t) => _glutenFreeRe.hasMatch(t);
  bool _isParkingInfo(String t) => _parkingInfoRe.hasMatch(t);
  bool _isParkAndRide(String t) => _parkAndRideRe.hasMatch(t);

  /// "4-H" / "4H" / "youth livestock" / "purple ribbon" / "share the fun" /
  /// "kids showing animals" — routes to the 4-H Building and events.
  static final RegExp _fourHRe = RegExp(
    r'\b(4[\s\-]?h\b|four[\s\-]h|4h\b|youth\s*(livestock|exhibit|show)|'
    r'purple\s*ribbon|share\s*the\s*fun|junior\s*livestock|youth\s*fair|'
    r'kids\s*(show|livestock)|kemps\s*farm|little\s*farm\s*hands|'
    r'youth\s*(sheep|cattle|swine|poultry|rabbit|llama))\b',
    caseSensitive: false,
  );
  bool _isFourH(String t) => _fourHRe.hasMatch(t);

  /// General animal/livestock queries — "what animals are here", "where are
  /// the cattle/sheep/chickens", "<species> barn/show/breeds". Bare
  /// food-ambiguous words (pig, chicken, duck, turkey) only match with viewing
  /// context (where/see/find/barn/show) so "pork chop" / "corn dog" don't.
  static final RegExp _animalsRe = RegExp(
    r'\b(what\s+animals|see\s+(the\s+)?animals|animal\s+barns?|livestock|'
    r'petting\s*zoo|'
    r'(where|see|find)\b[\w\s]{0,18}\b(cattle|cows?|horses?|sheep|lambs?|'
    r'goats?|pigs?|swine|hogs?|chickens?|hens?|roosters?|ducks?|geese|goose|'
    r'turkeys?|rabbits?|bunn(y|ies)|llamas?|alpacas?|pigeons?|poultry)\b|'
    r'(cattle|horse|sheep|goat|swine|poultry|rabbit|llama|alpaca|chicken|'
    r'duck|turkey|pigeon)s?\s+(show|judging|breeds?|exhibit)|'
    r'\b(horses?|alpacas?|llamas?|cattle|sheep|rabbits?|bunn(y|ies))\b)',
    caseSensitive: false,
  );

  bool _isAnimals(String t) {
    // "where's the <X> barn" / "find the cattle barn" is a building-locate
    // query — let it fall through to the building finder, not the animals
    // roundup. (Text is normalized, so apostrophes are already stripped.)
    final barnLocate = t.contains('barn') &&
        (t.contains('where') ||
            t.contains('find') ||
            t.contains('locate') ||
            t.contains('direction') ||
            t.contains('take me to'));
    return !barnLocate && _animalsRe.hasMatch(t);
  }

  // ---------------------------------------------------------------------------
  // Resolvers
  // ---------------------------------------------------------------------------

  IntentResult _resolveFairHours() {
    final h = data.info.dailyHours;
    final open = _formatHour(h.openHour);
    final close = _formatHour(h.closeHour);
    final start = data.info.start;
    final end = data.info.end;
    // Labor Day (the final day) closes earlier — call it out when known.
    final laborDay = data.info.laborDayHours;
    final laborDayNote = laborDay != null && laborDay.closeHour != h.closeHour
        ? ' Labor Day closes earlier, at ${_formatHour(laborDay.closeHour)}.'
        : '';
    final spoken = 'The fair runs ${_formatMonthDay(start)} '
        'through ${_formatMonthDay(end)}, ${start.year}. '
        'Daily hours are about $open to $close.$laborDayNote';
    final rich = '**Fair dates:** '
        '${_formatMonthDay(start)} – ${_formatMonthDay(end)}, ${start.year}\n\n'
        '**Daily hours:** $open – $close'
        '${laborDayNote.isEmpty ? '' : '\n\n**Labor Day:** $open – ${_formatHour(laborDay!.closeHour)}'}';
    return IntentResult(
      kind: IntentKind.askFairHours,
      entities: const [],
      spokenAnswer: spoken,
      richAnswer: rich,
      actions: [
        AssistantAction(
          kind: 'open_url',
          label: 'Official site',
          url: data.info.officialUrl,
        ),
      ],
      confidence: 0.95,
    );
  }

  IntentResult _resolveFirstAid(LatLng origin) {
    final matches = _buildingsMatching(
      categories: const {'firstaid', 'first_aid'},
      keywords: const ['first aid', 'medical', 'first-aid', 'nurse'],
    );
    if (matches.isEmpty) {
      return const IntentResult(
        kind: IntentKind.firstAidNearby,
        entities: [],
        spokenAnswer:
            'For emergencies, dial 911 right away. First aid stations are '
            "throughout the grounds — flag down any fair staffer and they'll "
            'get you to one fast.',
        richAnswer: '**For emergencies, dial 911.**\n\n'
            'First aid stations are stationed throughout the fairgrounds. '
            'Any fair staffer in a uniform can radio for help.',
        confidence: 0.6,
      );
    }
    final sorted = _sortByDistance(matches, origin);
    final nearest = sorted.first;
    final eta = _walkingEta(origin, nearest.location);
    return IntentResult(
      kind: IntentKind.firstAidNearby,
      entities: sorted.take(3).toList(),
      spokenAnswer:
          'The closest first aid is at ${nearest.name}, about $eta from here. '
          'If this is an emergency, dial 911.',
      richAnswer: '**Closest first aid:** ${nearest.name}\n\n'
          '${nearest.description}\n\n'
          '_About $eta walk._',
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: nearest.id,
          location: nearest.location,
          title: nearest.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: nearest.location,
          title: nearest.name,
        ),
      ],
      confidence: 0.9,
    );
  }

  IntentResult _resolveBathroom(LatLng origin) {
    final matches = _buildingsMatching(
      categories: const {'restroom', 'restrooms'},
      keywords: const ['restroom', 'bathroom', 'toilet'],
    );
    if (matches.isEmpty) {
      return const IntentResult(
        kind: IntentKind.bathroomNearby,
        entities: [],
        spokenAnswer:
            'Restrooms are everywhere on the grounds — usually within a block. '
            'The State Fair map marks each one with a blue dot.',
        richAnswer:
            'Restrooms are stationed roughly every couple of blocks across the '
            'fairgrounds. The official map marks each one.',
        confidence: 0.5,
      );
    }
    final sorted = _sortByDistance(matches, origin);
    final nearest = sorted.first;
    final eta = _walkingEta(origin, nearest.location);
    return IntentResult(
      kind: IntentKind.bathroomNearby,
      entities: sorted.take(5).toList(),
      spokenAnswer:
          'The closest restroom is at ${nearest.name}, about $eta away.',
      richAnswer: '**Closest restroom:** ${nearest.name}\n\n'
          '_About $eta walk._',
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: nearest.id,
          location: nearest.location,
          title: nearest.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: nearest.location,
          title: nearest.name,
        ),
      ],
      confidence: 0.9,
    );
  }

  IntentResult _resolveLostAndFound(LatLng origin) {
    // Try to find a building tagged "lost and found"; otherwise route the
    // user to any info booth as a sensible fallback so they always get
    // *something* on the map instead of a dead-end.
    final lostBuildings = _buildingsMatching(
      categories: const {},
      keywords: const ['lost and found', 'lost & found', 'lost-and-found'],
    );
    final fallback = lostBuildings.isEmpty
        ? _buildingsMatching(
            categories: const {'info'},
            keywords: const ['info booth', 'information'],
          )
        : lostBuildings;

    if (fallback.isEmpty) {
      return const IntentResult(
        kind: IntentKind.lostAndFound,
        entities: [],
        spokenAnswer:
            "Head to any Fair info booth and tell a staffer what you "
            "lost — they radio Lost and Found. If your child is missing, "
            "tell any uniformed staff right away.",
        richAnswer:
            "Head to any **Fair information booth** and tell a staffer "
            "what you lost — they'll radio Lost and Found.\n\n"
            "**If your child is missing, tell any uniformed staff right away.**",
        confidence: 0.6,
      );
    }
    final sorted = _sortByDistance(fallback, origin);
    final nearest = sorted.first;
    final eta = _walkingEta(origin, nearest.location);
    return IntentResult(
      kind: IntentKind.lostAndFound,
      entities: sorted.take(3).toList(),
      spokenAnswer:
          'Lost and Found is at ${nearest.name}, about $eta from here. '
          "If you've lost a child, tell any uniformed staffer right now.",
      richAnswer: '**Lost & Found:** ${nearest.name}\n\n'
          '${nearest.description}\n\n_About $eta walk._\n\n'
          "**If your child is missing, tell any uniformed staffer right away.**",
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: nearest.id,
          location: nearest.location,
          title: nearest.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: nearest.location,
          title: nearest.name,
        ),
      ],
      confidence: 0.85,
    );
  }

  IntentResult _resolveAccessibleParking(LatLng origin) {
    final lots = _buildingsMatching(
      categories: const {'parking'},
      keywords: const [
        'accessible parking',
        'handicap parking',
        'ada parking',
      ],
    ).where((b) => b.wheelchairAccessible == true).toList();

    if (lots.isEmpty) {
      return const IntentResult(
        kind: IntentKind.accessibleParking,
        entities: [],
        spokenAnswer:
            "Accessible parking lots are at the Como, Snelling, and Larpenteur "
            "gates. Show your disability plate or placard at the entrance.",
        richAnswer:
            "**Accessible parking** is offered at the Como, Snelling, and "
            "Larpenteur Ave gates.\n\nShow your disability license plate or "
            "hanging placard at the entry booth. Free park-and-ride shuttles "
            "from off-site lots also have lift-equipped buses.",
        confidence: 0.6,
      );
    }
    final sorted = _sortByDistance(lots, origin);
    final nearest = sorted.first;
    return IntentResult(
      kind: IntentKind.accessibleParking,
      entities: sorted.take(3).toList(),
      spokenAnswer:
          'The closest accessible parking is ${nearest.name}. '
          'Show your disability plate or placard at the gate.',
      richAnswer: '**Closest accessible parking:** ${nearest.name}\n\n'
          '${nearest.description}',
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: nearest.id,
          location: nearest.location,
          title: nearest.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: nearest.location,
          title: nearest.name,
        ),
      ],
      confidence: 0.9,
    );
  }

  IntentResult _resolveBabyAnimals(LatLng origin) {
    // "Where can my kid see baby animals?" → Miracle of Birth Center is
    // the canonical answer. Fall back to other livestock buildings if it
    // isn't in the dataset.
    final mob = _buildingsMatching(
      categories: const {},
      keywords: const ['miracle of birth'],
    );
    final pool = mob.isNotEmpty
        ? mob
        : _buildingsMatching(
            categories: const {'livestock'},
            keywords: const ['cattle', 'barn'],
          );

    if (pool.isEmpty) return IntentResult.unknown('baby animals');
    final sorted = _sortByDistance(pool, origin);
    final nearest = sorted.first;
    final eta = _walkingEta(origin, nearest.location);
    return IntentResult(
      kind: IntentKind.babyAnimals,
      entities: sorted.take(3).toList(),
      spokenAnswer:
          'Head to ${nearest.name} — about $eta walk. You can watch baby '
          'calves, lambs, goats, and piglets being born.',
      richAnswer: '**${nearest.name}**\n\n${nearest.description}\n\n'
          '_About $eta walk._',
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: nearest.id,
          location: nearest.location,
          title: nearest.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: nearest.location,
          title: nearest.name,
        ),
      ],
      confidence: 0.9,
    );
  }

  IntentResult _resolveRestBreak(LatLng origin) {
    // Look for a quiet / sensory space first; fall back to general info.
    final quiet = _buildingsMatching(
      categories: const {},
      keywords: const ['quiet room', 'sensory', 'calm space'],
    );
    if (quiet.isNotEmpty) {
      final sorted = _sortByDistance(quiet, origin);
      final nearest = sorted.first;
      final eta = _walkingEta(origin, nearest.location);
      return IntentResult(
        kind: IntentKind.restBreak,
        entities: sorted.take(2).toList(),
        spokenAnswer:
            'Try ${nearest.name}, about $eta from here — it\'s a quiet '
            'spot to sit down for a bit.',
        richAnswer: '**${nearest.name}**\n\n${nearest.description}\n\n'
            '_About $eta walk._\n\n'
            'Benches are also along most of the main streets and inside '
            'the bigger exhibit buildings.',
        actions: [
          AssistantAction(
            kind: 'show_on_map',
            label: 'Show on map',
            targetId: nearest.id,
            location: nearest.location,
            title: nearest.name,
          ),
        ],
        confidence: 0.8,
      );
    }
    return const IntentResult(
      kind: IntentKind.restBreak,
      entities: [],
      spokenAnswer:
          "Benches line most of the main streets, and the bigger exhibit "
          "buildings have seating inside. The Luther Auto Bandshell lawn "
          "is a popular spot to sit and listen to music.",
      richAnswer:
          "**Spots to sit and rest a minute:**\n"
          "- Benches along Dan Patch Ave, Carnes Ave, and Judson Ave\n"
          "- The lawn at the Luther Auto Bandshell\n"
          "- Inside the Education Building, Ag-Hort, and 4-H buildings",
      confidence: 0.55,
    );
  }

  /// "Where's a changing table?" / "diaper" / "family restroom". Prefer
  /// restroom-category buildings whose alt-names or descriptions mention
  /// "changing" or "family restroom"; if the data doesn't expose any,
  /// fall back to the Family Restroom near Warner Coliseum (a known
  /// nursing-room building that also has a changing table).
  IntentResult _resolveChangingTable(LatLng origin) {
    // First-pass: any restroom whose haystack mentions a changing surface.
    final restroomMatches = data.buildings.where((b) {
      final cat = b.category.toLowerCase();
      if (cat != 'restroom') return false;
      final hay = b.searchHaystack;
      return hay.contains('changing') ||
          hay.contains('family restroom') ||
          hay.contains('diaper');
    }).toList();

    // Second-pass: any building that explicitly mentions a changing table
    // or family restroom (covers the "Family Restroom near Warner" entry
    // and the Nursing Mothers' Pavilion, both of which are info-category).
    final descriptionMatches = data.buildings.where((b) {
      final hay = b.searchHaystack;
      return hay.contains('changing table') ||
          hay.contains('changing station') ||
          hay.contains('family restroom');
    }).toList();

    // Combine, dedupe by id.
    final seen = <String>{};
    final pool = <Building>[];
    for (final b in [...restroomMatches, ...descriptionMatches]) {
      if (seen.add(b.id)) pool.add(b);
    }

    // Fallback: the Family Restroom near Warner (known id) — keeps the
    // intent useful even when restroom data hasn't been tagged yet.
    if (pool.isEmpty) {
      final warner = data.buildingById['nursing-room-warner'];
      if (warner != null) pool.add(warner);
    }

    if (pool.isEmpty) {
      return const IntentResult(
        kind: IntentKind.changingTable,
        entities: [],
        spokenAnswer:
            "I don't have a changing table specifically tagged yet — most "
            "family restrooms across the fair have one. Try the nearest "
            "info booth and they'll point you to the closest.",
        richAnswer:
            "I don't have a changing-table location tagged yet. **Most "
            "family restrooms** at the fair have one — stop at any info "
            "booth and a staffer can point you to the closest.",
        confidence: 0.5,
      );
    }

    final sorted = _sortByDistance(pool, origin);
    final nearest = sorted.first;
    final eta = _walkingEta(origin, nearest.location);
    final single = sorted.length == 1;
    return IntentResult(
      kind: IntentKind.changingTable,
      entities: sorted.take(3).toList(),
      spokenAnswer:
          'The closest changing table is at ${nearest.name}, about $eta '
          'from here.',
      richAnswer: '**Closest changing table:** ${nearest.name}\n\n'
          '${nearest.description}\n\n_About $eta walk._',
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: nearest.id,
          location: nearest.location,
          title: nearest.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: nearest.location,
          title: nearest.name,
        ),
      ],
      // Tag confidence by signal strength: a direct restroom tag is the
      // cleanest hit; the Warner fallback gets a mid-tier score.
      confidence: single ? 0.7 : 0.9,
    );
  }

  /// "Nursing room" / "lactation" / "nurse my baby" — uses the
  /// [Building.nursingRoom] bool flag rather than a category match.
  IntentResult _resolveNursingRoom(LatLng origin) {
    final pool = data.buildings.where((b) => b.nursingRoom).toList();
    if (pool.isEmpty) {
      return const IntentResult(
        kind: IntentKind.nursingRoom,
        entities: [],
        spokenAnswer:
            "I don't have a nursing room tagged in the data yet. The Nursing "
            "Mothers' Pavilion off Cooper Street usually has private rooms "
            "with rockers — stop at any info booth for the closest.",
        richAnswer:
            "I don't have a nursing room tagged in the data yet. The "
            "**Nursing Mothers' Pavilion** off Cooper Street usually has "
            "private rooms with rockers. Any info booth can point you to "
            "the closest.",
        confidence: 0.45,
      );
    }
    final sorted = _sortByDistance(pool, origin);
    final nearest = sorted.first;
    final eta = _walkingEta(origin, nearest.location);
    return IntentResult(
      kind: IntentKind.nursingRoom,
      entities: sorted.take(3).toList(),
      spokenAnswer:
          'The closest nursing room is at ${nearest.name}, about $eta '
          'from here.',
      richAnswer: '**Closest nursing room:** ${nearest.name}\n\n'
          '${nearest.description}\n\n_About $eta walk._',
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: nearest.id,
          location: nearest.location,
          title: nearest.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: nearest.location,
          title: nearest.name,
        ),
      ],
      confidence: 0.9,
    );
  }

  /// "Water fountain" / "drinking water" / "refill my bottle". The fair's
  /// refill program isn't yet in `buildings.json`, so we surface a static
  /// list of well-known landmarks where refill stations live. If a future
  /// data update tags refill stations as buildings (category `water` or
  /// amenity), this resolver should be extended to prefer those.
  IntentResult _resolveWaterFountain(LatLng origin) {
    // Look first for any building whose haystack mentions water refill —
    // a forward-compatible hook for when the data ships.
    final dataMatches = data.buildings.where((b) {
      final hay = b.searchHaystack;
      return hay.contains('water bottle') ||
          hay.contains('water refill') ||
          hay.contains('bottle filler') ||
          hay.contains('refill station');
    }).toList();

    if (dataMatches.isNotEmpty) {
      final sorted = _sortByDistance(dataMatches, origin);
      final nearest = sorted.first;
      final eta = _walkingEta(origin, nearest.location);
      return IntentResult(
        kind: IntentKind.waterFountain,
        entities: sorted.take(3).toList(),
        spokenAnswer:
            'The closest water refill is at ${nearest.name}, about $eta '
            'from here. Bring an empty bottle — refills are free.',
        richAnswer: '**Closest water refill:** ${nearest.name}\n\n'
            '${nearest.description}\n\n_About $eta walk._',
        actions: [
          AssistantAction(
            kind: 'show_on_map',
            label: 'Show on map',
            targetId: nearest.id,
            location: nearest.location,
            title: nearest.name,
          ),
        ],
        confidence: 0.85,
      );
    }

    // Fallback: named, well-known refill spots. Lower confidence since
    // we're going from memory, not from a row in the dataset.
    return const IntentResult(
      kind: IntentKind.waterFountain,
      entities: [],
      spokenAnswer:
          'Free water-bottle refill stations are scattered across the '
          'grounds — bring an empty bottle. The DNR Building, Eco '
          'Experience, and the Agriculture-Horticulture Building all have '
          'them. Most restrooms also have drinking fountains.',
      richAnswer: '**Free water-bottle refill stations** (bring an empty '
          'bottle):\n'
          '- **DNR Building** — refill station near the pond entrance\n'
          '- **Eco Experience** — by the front entry\n'
          '- **Agriculture-Horticulture Building** — back hallway\n'
          '- **Education Building** — between the restrooms\n'
          '- **4-H Building** — near the food window\n\n'
          'Most restrooms also have drinking fountains in the corridor.',
      confidence: 0.6,
    );
  }

  /// "ATM" / "cash machine" — buildings with category `atm`.
  IntentResult _resolveAtm(LatLng origin) {
    final atms = _buildingsMatching(
      categories: const {'atm'},
      keywords: const ['atm', 'cash machine'],
    );
    if (atms.isEmpty) {
      return const IntentResult(
        kind: IntentKind.atmNearby,
        entities: [],
        spokenAnswer:
            "I don't see ATM locations in the data yet. There are ATMs at "
            "every gate plaza and inside most major buildings — look for "
            "the green ATM signs.",
        richAnswer:
            "I don't have ATM locations tagged in the data yet. There are "
            "ATMs at **every gate plaza** and inside most major buildings — "
            "look for the green ATM signs.",
        confidence: 0.5,
      );
    }
    final sorted = _sortByDistance(atms, origin);
    final nearest = sorted.first;
    final eta = _walkingEta(origin, nearest.location);
    return IntentResult(
      kind: IntentKind.atmNearby,
      entities: sorted.take(3).toList(),
      spokenAnswer:
          'The closest ATM is at ${nearest.name}, about $eta from here.',
      richAnswer: '**Closest ATM:** ${nearest.name}\n\n'
          '${nearest.description}\n\n_About $eta walk._',
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: nearest.id,
          location: nearest.location,
          title: nearest.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: nearest.location,
          title: nearest.name,
        ),
      ],
      confidence: 0.9,
    );
  }

  /// "Best ride for a 4-year-old" / "kidway" / "toddler rides". Routes to
  /// the Kidway zone (a single named building) and lists a short menu of
  /// pint-sized rides. Rides themselves aren't in [FairData.buildings]
  /// (they live in `rides_attractions.json`, loaded separately), so we
  /// hand-curate the list here — small surface area, low maintenance.
  IntentResult _resolveKidwayRide(LatLng origin) {
    final kidway = data.buildingById['kidway'] ??
        _buildingsMatching(
          categories: const {'kidway'},
          keywords: const ['kidway'],
        ).firstOrNull;

    // A short menu of well-known Kidway rides. Pulled from
    // `assets/data/rides_attractions.json` — kept in-line so the engine
    // doesn't have to wire up a second data source for a one-shot list.
    const rides = <String>[
      'Jumbo (Flying Elephant Ride)',
      'Hampton Space Age',
      'Kidway Mini Coaster',
      'Kidway Antique Cars',
      'Kidway Train',
    ];

    if (kidway == null) {
      return const IntentResult(
        kind: IntentKind.kidwayRide,
        entities: [],
        spokenAnswer:
            "For a 4-year-old, head to the Kidway — pint-sized rides like "
            "the flying elephants, mini coaster, and antique cars are all "
            "right there. It's on Underwood Street between Lee and Carnes.",
        richAnswer: '**Kidway** is the pint-sized carnival for the youngest '
            'fairgoers. Good picks for a 4-year-old:\n'
            '- Jumbo (Flying Elephant Ride)\n'
            '- Hampton Space Age\n'
            '- Kidway Antique Cars\n'
            '- Kidway Train',
        confidence: 0.7,
      );
    }
    final eta = _walkingEta(origin, kidway.location);
    final richBuf = StringBuffer('**Best picks at the Kidway** '
            '(about $eta walk):\n')
        ..writeAll(rides.map((r) => '- $r\n'));
    return IntentResult(
      kind: IntentKind.kidwayRide,
      entities: [kidway],
      spokenAnswer:
          'For a 4-year-old, head to the Kidway — about $eta walk. The '
          'flying elephants, mini coaster, and antique cars are all good '
          'first rides.',
      richAnswer: richBuf.toString().trimRight(),
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: kidway.id,
          location: kidway.location,
          title: kidway.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: kidway.location,
          title: kidway.name,
        ),
      ],
      confidence: 0.85,
    );
  }

  /// "Closest gate to the Grandstand" — concert parking guidance. Iterates
  /// buildings with `category == 'gate'`, picks the one nearest to the
  /// `grandstand` building by haversine, and returns it with a walking
  /// estimate. Falls back to a hard-coded "Gate 5 (Snelling/Como)" answer
  /// when either the gates or the Grandstand aren't in the buildings
  /// dataset — keeps the intent useful even in datasets that don't yet
  /// tag gates as buildings (current state).
  IntentResult _resolveClosestGateToGrandstand(LatLng origin) {
    const fallback = IntentResult(
      kind: IntentKind.closestGateToGrandstand,
      entities: [],
      spokenAnswer:
          'Gate 5 (Snelling and Como) is closest to the Grandstand — '
          'about a 5-minute walk.',
      richAnswer: '**Gate 5 (Snelling & Como)** is the closest gate to the '
          'Grandstand — about a 5-minute walk.\n\n'
          'Concert nights, traffic into Gate 5 gets heavy by an hour before '
          'showtime — Como or Larpenteur are good alternates if you\'re '
          'running early.',
      confidence: 0.6,
    );

    final grandstand = data.buildingById['grandstand'];
    if (grandstand == null) return fallback;

    final gates = data.buildings
        .where((b) => b.category.toLowerCase() == 'gate')
        .toList();
    if (gates.isEmpty) return fallback;

    final sorted = [...gates]
      ..sort((a, b) => _distance(grandstand.location, a.location)
          .compareTo(_distance(grandstand.location, b.location)));
    final nearest = sorted.first;
    final eta = _walkingEta(grandstand.location, nearest.location);

    return IntentResult(
      kind: IntentKind.closestGateToGrandstand,
      entities: [nearest],
      spokenAnswer:
          '${nearest.name} is the closest gate to the Grandstand — '
          'about $eta walk.',
      richAnswer: '**Closest gate to the Grandstand:** ${nearest.name}\n\n'
          '_About $eta walk to the Grandstand._\n\n'
          'Concert nights, traffic into the nearest gate gets heavy about an '
          'hour before showtime — give yourself buffer or try a secondary '
          'gate if you\'re running early.',
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show gate on map',
          targetId: nearest.id,
          location: nearest.location,
          title: nearest.name,
        ),
      ],
      confidence: 0.9,
    );
  }

  /// The new-foods list falls back to the prior year's data until the current
  /// year's list publishes (see new_foods_2026.json, intentionally empty). True
  /// when the loaded items predate the current fair year.
  bool get _newFoodsAreFallback =>
      data.newFoods.isNotEmpty && data.newFoods.first.year < data.info.year;

  int? get _newFoodsYear =>
      data.newFoods.isEmpty ? null : data.newFoods.first.year;

  IntentResult _resolveNewFoods() {
    final foods = data.newFoods;
    if (foods.isEmpty) {
      return const IntentResult(
        kind: IntentKind.newFoods,
        entities: [],
        spokenAnswer:
            "The new-foods list isn't out yet — the fair usually announces it "
            "in late July. Check back closer to opening day.",
        richAnswer:
            "The new-foods list isn't out yet. The fair usually drops it in "
            'late July or early August.',
        confidence: 0.7,
      );
    }
    final top = foods.take(5).toList();
    final first = top.first;
    final vendorName = data.vendorById[first.vendorId]?.name ?? '';
    final vendorPhrase = vendorName.isEmpty ? '' : ' from $vendorName';
    final fallback = _newFoodsAreFallback;
    final listYear = _newFoodsYear;
    final spoken = fallback
        ? "The ${data.info.year} new-foods list isn't out yet, so here are "
            "last year's ($listYear) ${foods.length} for reference. A standout: "
            '${first.name}$vendorPhrase. Want me to read the rest?'
        : 'There are ${foods.length} new foods this year. A standout: '
            '${first.name}$vendorPhrase. Want me to read the rest?';
    final richBuf = StringBuffer(fallback
        ? "**${foods.length} new foods from $listYear** "
            "(the ${data.info.year} list isn't published yet)\n"
        : '**${foods.length} new foods this year**\n');
    for (final f in top) {
      final v = data.vendorById[f.vendorId];
      final price = f.formattedPrice.isEmpty ? '' : ' — ${f.formattedPrice}';
      richBuf.writeln('- **${f.name}**'
          '${v != null ? ' (${v.name})' : ''}'
          '$price');
    }
    return IntentResult(
      kind: IntentKind.newFoods,
      entities: top,
      spokenAnswer: spoken,
      richAnswer: richBuf.toString().trimRight(),
      actions: const [],
      confidence: 0.95,
    );
  }

  IntentResult _resolveConcert(String text) {
    final concerts =
        data.events.where((e) => e.category == 'concert').toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    if (concerts.isEmpty) {
      return const IntentResult(
        kind: IntentKind.whensTheConcert,
        entities: [],
        spokenAnswer:
            "I don't have any concerts listed yet — the Grandstand lineup "
            'usually drops in late fall.',
        richAnswer:
            "I don't have any concerts on file yet. The Grandstand lineup "
            'is typically announced in November.',
        confidence: 0.7,
      );
    }

    final today = DateTime.now();
    final preFair = today.isBefore(data.info.start);
    // "Tonight" / "today" only makes sense during the fair window. Outside
    // of that, fall back to "what's opening night".
    final FairEvent target;
    String preamble;
    if (preFair) {
      target = concerts.first;
      preamble =
          'The fair starts ${_formatMonthDay(data.info.start)}, '
          '${data.info.start.year}. Opening night at the Grandstand: '
          '${target.name}.';
    } else if (RegExp(r'\b(tonight|today)\b').hasMatch(text)) {
      final todays = concerts.where((e) => e.occursOn(today)).toList();
      if (todays.isEmpty) {
        final next = concerts.firstWhere(
          (e) => e.start.isAfter(today),
          orElse: () => concerts.last,
        );
        target = next;
        preamble = 'Nothing tonight, but next up is ${target.name} on '
            '${_formatMonthDay(target.start)}.';
      } else {
        target = todays.first;
        preamble = 'Tonight at the Grandstand: ${target.name}, '
            '${_formatTime(target.start)}.';
      }
    } else {
      target = concerts.first;
      preamble = 'Next up at the Grandstand: ${target.name} on '
          '${_formatMonthDay(target.start)}.';
    }

    final building = target.buildingId == null
        ? null
        : data.buildingById[target.buildingId];

    final richBuf = StringBuffer('**${target.name}**\n')
      ..writeln(
          '${_formatMonthDay(target.start)} · ${_formatTime(target.start)}')
      ..writeln('');
    if (target.priceRange != null) {
      richBuf.writeln('_Tickets: ${target.priceRange}_');
      richBuf.writeln('');
    }
    if (target.description.isNotEmpty) {
      richBuf.writeln(target.description);
    }

    final actions = <AssistantAction>[];
    if (target.ticketUrl != null) {
      actions.add(AssistantAction(
        kind: 'open_url',
        label: 'Tickets',
        url: target.ticketUrl,
      ));
    }
    if (building != null) {
      actions.add(AssistantAction(
        kind: 'show_on_map',
        label: 'Show on map',
        targetId: building.id,
        location: building.location,
        title: building.name,
      ));
    }

    return IntentResult(
      kind: IntentKind.whensTheConcert,
      entities: [target],
      spokenAnswer: preamble,
      richAnswer: richBuf.toString().trimRight(),
      actions: actions,
      confidence: 0.9,
    );
  }

  IntentResult _resolveWhatsHappening() {
    final today = DateTime.now();
    // Date-inclusive of the final day (see FairInfo.coversDate); a raw
    // !isAfter(end) treated all of Labor Day as out-of-window.
    final inWindow = data.info.coversDate(today);
    final list = inWindow
        ? data.eventsOn(today).toList()
        : data.events.where((e) => e.occursOn(data.info.start)).toList();

    if (list.isEmpty) {
      return IntentResult(
        kind: IntentKind.whatsHappening,
        entities: const [],
        spokenAnswer:
            "I don't have an event list yet for that day. Try the Today tab "
            'once the schedule lands.',
        richAnswer:
            "I don't have an event list yet for that day. The Today tab will "
            'have the full lineup once the data agent finishes loading.',
        confidence: 0.5,
      );
    }

    list.sort((a, b) => a.start.compareTo(b.start));
    final top = list.take(5).toList();
    final preamble = inWindow
        ? "Here's what's on today:"
        : 'The fair starts ${_formatMonthDay(data.info.start)}. '
            "Here's what's planned for opening day:";

    final spoken = inWindow
        ? "There are ${list.length} things on today. Headlining: ${top.first.name} "
            'at ${_formatTime(top.first.start)}.'
        : 'Opening day kicks off with ${top.first.name} at '
            '${_formatTime(top.first.start)}.';
    final richBuf = StringBuffer('$preamble\n');
    for (final e in top) {
      richBuf.writeln(
          '- **${e.name}** — ${_formatTime(e.start)}');
    }
    return IntentResult(
      kind: IntentKind.whatsHappening,
      entities: top,
      spokenAnswer: spoken,
      richAnswer: richBuf.toString().trimRight(),
      confidence: 0.85,
    );
  }

  IntentResult _resolveSmalltalk(String text) {
    if (_hiRe.hasMatch(text)) {
      return const IntentResult(
        kind: IntentKind.smalltalk,
        entities: [],
        spokenAnswer:
            "Hey there! Try asking me where the closest cheese curds are, or "
            "what's new this year.",
        richAnswer:
            "Hey there! Try asking me where the closest cheese curds are, "
            "or what's new this year.",
        confidence: 0.6,
      );
    }
    return const IntentResult(
      kind: IntentKind.smalltalk,
      entities: [],
      spokenAnswer: "You bet — happy to help. What else?",
      richAnswer: "You bet — happy to help. What else?",
      confidence: 0.5,
    );
  }

  /// Resolve a query that names a specific dish or food keyword. Returns
  /// `null` if no menu item or food keyword convincingly matches.
  IntentResult? _resolveFood(String text, LatLng origin) {
    // Look for a menu item whose name (or tags) match a multi-word phrase
    // in the query. Score by token overlap so "deep fried twinkie" beats
    // a vendor that just sells "deep fried" something.
    final candidates = <_FoodHit>[];
    for (final v in data.vendors) {
      for (final item in v.menu) {
        final score = _phraseOverlap(text, item.name) +
            _tagOverlap(text, item.tags) * 0.6;
        if (score >= 1.5) {
          candidates.add(_FoodHit(vendor: v, item: item, score: score));
        }
      }
    }

    // Also let the "new foods" list satisfy a query, since it's the
    // splashiest dataset early in the season.
    for (final nf in data.newFoods) {
      final score = _phraseOverlap(text, nf.name) +
          _tagOverlap(text, nf.tags) * 0.6;
      if (score >= 1.5) {
        final vendor = data.vendorById[nf.vendorId];
        candidates.add(_FoodHit(
          vendor: vendor,
          item: MenuItem(name: nf.name, priceCents: nf.priceCents),
          score: score,
          newFood: nf,
        ));
      }
    }

    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => b.score.compareTo(a.score));
    final best = candidates.first;
    // Among ties, pick the closest vendor for proximity bias.
    final topScore = best.score;
    final ties = candidates.where((c) => c.score >= topScore - 0.01).toList();
    if (ties.length > 1) {
      ties.sort((a, b) {
        final da = a.vendor == null
            ? double.infinity
            : _distance(origin, a.vendor!.location);
        final db = b.vendor == null
            ? double.infinity
            : _distance(origin, b.vendor!.location);
        return da.compareTo(db);
      });
    }
    final winner = ties.first;
    final vendor = winner.vendor;
    final priceStr =
        winner.item.formattedPrice.isEmpty ? '' : ' for ${winner.item.formattedPrice}';

    if (vendor == null) {
      // We have a new-food entry but no vendor data — still useful.
      final nf = winner.newFood!;
      final yearPhrase = nf.year < data.info.year
          ? 'one of last year\'s (${nf.year}) new foods'
          : 'one of this year\'s new foods';
      return IntentResult(
        kind: IntentKind.findFood,
        entities: [nf],
        spokenAnswer: 'Try ${winner.item.name}$priceStr — $yearPhrase.',
        richAnswer:
            '**${nf.name}**$priceStr\n\n${nf.description}',
        confidence: 0.7,
      );
    }

    final eta = _walkingEta(origin, vendor.location);
    final building = vendor.nearestBuildingId == null
        ? null
        : data.buildingById[vendor.nearestBuildingId];
    final where = building != null
        ? 'in the ${building.name}'
        : (vendor.locationDescription.isNotEmpty
            ? vendor.locationDescription
            : 'on the grounds');

    return IntentResult(
      kind: IntentKind.findFood,
      entities: [vendor, winner.item],
      spokenAnswer:
          'Try ${vendor.name} — they sell ${winner.item.name}$priceStr. '
          'About $eta from here, $where.',
      richAnswer: '**${winner.item.name}**$priceStr\n\n'
          'Sold at **${vendor.name}**, $where.\n\n_About $eta walk._',
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: vendor.id,
          location: vendor.location,
          title: vendor.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: vendor.location,
          title: vendor.name,
        ),
        AssistantAction(
          kind: 'open_menu',
          label: 'See menu',
          targetId: vendor.id,
        ),
      ],
      confidence: math.min(0.95, 0.5 + winner.score * 0.1),
    );
  }

  /// Resolve a query that names a specific vendor (Sweet Martha's,
  /// Tom Thumb, etc.) or a general food category (cookies, mini donuts).
  IntentResult? _resolveVendor(String text, LatLng origin) {
    if (data.vendors.isEmpty) return null;
    final wantsClosest = RegExp(r'\b(closest|nearest|nearby|near\s*me)\b')
        .hasMatch(text);

    final scored = <_VendorHit>[];
    for (final v in data.vendors) {
      final score = _vendorScore(text, v);
      if (score >= 1.0) {
        scored.add(_VendorHit(vendor: v, score: score));
      }
    }
    if (scored.isEmpty) return null;
    // Sort first by score, then by distance.
    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return _distance(origin, a.vendor.location)
          .compareTo(_distance(origin, b.vendor.location));
    });

    // If the user asked for the *closest*, take the top-scoring tier and
    // re-sort that tier by distance so a far-away exact-match doesn't beat
    // a near-by good-match.
    final topScore = scored.first.score;
    var pool = scored.where((s) => s.score >= topScore - 0.5).toList();
    if (wantsClosest) {
      pool.sort((a, b) => _distance(origin, a.vendor.location)
          .compareTo(_distance(origin, b.vendor.location)));
    }

    final winner = pool.first.vendor;
    final eta = _walkingEta(origin, winner.location);
    final building = winner.nearestBuildingId == null
        ? null
        : data.buildingById[winner.nearestBuildingId];
    final where = building != null
        ? 'in the ${building.name}'
        : (winner.locationDescription.isNotEmpty
            ? winner.locationDescription
            : 'on the grounds');

    final closestPhrase = wantsClosest ? 'The closest ${winner.name}' : winner.name;
    final spoken = '$closestPhrase is about $eta away, $where. '
        'Want me to show you?';
    final richBuf = StringBuffer('**${winner.name}**\n')
      ..writeln('_${building?.name ?? winner.locationDescription}_')
      ..writeln('')
      ..writeln('About $eta walk from here.');
    if (winner.signatureItem != null) {
      richBuf.writeln('\nKnown for: ${winner.signatureItem}.');
    }

    return IntentResult(
      kind: IntentKind.findVendor,
      entities: pool.take(3).map((p) => p.vendor).toList(),
      spokenAnswer: spoken,
      richAnswer: richBuf.toString().trimRight(),
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: winner.id,
          location: winner.location,
          title: winner.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: winner.location,
          title: winner.name,
        ),
        if (winner.menu.isNotEmpty)
          AssistantAction(
            kind: 'open_menu',
            label: 'See menu',
            targetId: winner.id,
          ),
      ],
      confidence: math.min(0.97, 0.4 + pool.first.score * 0.12),
    );
  }

  /// Resolve a query that names or alludes to a specific building.
  IntentResult? _resolveBuilding(String text, LatLng origin) {
    if (data.buildings.isEmpty) return null;
    final scored = <_BuildingHit>[];
    for (final b in data.buildings) {
      final score = _buildingScore(text, b);
      if (score >= 2.0) {
        scored.add(_BuildingHit(building: b, score: score));
      }
    }
    if (scored.isEmpty) return null;
    scored.sort((a, b) => b.score.compareTo(a.score));
    final winner = scored.first.building;
    final eta = _walkingEta(origin, winner.location);

    return IntentResult(
      kind: IntentKind.findBuilding,
      entities: scored.take(3).map((s) => s.building).toList(),
      spokenAnswer: '${winner.name} is about $eta away. Want me to show you?',
      richAnswer: '**${winner.name}**\n\n${winner.description}\n\n'
          '_About $eta walk from here._',
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: winner.id,
          location: winner.location,
          title: winner.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: winner.location,
          title: winner.name,
        ),
      ],
      confidence: math.min(0.95, 0.35 + scored.first.score * 0.1),
    );
  }

  /// Lists all vendors whose subcategory or menu items are tagged with
  /// `on_a_stick` — sorted by distance from [origin].
  IntentResult _resolveOnAStick(LatLng origin) {
    final stickVendors = data.vendors.where((v) {
      if (v.subcategory == 'on_a_stick') return true;
      return v.menu.any((m) => m.tags.contains('on_a_stick'));
    }).toList();
    // Also include new foods tagged on_a_stick (may be the prior-year list
    // until the current year's foods publish).
    final stickNewFoods = data.newFoods
        .where((f) => f.tags.contains('on_a_stick'))
        .toList();

    if (stickVendors.isEmpty && stickNewFoods.isEmpty) {
      return const IntentResult(
        kind: IntentKind.foodOnAStick,
        entities: [],
        spokenAnswer:
            'The State Fair is famous for food on a stick — pork chops, '
            'corn dogs, deep-fried candy bars, and more. Try the "On a '
            'stick" filter in the Find tab.',
        richAnswer:
            'The State Fair is legendary for **food on a stick**. '
            'Classics include:\n'
            '- Pronto Pup corn dog\n'
            '- Pork chop on a stick\n'
            '- Deep-fried Snickers\n'
            '- Cheese curds on a stick\n\n'
            'Tap the "🍢 On a stick" chip in the Find tab to see them all.',
        confidence: 0.6,
      );
    }

    stickVendors.sort((a, b) =>
        _distance(origin, a.location).compareTo(_distance(origin, b.location)));
    final top = stickVendors.take(5).toList();
    final nearest = stickVendors.isNotEmpty ? stickVendors.first : null;
    final eta = nearest != null ? _walkingEta(origin, nearest.location) : '';
    final richBuf = StringBuffer(
        '**Food on a stick** (${stickVendors.length} vendors):\n');
    for (final v in top) {
      richBuf.writeln('- **${v.name}** — ${v.locationDescription}');
    }
    if (stickNewFoods.isNotEmpty) {
      final stickYear = stickNewFoods.first.year;
      richBuf.writeln(stickYear < data.info.year
          ? '\n**New on a stick ($stickYear list; ${data.info.year} TBA):**'
          : '\n**New on a stick in ${data.info.year}:**');
      for (final f in stickNewFoods.take(3)) {
        richBuf.writeln('- ${f.name}');
      }
    }
    return IntentResult(
      kind: IntentKind.foodOnAStick,
      entities: top,
      spokenAnswer: nearest != null
          ? 'There are ${stickVendors.length} on-a-stick vendors. '
              'Closest is ${nearest.name}, about $eta from here.'
          : 'There are ${stickVendors.length} on-a-stick vendors this year.',
      richAnswer: richBuf.toString().trimRight(),
      actions: top.take(2).map((v) => AssistantAction(
        kind: 'show_on_map',
        label: v.name,
        targetId: v.id,
        location: v.location,
        title: v.name,
      )).toList(),
      confidence: 0.9,
    );
  }

  /// Surfaces vendors matching a beverage kind: `beer`, `cocktail`, or `wine`.
  IntentResult _resolveBeverage(LatLng origin, String kind) {
    final kindMap = <String, (IntentKind, List<String>, String)>{
      'beer': (
        IntentKind.findBeer,
        ['beer', 'craft_beer', 'brewery', 'tap', 'ipa', 'lager', 'ale', 'pint'],
        'beer',
      ),
      'cocktail': (
        IntentKind.findCocktail,
        ['cocktail', 'bar', 'mixed_drink', 'margarita', 'spirits'],
        'a cocktail',
      ),
      'wine': (
        IntentKind.findWine,
        ['wine', 'winery', 'rosé', 'red wine', 'white wine'],
        'wine',
      ),
    };
    final (intentKind, keywords, label) = kindMap[kind]!;

    final matches = data.vendors.where((v) {
      final sub = v.subcategory.toLowerCase();
      if (keywords.contains(sub)) return true;
      final hay = v.searchHaystack;
      return keywords.any(hay.contains);
    }).toList();
    // Sort by proximity.
    matches.sort((a, b) => _distance(origin, a.location)
        .compareTo(_distance(origin, b.location)));

    if (matches.isEmpty) {
      return IntentResult(
        kind: intentKind,
        entities: const [],
        spokenAnswer:
            "I don't see any $label vendors tagged in the data yet — try "
            'searching in the Find tab.',
        richAnswer: "I don't have any $label vendors tagged yet. "
            'Search in the **Find** tab for the best current results.',
        confidence: 0.4,
      );
    }

    final nearest = matches.first;
    final eta = _walkingEta(origin, nearest.location);
    final richBuf = StringBuffer('**$label near you:**\n');
    for (final v in matches.take(5)) {
      final d = _walkingEta(origin, v.location);
      richBuf.writeln('- **${v.name}** — $d walk');
    }
    return IntentResult(
      kind: intentKind,
      entities: matches.take(5).toList(),
      spokenAnswer: 'The closest $label is at ${nearest.name}, '
          'about $eta from here.',
      richAnswer: richBuf.toString().trimRight(),
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: nearest.id,
          location: nearest.location,
          title: nearest.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: nearest.location,
          title: nearest.name,
        ),
        if (nearest.menu.isNotEmpty)
          AssistantAction(
            kind: 'open_menu',
            label: 'See menu',
            targetId: nearest.id,
          ),
      ],
      confidence: 0.88,
    );
  }

  /// Dietary food query — surfaces vendors/menu items with a matching tag.
  /// [dietTag] is `vegetarian` or `gluten_free`.
  IntentResult _resolveDietaryFood(
      String text, LatLng origin, String dietTag) {
    final label = dietTag == 'gluten_free' ? 'gluten-free' : 'vegetarian';
    final isVegan = text.contains('vegan') || text.contains('plant');

    // Gather vendors that have at least one menu item with the tag, or whose
    // keywords/subcategory signal a diet-friendly offering.
    final matches = data.vendors.where((v) {
      if (v.menu.any((m) => m.tags.contains(dietTag))) return true;
      if (isVegan && v.menu.any((m) => m.tags.contains('vegan'))) return true;
      final hay = v.searchHaystack;
      return hay.contains(label.replaceAll('-', ' ')) ||
          (isVegan && hay.contains('vegan'));
    }).toList();

    // Also check new foods for 2026.
    final newFoodMatches = data.newFoods.where((f) {
      if (f.tags.contains(dietTag)) return true;
      if (isVegan && f.tags.contains('vegan')) return true;
      return false;
    }).toList();

    matches.sort((a, b) => _distance(origin, a.location)
        .compareTo(_distance(origin, b.location)));

    if (matches.isEmpty && newFoodMatches.isEmpty) {
      final display = isVegan ? 'vegan' : label;
      return IntentResult(
        kind: isVegan || dietTag == 'vegetarian'
            ? IntentKind.vegetarianFood
            : IntentKind.glutenFreeFood,
        entities: const [],
        spokenAnswer: 'I don\'t have $display options tagged yet. '
            'Try the "$display" chip in the Find tab for the closest results.',
        richAnswer: 'I don\'t have **$display** options tagged in the '
            'current data. Use the **${isVegan ? 'Vegan' : 'Vegetarian'} '
            'or Gluten Free** chips in the Find tab to browse.',
        confidence: 0.4,
      );
    }

    final nearest = matches.isNotEmpty ? matches.first : null;
    final eta =
        nearest != null ? _walkingEta(origin, nearest.location) : '';
    final display = isVegan ? 'vegan' : label;
    final richBuf = StringBuffer('**${display[0].toUpperCase()}${display.substring(1)} options:**\n');
    if (newFoodMatches.isNotEmpty) {
      final nfYear = newFoodMatches.first.year;
      richBuf.writeln(nfYear < data.info.year
          ? '\n_New ($nfYear list; ${data.info.year} TBA):_'
          : '\n_New in ${data.info.year}:_');
      for (final f in newFoodMatches.take(3)) {
        richBuf.writeln('- **${f.name}** — ${f.description}');
      }
    }
    for (final v in matches.take(5)) {
      richBuf.writeln('- **${v.name}** — ${_walkingEta(origin, v.location)} walk');
    }
    return IntentResult(
      kind: isVegan || dietTag == 'vegetarian'
          ? IntentKind.vegetarianFood
          : IntentKind.glutenFreeFood,
      entities: matches.take(5).toList(),
      spokenAnswer: nearest != null
          ? 'There are ${matches.length} $display vendors. '
              'Closest: ${nearest.name}, about $eta from here.'
          : 'Check the new-foods list for $display options — '
              '${newFoodMatches.length} new items'
              '${newFoodMatches.isNotEmpty && newFoodMatches.first.year < data.info.year ? ' on last year\'s (${newFoodMatches.first.year}) list' : ' this year'}.',
      richAnswer: richBuf.toString().trimRight(),
      actions: nearest != null
          ? [
              AssistantAction(
                kind: 'show_on_map',
                label: 'Show on map',
                targetId: nearest.id,
                location: nearest.location,
                title: nearest.name,
              ),
            ]
          : const [],
      confidence: 0.8,
    );
  }

  /// "Rent a scooter" / "mobility scooter" — points to on-grounds rental
  /// buildings. Distinct from *personal* e-scooters (prohibited on grounds).
  IntentResult _resolveScooterRental(LatLng origin) {
    final rental = _buildingsMatching(
      categories: const {'service', 'info'},
      keywords: const [
        'scooter rental',
        'wheelchair rental',
        'mobility rental',
        'mobility scooter',
      ],
    );
    if (rental.isEmpty) {
      return const IntentResult(
        kind: IntentKind.scooterRental,
        entities: [],
        spokenAnswer:
            'Mobility scooter and wheelchair rentals are available on the '
            'fairgrounds from HomeTown Mobility — look for kiosks near '
            'the main gates. Power scooters are \$80/day, wheelchairs \$30/day. '
            'Note: personal e-scooters are not allowed on the fairgrounds.',
        richAnswer:
            '**Mobility scooter & wheelchair rental**\n\n'
            'HomeTown Mobility kiosks are at 5 gates: Gate 2 (North), '
            'Gate 5 (Snelling), Gate 9 (Loop/Como), Gate 16 (Transit Hub), '
            'and Gate 18 (SW corner). Open 7 AM–11 PM (9 PM Labor Day).\n\n'
            '**2026 Rates (HomeTown Mobility):**\n'
            '- Power scooter: \$80/day\n'
            '- Standard wheelchair: \$30/day\n'
            '- Single stroller: \$20/day · Double stroller: \$25/day\n\n'
            '_Note: personal e-scooters and hoverboards are **not** '
            'permitted on the fairgrounds._\n\n'
            'For reservations: mnstatefair.org/guides/accessibility',
        actions: [
          AssistantAction(
            kind: 'open_url',
            label: 'Accessibility guide',
            url: 'https://www.mnstatefair.org/guides/accessibility',
          ),
        ],
        confidence: 0.75,
      );
    }
    final sorted = _sortByDistance(rental, origin);
    final nearest = sorted.first;
    final eta = _walkingEta(origin, nearest.location);
    return IntentResult(
      kind: IntentKind.scooterRental,
      entities: sorted.take(3).toList(),
      spokenAnswer:
          'Mobility scooter rentals are at ${nearest.name}, about $eta from '
          'here. Power scooters run ~\$80/day.',
      richAnswer: '**Mobility scooter rental:** ${nearest.name}\n\n'
          '${nearest.description}\n\n_About $eta walk._\n\n'
          'Personal e-scooters are **not** permitted on the fairgrounds.',
      actions: [
        AssistantAction(
          kind: 'show_on_map',
          label: 'Show on map',
          targetId: nearest.id,
          location: nearest.location,
          title: nearest.name,
        ),
        AssistantAction(
          kind: 'open_directions',
          label: 'Get directions',
          location: nearest.location,
          title: nearest.name,
        ),
      ],
      confidence: 0.9,
    );
  }

  /// "Where to park my stroller" — explains the stroller policy and
  /// surfaces family-restroom / information buildings where staff can help.
  IntentResult _resolveStrollerParking() {
    return const IntentResult(
      kind: IntentKind.strollerParking,
      entities: [],
      spokenAnswer:
          'Strollers and wagons are welcome everywhere on the fairgrounds. '
          'No formal check — just bring it in. Some buildings have tight '
          'doorways, so collapsible strollers work best inside.',
      richAnswer:
          '**Strollers & wagons at the fair:**\n\n'
          '- Strollers and wagons are **welcome everywhere** on the grounds\n'
          '- No formal stroller check or valet — bring it in with you\n'
          '- Collapsible / umbrella strollers navigate buildings best\n'
          '- Most main paths are paved and stroller-friendly\n'
          '- Gravel areas exist near livestock barns — manageable but bumpier\n'
          '- Family restrooms have space to maneuver a stroller\n'
          '- Nursing Mothers\' Pavilion has stroller parking outside\n\n'
          '_Tip: enter via Gate 16 (Transit Hub) for the flattest, most '
          'paved path from the parking area to the main midway._',
      actions: [
        AssistantAction(
          kind: 'search_instead',
          label: 'Find family restrooms',
        ),
      ],
      confidence: 0.85,
    );
  }

  /// General parking info (non-ADA) — costs, lot names, tips.
  IntentResult _resolveParkingInfo() {
    final lots = _buildingsMatching(
      categories: const {'parking'},
      keywords: const ['parking lot', 'paid lot'],
    );
    final richBuf = StringBuffer('**On-site parking at the fair:**\n\n'
        '| Lot | Location | Cost |\n'
        '|-----|----------|------|\n'
        '| Snelling Main | Gate 5, Snelling/Como | \$25/day |\n'
        '| Como South | Como Ave | \$25/day |\n'
        '| Larpenteur N | Gate 18, Larpenteur/Cleveland | \$25/day |\n'
        '| Machinery Hill | SW corner | \$25/day |\n\n'
        '**Tips:**\n'
        '- Arrive before 9 AM on weekends — lots fill fast\n'
        '- ADA spots in every lot (show placard at booth)\n'
        '- Free Park & Ride from 33 off-site lots (buses to Gate 16)\n'
        '- Re-entry: get hand-stamped when you leave, re-enter any gate\n');
    return IntentResult(
      kind: IntentKind.parkingInfo,
      entities: lots.take(4).toList(),
      spokenAnswer:
          'On-site parking costs \$25 per day at on-site lots — Snelling Main, '
          'Como South, Larpenteur North, and Machinery Hill. '
          'Arrive early on weekends; lots fill by mid-morning.',
      richAnswer: richBuf.toString().trimRight(),
      actions: [
        AssistantAction(
          kind: 'open_url',
          label: 'Parking info',
          url: 'https://www.mnstatefair.org/get-here/vehicle/',
        ),
      ],
      confidence: 0.9,
    );
  }

  /// Park & Ride — free shuttle buses from off-site lots to Gates 16, 5, and 9.
  IntentResult _resolveParkAndRide() {
    return const IntentResult(
      kind: IntentKind.parkAndRide,
      entities: [],
      spokenAnswer:
          'Free Park & Ride buses run from lots across the Twin Cities to the '
          'fairgrounds — dropping off at Gate 16 (Transit Hub), Gate 5 on '
          'Snelling, and Gate 9 on Como. First bus at 8 AM, last bus from the '
          'fair at 11:30 PM — or 9:30 PM on Labor Day.',
      richAnswer:
          '**Free Park & Ride**\n\n'
          'The fair runs **free shuttle buses** from lots across the '
          'Twin Cities to three gates:\n'
          '- **Gate 16 (Transit Hub)** — most routes\n'
          '- **Gate 5 (Snelling Ave)**\n'
          '- **Gate 9 (Como Ave)**\n\n'
          '- **Hours:** First bus ~8 AM; last bus from fair ~11:30 PM\n'
          '  (9:30 PM on Labor Day)\n'
          '- **Cost:** Free (no parking charge at P&R lots)\n'
          '- **Lots:** Spread across Minneapolis, St. Paul, and suburbs\n\n'
          '**Metro Transit** express buses also stop at the Transit Hub — '
          'standard fare applies.\n\n'
          'Find the closest lot to you at **mnstatefair.org/get-here/free-park-and-ride**',
      actions: [
        AssistantAction(
          kind: 'open_url',
          label: 'Find a P&R lot',
          url: 'https://www.mnstatefair.org/get-here/free-park-and-ride',
        ),
        AssistantAction(
          kind: 'show_on_map',
          label: 'Find Gate 16',
          targetId: 'gate-16-transit-hub',
          location: LatLng(44.9804, -93.1777),
          title: 'Gate 16 — Transit Hub',
        ),
      ],
      confidence: 0.95,
    );
  }

  /// Animal/livestock queries — for a named species, its barn + breeds +
  /// next show; otherwise a roundup of every animal and where to find it.
  /// Powered by the loaded livestock.json exhibits.
  IntentResult _resolveAnimals(String text, LatLng origin) {
    final exhibits = data.livestock;
    if (exhibits.isEmpty) return IntentResult.unknown(text);

    const kw = <String, List<String>>{
      'dairy-cattle': ['dairy cattle', 'dairy cow', 'holstein', 'jersey', 'milking', 'cattle', 'cow'],
      'beef-cattle': ['beef', 'angus', 'hereford', 'charolais', 'cattle', 'cow'],
      'horses': ['horse', 'pony', 'draft', 'clydesdale', 'belgian', 'percheron', 'stallion', 'mare'],
      'sheep': ['sheep', 'lamb', 'ewe', 'ram', 'wool'],
      'swine': ['swine', 'pig', 'hog', 'boar', 'piglet'],
      'dairy-goats': ['dairy goat', 'nubian', 'alpine', 'saanen'],
      'meat-fiber-goats': ['goat', 'boer', 'pygmy', 'angora'],
      'chickens': ['chicken', 'hen', 'rooster', 'poultry', 'leghorn', 'silkie'],
      'ducks-geese': ['duck', 'goose', 'geese', 'waterfowl', 'pekin'],
      'turkeys': ['turkey'],
      'rabbits': ['rabbit', 'bunny', 'bunnies', 'lop'],
      'pigeons-doves': ['pigeon', 'dove'],
      'llamas-alpacas': ['llama', 'alpaca'],
      'pets': ['companion animal', 'pet center'],
    };
    final matched = exhibits
        .where((e) =>
            (kw[e.id] ?? const []).any((k) => text.contains(k)))
        .toList();

    if (matched.isNotEmpty) {
      final primary = matched.first;
      final barn = data.buildingById[primary.buildingId];
      final eta = barn != null ? _walkingEta(origin, barn.location) : '';
      final richBuf = StringBuffer();
      for (final e in matched.take(3)) {
        final b = data.buildingById[e.buildingId];
        richBuf.writeln('**${_animalTitle(e.animalType)}**'
            '${b != null ? ' — ${b.name}' : ''}');
        if (e.breeds.isNotEmpty) {
          richBuf.writeln('Breeds: ${e.breeds.take(8).join(', ')}.');
        }
        if (e.judgingSchedule.isNotEmpty) {
          final j = e.judgingSchedule.first;
          richBuf.writeln('${j.eventName}${_judgingDateLabel(j.dates)}.');
        }
        if (e.funFacts.isNotEmpty) richBuf.writeln('_${e.funFacts.first}_');
        richBuf.writeln();
      }
      final breedLead = primary.breeds.isNotEmpty
          ? ' Breeds include ${primary.breeds.take(3).join(', ')}.'
          : '';
      return IntentResult(
        kind: IntentKind.animals,
        entities: matched,
        spokenAnswer:
            'You\'ll find ${_animalTitle(primary.animalType).toLowerCase()} in '
            '${barn?.name ?? 'the livestock barns'}'
            '${eta.isNotEmpty ? ', about $eta from here' : ''}.$breedLead',
        richAnswer: richBuf.toString().trimRight(),
        actions: barn != null
            ? [
                AssistantAction(
                  kind: 'show_on_map',
                  label: 'Find ${barn.name}',
                  targetId: barn.id,
                  location: barn.location,
                  title: barn.name,
                ),
              ]
            : const [],
        confidence: 0.9,
      );
    }

    // General roundup grouped by barn.
    final byBarn = <String, List<LivestockExhibit>>{};
    for (final e in exhibits) {
      (byBarn[e.buildingId] ??= []).add(e);
    }
    final richBuf = StringBuffer('**Animals at the fair**\n\n');
    for (final entry in byBarn.entries) {
      final barn = data.buildingById[entry.key];
      final names =
          entry.value.map((e) => _animalTitle(e.animalType)).join(', ');
      richBuf.writeln('- **${barn?.name ?? entry.key}**: $names');
    }
    final cattleBarn = data.buildingById['cattle-barn'];
    return IntentResult(
      kind: IntentKind.animals,
      entities: exhibits,
      spokenAnswer:
          'The fair has tons of animals — cattle, horses, sheep, pigs, goats, '
          'chickens, ducks, turkeys, rabbits, llamas and more, in the livestock '
          'barns on the south end. Ask about a specific animal for breeds and '
          'show times.',
      richAnswer: richBuf.toString().trimRight(),
      actions: cattleBarn != null
          ? [
              AssistantAction(
                kind: 'show_on_map',
                label: 'Show the livestock barns',
                targetId: cattleBarn.id,
                location: cattleBarn.location,
                title: cattleBarn.name,
              ),
            ]
          : const [],
      confidence: 0.85,
    );
  }

  static String _animalTitle(String animalType) {
    const display = {
      'dairy cattle': 'Dairy Cattle',
      'beef cattle': 'Beef Cattle',
      'horse': 'Horses',
      'sheep': 'Sheep',
      'swine': 'Swine (Pigs)',
      'dairy goat': 'Dairy Goats',
      'goat': 'Meat & Fiber Goats',
      'chicken': 'Chickens',
      'waterfowl': 'Ducks & Geese',
      'turkey': 'Turkeys',
      'rabbit': 'Rabbits',
      'pigeon': 'Pigeons & Doves',
      'llama': 'Llamas & Alpacas',
      'newborn': 'Newborn Animals',
      'pets': 'Pets & Critters',
    };
    return display[animalType.toLowerCase()] ?? animalType;
  }

  String _judgingDateLabel(List<DateTime> dates) {
    if (dates.isEmpty) return '';
    final sorted = [...dates]..sort();
    String md(DateTime d) => '${_monthAbbr(d.month)} ${d.day}';
    if (sorted.length == 1) return ' · ${md(sorted.first)}';
    return ' · ${md(sorted.first)}–${sorted.last.day}';
  }

  static String _monthAbbr(int m) => const [
        '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ][m];

  /// "4-H" queries — surfaces the 4-H Building, key events, and stats.
  IntentResult _resolveFourH(LatLng origin) {
    final fourHBuilding = data.buildingById['4h-building'];
    final kemps = data.buildingById['kemps-little-farm-hands'];

    // Surface 4-H events from the data.
    final fourHEvents = data.events
        .where((e) => e.tags.contains('4h') || e.id.startsWith('4h-'))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));

    final eta = fourHBuilding != null
        ? _walkingEta(origin, fourHBuilding.location)
        : null;

    final richBuf = StringBuffer(
        '**4-H at the Minnesota State Fair**\n\n'
        '_Over 4,100 Minnesota youth compete across 31+ project areas._\n\n'
        '**4-H Building** (1412 Cosgrove St) — 9 AM–9 PM daily${eta != null ? ", ~$eta walk" : ""}\n'
        '- Ground floor: 1,800+ judged exhibits (STEM, food, clothing, photography, arts)\n'
        '- Erickson Stage: Share the Fun performances by county clubs\n'
        '- Meals served to 4-H youth staying on-grounds\n\n'
        '**4-H Livestock schedule:**\n'
        '- Aug 27–30 · 4-H beef & dairy cattle (Warner Coliseum)\n'
        '- Sep 2–4 · 4-H llamas & alpacas (Horse Barn & Compeer Arena)\n'
        '- Aug 28 · 4-H poultry show (Sheep & Poultry Barn)\n'
        '- Aug 31–Sep 3 · 4-H swine show (Christensen Pavilion, 1227 Stevens St)\n'
        '- Aug 29 · 4-H Purple Ribbon Auction — raised \$1.3M in 2025\n'
        '- Sep 3 · Llama Costume Contest at Compeer Arena (don\'t miss it)\n\n'
        '**Free for all visitors.** No ticket needed for any 4-H event.\n\n'
        '**Kemps Little Farm Hands** (Wright Ave & Underwood St) — ages 3–10, free, 8 AM–7 PM',
    );

    final actions = <AssistantAction>[
      if (fourHBuilding != null)
        AssistantAction(
          kind: 'show_on_map',
          label: '4-H Building on map',
          targetId: fourHBuilding.id,
          location: fourHBuilding.location,
          title: '4-H Building',
        ),
      if (kemps != null)
        AssistantAction(
          kind: 'show_on_map',
          label: 'Kemps Little Farm Hands',
          targetId: kemps.id,
          location: kemps.location,
          title: 'Kemps Little Farm Hands',
        ),
    ];

    return IntentResult(
      kind: IntentKind.fourHInfo,
      entities: [
        if (fourHBuilding != null) fourHBuilding,
        ...fourHEvents.take(4),
      ],
      spokenAnswer: fourHBuilding != null
          ? 'The 4-H Building is at 1412 Cosgrove St, about $eta walk. '
              'Over 4,100 Minnesota youth compete in livestock and exhibits. '
              'All 4-H events are free. The Llama Costume Contest on September 3 '
              'is an absolute must-see.'
          : 'Head to the 4-H Building on Cosgrove St for youth exhibits and '
              'performances. Livestock shows run in the barns near the Coliseum. '
              'Everything is free.',
      richAnswer: richBuf.toString().trimRight(),
      actions: actions,
      confidence: 0.92,
    );
  }

  // ---------------------------------------------------------------------------
  // Scoring helpers
  // ---------------------------------------------------------------------------

  /// Token-overlap score for a vendor. Heuristic but cheap and predictable;
  /// good enough until we wire in a real fuzzy index.
  double _vendorScore(String text, Vendor v) {
    var s = 0.0;
    final name = _normalize(v.name);
    if (text.contains(name)) {
      s += 4.0;
    } else {
      // Token overlap between vendor name and utterance.
      final shared = _tokenOverlap(text, name);
      s += shared * 1.5;
    }

    final sig = v.signatureItem;
    if (sig != null && sig.isNotEmpty) {
      final sigNorm = _normalize(sig);
      if (text.contains(sigNorm)) {
        s += 2.5;
      } else {
        s += _tokenOverlap(text, sigNorm) * 0.8;
      }
    }

    for (final kw in v.keywords) {
      final n = _normalize(kw);
      if (text.contains(n)) s += 1.5;
    }

    // Menu items contribute a fractional score so "cookies" matches a
    // vendor whose only mention is a cookie on the menu.
    for (final m in v.menu) {
      final n = _normalize(m.name);
      if (text.contains(n)) {
        s += 2.0;
      } else {
        s += _tokenOverlap(text, n) * 0.4;
      }
      for (final tag in m.tags) {
        if (text.contains(_normalize(tag))) s += 0.5;
      }
    }

    // Generic category words ("cookie", "donut") matched via subcategory.
    if (v.subcategory.isNotEmpty &&
        text.contains(_normalize(v.subcategory))) {
      s += 1.2;
    }
    return s;
  }

  /// Token-overlap score for a building. Names + alt-names are weighted
  /// heavily so "cattle barn" hits the cattle barn directly.
  double _buildingScore(String text, Building b) {
    var s = 0.0;
    final name = _normalize(b.name);
    if (text.contains(name)) {
      s += 5.0;
    } else {
      s += _tokenOverlap(text, name) * 1.4;
    }
    for (final alt in b.altNames) {
      if (text.contains(_normalize(alt))) s += 4.0;
    }
    if (text.contains(_normalize(b.category))) s += 1.0;
    for (final word in b.description.split(RegExp(r'\s+')).take(40)) {
      final n = _normalize(word);
      if (n.length >= 4 && text.contains(n)) {
        s += 0.2;
      }
    }
    return s;
  }

  /// How many tokens of [needle] (a normalized phrase) appear in [hay].
  double _tokenOverlap(String hay, String needle) {
    final hayTokens = hay.split(RegExp(r'\s+')).toSet();
    final needleTokens = needle.split(RegExp(r'\s+')).where((t) => t.length >= 3);
    var hits = 0.0;
    for (final t in needleTokens) {
      if (hayTokens.contains(t)) hits += 1.0;
    }
    return hits;
  }

  /// Number of overlapping content-words between two phrases.
  double _phraseOverlap(String hay, String phrase) {
    final n = _normalize(phrase);
    if (hay.contains(n)) return n.split(RegExp(r'\s+')).length.toDouble();
    return _tokenOverlap(hay, n);
  }

  double _tagOverlap(String hay, List<String> tags) {
    var hits = 0.0;
    for (final t in tags) {
      if (hay.contains(_normalize(t))) hits += 1.0;
    }
    return hits;
  }

  // ---------------------------------------------------------------------------
  // Building category helpers
  // ---------------------------------------------------------------------------

  List<Building> _buildingsMatching({
    required Set<String> categories,
    List<String> keywords = const [],
  }) {
    final out = <Building>[];
    for (final b in data.buildings) {
      final cat = b.category.toLowerCase();
      if (categories.contains(cat)) {
        out.add(b);
        continue;
      }
      final hay = b.searchHaystack;
      for (final kw in keywords) {
        if (hay.contains(kw)) {
          out.add(b);
          break;
        }
      }
    }
    return out;
  }

  List<Building> _sortByDistance(List<Building> bs, LatLng origin) {
    final copy = [...bs];
    copy.sort((a, b) => _distance(origin, a.location)
        .compareTo(_distance(origin, b.location)));
    return copy;
  }

  // ---------------------------------------------------------------------------
  // Geometry + formatting
  // ---------------------------------------------------------------------------

  /// Equirectangular approximation — accurate to ~0.1% across the 322-acre
  /// fairgrounds, and orders of magnitude cheaper than a real haversine.
  double _distance(LatLng a, LatLng b) {
    const r = 6371000.0; // meters
    final aLatRad = a.latitude * math.pi / 180;
    final bLatRad = b.latitude * math.pi / 180;
    final x = (b.longitude - a.longitude) *
        math.pi /
        180 *
        math.cos((aLatRad + bLatRad) / 2);
    final y = (b.latitude - a.latitude) * math.pi / 180;
    return math.sqrt(x * x + y * y) * r;
  }

  /// Returns a friendly "about N minutes" or "right here" string. We use
  /// 1.3 m/s as a leisurely-fairgoer walking pace.
  /// A bare walking-time phrase (no leading "about") so call sites can compose
  /// it as "about $eta from here" without doubling the word ("about about ...").
  String _walkingEta(LatLng a, LatLng b) {
    final meters = _distance(a, b);
    if (meters < 80) return 'less than a minute';
    final minutes = (meters / 1.3 / 60).round();
    if (minutes <= 1) return 'a minute';
    return '$minutes minutes';
  }

  String _formatHour(int hour24) {
    if (hour24 == 0) return '12 AM';
    if (hour24 == 12) return '12 PM';
    if (hour24 < 12) return '$hour24 AM';
    return '${hour24 - 12} PM';
  }

  String _formatMonthDay(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[d.month - 1]} ${d.day}';
  }

  String _formatTime(DateTime d) {
    final h = d.hour == 0
        ? 12
        : (d.hour > 12 ? d.hour - 12 : d.hour);
    final m = d.minute.toString().padLeft(2, '0');
    final ap = d.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $ap';
  }

  /// Normalize an input: lowercase, strip punctuation, collapse whitespace,
  /// drop a few stop-words that don't help retrieval.
  static String _normalize(String s) {
    final lower = s.toLowerCase();
    final cleaned = lower.replaceAll(RegExp(r"[^a-z0-9'\s]"), ' ');
    final collapsed = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
    // Drop possessive apostrophes so "sweet martha's" matches "sweet marthas".
    return collapsed.replaceAll("'", '');
  }
}

class _FoodHit {
  _FoodHit({
    required this.vendor,
    required this.item,
    required this.score,
    this.newFood,
  });
  final Vendor? vendor;
  final MenuItem item;
  final double score;
  final NewFood? newFood;
}

class _VendorHit {
  _VendorHit({required this.vendor, required this.score});
  final Vendor vendor;
  final double score;
}

class _BuildingHit {
  _BuildingHit({required this.building, required this.score});
  final Building building;
  final double score;
}

/// Riverpod provider — depends on [fairDataProvider]. Watch this from the
/// assistant screen; while the data is hydrating the screen should show a
/// skeleton, and once it resolves the engine is ready.
final intentEngineProvider = FutureProvider<IntentEngine>((ref) async {
  final data = await ref.watch(fairDataProvider.future);
  return IntentEngine(data);
});

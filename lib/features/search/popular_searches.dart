import '../personas/persona.dart';

/// Hand-curated, research-backed "popular" search suggestions that the
/// Ask + Find screens render as tappable chips.
///
/// The lists were synthesized from real coverage of the Minnesota State
/// Fair across the StarTribune, MPR, MSP Magazine, Racket, Axios Twin
/// Cities, Andrew Zimmern, and the official mnstatefair.org "must-do"
/// guides. See /docs notes for sourcing — these are intentionally short
/// phrases real fairgoers actually type, not category labels.
class PopularSearches {
  PopularSearches._();

  /// Top fair-food searches.
  static const food = <PopularSearch>[
    PopularSearch('cheese curds',
        'The most-Googled fair food, year after year.'),
    PopularSearch("Sweet Martha's cookies",
        'Top-grossing vendor — ~1M cookies on a busy day.'),
    PopularSearch('Pronto Pups',
        "Perennial 'corn dog vs Pronto Pup' debate fuels the search."),
    PopularSearch('mini donuts',
        "Tom Thumb / Tiny Tim's — follow the cinnamon-sugar smell."),
    PopularSearch('all-you-can-drink milk',
        '\$3 bottomless milk in the Dairy Building — cult favorite.'),
    PopularSearch('Sweet Squeakers',
        'Funnel-cake-battered cheese curds with berry sauce (2025 hit).'),
    PopularSearch('Somali Street Fries',
        'Most-reviewed new food of 2025 across the Twin Cities media.'),
    PopularSearch('pickle pie',
        "Rick's Pizza viral hit — now at two locations."),
    PopularSearch('corn dogs',
        "The other side of the 'is it a Pronto Pup' debate."),
    PopularSearch('deep-fried pickles',
        'Salty-sour staple at Dan Patch and Liggett.'),
  ];

  /// Top "where is..." location-finding queries.
  static const whereIs = <PopularSearch>[
    PopularSearch('nearest restroom',
        'Highest-volume utility lookup — even regulars need help mid-fair.'),
    PopularSearch('parking',
        'Four on-site lots (Snelling, Cleveland Ave B/C/D, Como, Larpenteur) '
        'plus free Park & Ride from 33 metro lots. The Camel Lot opens as '
        'overflow on packed days.'),
    PopularSearch('Giant Slide',
        "First stop for families — the iconic yellow slide."),
    PopularSearch("Sweet Martha's",
        'Three locations on the grounds — find the shortest line.'),
    PopularSearch('butter sculptures',
        'Rotating glass booth in the Dairy Building.'),
    PopularSearch('Miracle of Birth Center',
        'Live calf/lamb/piglet births draw crowds asking directions.'),
    PopularSearch('ATM',
        'Many vendors are cash-only — find the \$-marked locations.'),
    PopularSearch('lost and found',
        'Phones, kids, and keys — police HQ has the registry.'),
    PopularSearch('Skyride',
        'Aerial gondola has multiple stations — pick your endpoint.'),
    PopularSearch('Grandstand',
        'Concert ticketing + gate questions every show night.'),
  ];

  /// Bucket-list experiences fairgoers seek out.
  static const experiences = <PopularSearch>[
    PopularSearch('butter sculpture',
        'Watch Princess Kay finalists carved from 90 lbs of butter.'),
    PopularSearch('crop art',
        '60-year tradition Minnesotans treat as required viewing.'),
    PopularSearch('Princess Kay',
        'Seeing the newly crowned Princess Kay is a generational ritual.'),
    PopularSearch('ride the Giant Slide',
        "Grab a burlap mat — the most-photographed attraction at the fair."),
    PopularSearch('Ye Old Mill',
        '100+ year-old dark boat ride — nostalgia must-do.'),
    PopularSearch('4-H animal showings',
        'Kids showing livestock — the heart of Minnesota at the fair.'),
    PopularSearch('Grandstand concert',
        'Headliner shows anchor many trips to the fair.'),
    PopularSearch('Machinery Hill',
        'Tractors and farm equipment — a north-grounds pilgrimage.'),
    PopularSearch('Skyride across fairgrounds',
        'Best aerial view of the entire fair.'),
    PopularSearch('Princess Kay carving session',
        'See the day\'s finalist transformed into 90 pounds of butter.'),
  ];

  /// The neutral, persona-blind "trending" list. Used as the default when
  /// no persona is selected so first-time fairgoers see the all-time hits.
  static const trending = <PopularSearch>[
    PopularSearch('cheese curds',
        'The single most-Googled fair food.'),
    PopularSearch("Sweet Martha's cookies",
        '~1M cookies on a busy day.'),
    PopularSearch('butter sculpture',
        'Princess Kay carved live in the Dairy Building.'),
    PopularSearch('Giant Slide',
        'Grab a burlap mat.'),
    PopularSearch('crop art',
        '60-year MN tradition — required viewing.'),
    PopularSearch('parking',
        'Four on-site lots + free Park & Ride from 33 metro lots.'),
    PopularSearch('4-H Building',
        '1,800+ judged youth projects across STEM, food, clothing, and arts.'),
    PopularSearch('Grandstand',
        'Concert tickets, gate info, and tonight\'s headliner.'),
  ];

  /// Returns the persona-tailored "trending" list used by the directory's
  /// Most-asked strip. When [persona] is null we fall back to the
  /// universal [trending] hits so first-frame UI never blanks.
  ///
  /// The persona-tailored set is built from `persona.searchHints` (the
  /// same hints powering the home digest) so the two surfaces stay
  /// consistent. A short, human "why" is matched per phrase from a curated
  /// table; unmatched hints get a generic fallback.
  static List<PopularSearch> forPersona(Persona? persona) {
    if (persona == null) return trending;
    final list = <PopularSearch>[];
    for (final phrase in persona.searchHints) {
      list.add(PopularSearch(phrase, _whyFor(phrase, persona)));
    }
    return List.unmodifiable(list);
  }

  /// Curated "why people search this" lines. Falls back to a persona-
  /// flavored sentence so unknown hints still read as a tooltip.
  static String _whyFor(String phrase, Persona persona) {
    final canned = _kWhyByPhrase[phrase.toLowerCase()];
    if (canned != null) return canned;
    return 'Tailored for ${persona.label.toLowerCase()}.';
  }

  // Phrase → one-liner. Keys are lowercased so the lookup is case-blind.
  static const Map<String, String> _kWhyByPhrase = {
    // ── Explorer / first-timer ──────────────────────────────────────────
    "sweet martha's cookies":
        '~1M cookies on a busy day — the fair\'s top-grossing vendor.',
    'cheese curds': 'The single most-Googled fair food.',
    'grandstand': 'Concert ticketing + gate questions every show night.',
    'where to start': "First-timer's must-dos and a smart loop.",

    // ── Foodie ──────────────────────────────────────────────────────────
    'new in 2026':
        'The new-foods list drops in July — this year\'s debut menu.',
    'on a stick':
        'Pork chops, pickles, pies — the fair-on-a-stick canon.',
    'deep fried': 'If it can be battered, the fair has fried it.',
    'mini donuts':
        "Tom Thumb / Tiny Tim's — follow the cinnamon-sugar smell.",
    'bacon': 'Bacon-wrapped everything from corn to pickles.',

    // ── Family ──────────────────────────────────────────────────────────
    'kidway': 'Pint-sized rides for the youngest fairgoers.',
    'chs miracle of birth center':
        'Live calf, lamb, and piglet births — kid catnip.',
    'miracle of birth center':
        'Baby calves, lambs, and piglets born live — staffed by UMN vet students.',
    'giant slide': "Grab a burlap mat — the iconic yellow slide.",
    'skyride': 'Aerial gondola across the fair — best view in town.',
    'free shows':
        'Bandshell, parade routes, street performers — no ticket needed.',
    'nursing room':
        'Quiet, lockable, with a comfy chair — multiple locations.',

    // ── Teen ────────────────────────────────────────────────────────────
    'midway rides':
        '25+ thrill rides at the Mighty Midway — try an armband.',
    'tilt-a-whirl':
        'Minnesota-invented classic — ride a piece of state history.',
    'new 2026':
        'The new-foods list drops in July — this year\'s debut menu.',
    'loaded fries':
        'The teen go-to: cheesy, bacony, sometimes-on-a-stick.',
    'free games':
        'Midway has free-to-play classics tucked between the paid booths.',

    // ── Livestock + 4-H ─────────────────────────────────────────────────
    '4-h building exhibits':
        '1,800+ judged youth projects across STEM, food, clothing, arts & more.',
    '4-h':
        '4-H Building hosts the under-18 makers and showers.',
    'cattle barn': "If you've never met a 1,500-lb steer, today's the day.",
    'horse barn': 'Draft horses, shows, and tack — top-floor viewing.',
    'sheep & poultry':
        'Lambs, roosters, ducks — the loudest barn on the grounds.',
    'animal judging':
        'Watch 4-H kids show stock — the heart of the fair.',
    'purple ribbon auction':
        'Champion 4-H animals auctioned — raised \$1.3M for youth in 2025.',
    'llama costume contest':
        'Sep 3 at 6 PM at Warner Coliseum — a fair cult classic.',
    'kemps little farm hands':
        'Free farm experience for kids ages 3–10 at Wright Ave & Underwood St. '
        'NOT 4-H — run by Kemps/Cargill.',

    // ── Music ───────────────────────────────────────────────────────────
    "tonight's concert":
        'Grandstand headliner schedule — check tonight\'s lineup.',
    'bandshell':
        'Free music all day on the bandshell stage.',
    'free music': 'No-ticket stages all across the grounds.',
    'bonnie raitt': 'Grandstand headliner — a perennial sellout.',

    // ── Accessibility ────────────────────────────────────────────────────
    'wheelchair rental':
        'Available at the West End Market — first-come, first-served.',
    'scooter rental':
        'Power scooters ~\$80/day at kiosks near Gates 2, 5, 9, 16, and 18.',
    'quiet room':
        'Sensory-friendly room in the Education Building.',
    'quiet / sensory room':
        'Sensory-friendly quiet room in the Education Building — low-stimulus, no reservation needed.',
    'restrooms near me':
        'Closest staffed restrooms with accessible stalls.',
    'accessible restrooms':
        'Accessible stalls in every restroom block across the grounds.',
    'accessible parking':
        'Designated lots with shuttle service to all gates.',
    'first aid':
        'Staffed first-aid stations across the grounds, sponsored by Regions Hospital.',
    'ada gate':
        'Gate 16 (Transit Hub) is the most accessible entry point.',

    // ── Driver / parking ─────────────────────────────────────────────────
    'parking lots':
        'Four on-site lots: Snelling Ave (east), Cleveland Ave B/C/D (west), '
        'Como Ave (south), Larpenteur Ave (north) — all \$25/day.',
    'parking lot b':
        'Cleveland Ave Lot B — west-side parking, short walk to Gate 5.',
    'cleveland ave lots':
        'Lots B, C, and D line Cleveland Ave on the west side of the grounds.',
    'parking west':
        'Cleveland Ave lots B/C/D are the closest west-side options.',
    'camel lot':
        'University of Minnesota overflow lot (~½ mile north) — opens when '
        'on-site lots fill; shuttle or short walk to the gates.',
    'atm near me':
        'Many vendors are cash-only — find the nearest ATM on the map.',
    'cash machine':
        'Look for the \$ icon in the map — ATMs at several gate entrances.',
    'ada / accessible parking':
        'Show your placard at any entry booth — ADA spots in every lot.',
    'which gate is closest?':
        'Gate 5 (Snelling/Como) is centrally located for most attractions.',
    'parking cost':
        '\$25/day on-site; free with Park & Ride from 33 off-site lots.',
    'early arrival tip':
        'Arrive before 9 AM on weekends — lots fill fast, gates are quiet.',
    're-enter after parking':
        'Get hand-stamped on the way out to re-enter the same day free.',

    // ── Transit rider ────────────────────────────────────────────────────
    'park & ride lots':
        '33 lots across the Twin Cities — free buses straight to Gate 16.',
    'gate 16 transit hub':
        'Bus drop-off, bike corrals, rideshare zone — the easiest entry.',
    'metro transit bus':
        'Express service drops off at Gate 16 — standard fare.',
    'bike corral':
        'Free, staffed bike corrals at North, East, and South gates.',
    'rideshare drop-off':
        'Dedicated rideshare lane on Como Ave — fastest pickup spot.',
    'shuttle schedule':
        'First bus 8 AM; last bus from fair 11:30 PM (9:30 on Labor Day).',

    // ── Food / beverage discovery ─────────────────────────────────────────
    'craft beer':
        'Local Minnesota breweries pour at the fair — Surly, Summit, and more.',
    'beer near me':
        'Tap the "🍺 Craft beer" chip in Find to see all beer vendors nearby.',
    'cocktails':
        'Frozen margaritas, old fashioneds, and craft cocktails at multiple spots.',
    'wine bar':
        'Minnesota wines and national labels at several on-grounds wine bars.',
    'food on a stick':
        'Pork chops, pickles, cheesecake, pies — the fair-on-a-stick canon.',
    'vegetarian options':
        'More plant-based choices than ever — use the 🥗 filter in Find.',
    'vegan food':
        'Vegan doughnuts, ube soft serve, agua fresca, and more in 2026.',
    'gluten free':
        'Use the 🌾 Gluten free chip in Find — growing options every year.',
  };
}

class PopularSearch {
  const PopularSearch(this.phrase, this.why);
  final String phrase;

  /// One-sentence "why people search this" — useful for tooltips and
  /// subtitle text when rendering as a richer card.
  final String why;
}

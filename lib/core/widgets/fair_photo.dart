import 'package:flutter/material.dart';

/// Hand-curated CC-licensed photographs of the Minnesota State Fair from
/// Wikimedia Commons. Use these instead of generic icons wherever the UI
/// benefits from a human, recognizable image.
///
/// All photos verified accessible 2026-05-23. License + attribution lives
/// here so we can render an attribution chip wherever we use them.
class FairPhotos {
  FairPhotos._();

  // Wikimedia thumbnail URLs (1280px wide) — same content, ~150KB instead
  // of 30MB. Pattern: /commons/thumb/<path>/<file>/1280px-<file>
  static const grandstandExterior = FairPhoto(
    id: 'grandstand_exterior',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/d/df/Minnesota_State_Fairgrounds_Grandstand.jpg/1280px-Minnesota_State_Fairgrounds_Grandstand.jpg',
    attribution: 'Chad Davis · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'The Grandstand at the Minnesota State Fairgrounds',
  );

  static const crowdsGrandstand = FairPhoto(
    id: 'crowds_grandstand',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/f/fb/Minnesota_State_Fair_Crowds_and_Grandstand_2018_%2843647235764%29.jpg/1280px-Minnesota_State_Fair_Crowds_and_Grandstand_2018_%2843647235764%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Fairgoers streaming toward the Grandstand',
  );

  static const skyride = FairPhoto(
    id: 'skyride',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/1/18/Minnesota_State_Fair_Skyride_-_A_crowd_below_the_sky_ride_%2844315264642%29.jpg/1280px-Minnesota_State_Fair_Skyride_-_A_crowd_below_the_sky_ride_%2844315264642%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY-SA 2.0',
    caption: 'Skyride gondolas above the crowd',
  );

  static const cattleBarn = FairPhoto(
    id: 'cattle_barn',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/b/b1/Cattle_Barn_at_the_Minnesota_State_Fair_%2846676748814%29.jpg/1280px-Cattle_Barn_at_the_Minnesota_State_Fair_%2846676748814%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Cattle Barn exterior',
  );

  static const cheeseCurds = FairPhoto(
    id: 'cheese_curds',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/4/48/The_Mouth_Trap_Cheese_Curds_at_Minnesota_State_Fair_%2843735661174%29.jpg/1280px-The_Mouth_Trap_Cheese_Curds_at_Minnesota_State_Fair_%2843735661174%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Mouth Trap cheese curds',
  );

  static const roastedCorn = FairPhoto(
    id: 'roasted_corn',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a0/Corn_Roast_-_Minnesota_State_Fair_Food_%2829438273517%29.jpg/1280px-Corn_Roast_-_Minnesota_State_Fair_Food_%2829438273517%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY-SA 2.0',
    caption: 'Roasted corn on the cob',
  );

  static const pigSwineBarn = FairPhoto(
    id: 'pig_swine_barn',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/5/59/Minnesota_Pork_Board_-_State_Fair_Pig_Swine_Barn_%2829515171687%29.jpg/1280px-Minnesota_Pork_Board_-_State_Fair_Pig_Swine_Barn_%2829515171687%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Pork Board exhibit in the Swine Barn',
  );

  // ────────────────────────────────────────────────────────────────────
  // Additional verified photos — vendors, attractions, exhibits, gates
  // ────────────────────────────────────────────────────────────────────

  static const sweetMarthas = FairPhoto(
    id: 'sweet_marthas',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/0/06/MNSF_SweetMarthasCookies.JPG/1280px-MNSF_SweetMarthasCookies.JPG',
    attribution: 'BenFranske · Wikimedia Commons',
    license: 'CC-BY-SA 3.0',
    caption: "Sweet Martha's Cookie Jar booth",
  );

  static const tinyTimsMiniDonuts = FairPhoto(
    id: 'tiny_tims_mini_donuts',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/8/84/MNSF_TinyTimsDoughnuts.JPG/1280px-MNSF_TinyTimsDoughnuts.JPG',
    attribution: 'BenFranske · Wikimedia Commons',
    license: 'CC-BY-SA 3.0',
    caption: "Tiny Tim's mini donut booth",
  );

  static const giantSlideDay = FairPhoto(
    id: 'giant_slide_day',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0b/Giant_Slide-Minnesota_State_Fair.jpg/1280px-Giant_Slide-Minnesota_State_Fair.jpg',
    attribution: 'Amy Mingo · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'The Giant Slide',
  );

  static const giantSlideNight = FairPhoto(
    id: 'giant_slide_night',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/e/ef/The_Giant_Slide_%281305884398%29.jpg/1280px-The_Giant_Slide_%281305884398%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'The Giant Slide illuminated at night',
  );

  static const mightyMidway = FairPhoto(
    id: 'mighty_midway',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/9/98/Midway-Minnesota_State_Fair-2006.jpg/1280px-Midway-Minnesota_State_Fair-2006.jpg',
    attribution: 'Xopher Smith · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Rides on the Mighty Midway',
  );

  static const ferrisWheelDusk = FairPhoto(
    id: 'ferris_wheel_dusk',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/d/d8/Midway-20070903.jpg/1280px-Midway-20070903.jpg',
    attribution: 'Bala · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Ferris wheel on the Midway at dusk',
  );

  static const princessKayButter = FairPhoto(
    id: 'princess_kay_butter',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0b/PrincessKay.jpg/1280px-PrincessKay.jpg',
    attribution: 'Jonathunder · Wikimedia Commons',
    license: 'CC-BY-SA 3.0',
    caption: 'Sculpting a Princess Kay butter bust in the Dairy Building',
  );

  static const cropArtButtons = FairPhoto(
    id: 'crop_art_buttons',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/6/65/Crop_art_buttons_at_the_Minnesota_State_Fair_%2853955976321%29.jpg/1280px-Crop_art_buttons_at_the_Minnesota_State_Fair_%2853955976321%29.jpg',
    attribution: 'Lorie Shaull · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Crop art buttons on display',
  );

  static const sheep = FairPhoto(
    id: 'sheep',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/f/fb/2022_Minnesota_State_Fair_-_Sheep.jpg/1280px-2022_Minnesota_State_Fair_-_Sheep.jpg',
    attribution: 'Thomson200 · Wikimedia Commons',
    license: 'CC0 1.0',
    caption: 'Sheep at the Fair',
  );

  static const sheepBarn = FairPhoto(
    id: 'sheep_barn',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/8/8f/MNSF_SheepBarn.JPG/1280px-MNSF_SheepBarn.JPG',
    attribution: 'BenFranske · Wikimedia Commons',
    license: 'CC-BY-SA 3.0',
    caption: 'Sheep & Dairy Goat Barn',
  );

  static const draftHorses = FairPhoto(
    id: 'draft_horses',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/0/08/Draft_horses-Minnesota.-2006.jpg/1280px-Draft_horses-Minnesota.-2006.jpg',
    attribution: 'Amy Mingo · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Draft horses at the Fair',
  );

  static const fourHBuilding = FairPhoto(
    id: 'four_h_building',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/4/47/4-H_Building_at_Minnesota_State_Fair_%2843543914815%29.jpg/1280px-4-H_Building_at_Minnesota_State_Fair_%2843543914815%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Art Deco 4-H Building',
  );

  static const entranceGateBack = FairPhoto(
    id: 'entrance_gate_back',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/1/14/MNSF_EntranceBk.JPG/1280px-MNSF_EntranceBk.JPG',
    attribution: 'BenFranske · Wikimedia Commons',
    license: 'CC-BY-SA 3.0',
    caption: 'Back of the main Snelling entrance gate',
  );

  static const comoGate = FairPhoto(
    id: 'como_gate',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/9/94/Minnesota_State_Fair_Traffic_on_Como_Avenue_and_Entrance_Gate_19_%2842555863080%29.jpg/1280px-Minnesota_State_Fair_Traffic_on_Como_Avenue_and_Entrance_Gate_19_%2842555863080%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Traffic on Como Avenue at Gate 19',
  );

  static const skyrideLookup = FairPhoto(
    id: 'skyride_lookup',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/7/7f/Minnesota_State_Fair%2C_Skyride_%2852337871142%29.jpg/1280px-Minnesota_State_Fair%2C_Skyride_%2852337871142%29.jpg',
    attribution: 'Chad Davis · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Looking up at the Skyride',
  );

  static const fairgroundsAerial = FairPhoto(
    id: 'fairgrounds_aerial',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/9/9c/AerialUMN-SP012506.jpg/1280px-AerialUMN-SP012506.jpg',
    attribution: "Bobak Ha'Eri · Wikimedia Commons",
    license: 'CC-BY-SA 2.5',
    caption: 'Aerial view of the Fairgrounds and U of M St. Paul campus',
  );

  // ── New verified photos added 2026-06-01 ────────────────────────────────
  // All URLs verified against Wikimedia Commons. Each entry cites the
  // specific Commons page so they can be re-checked against the live URL.

  /// MNSF_SpaceTower.JPG — BenFranske, CC BY-SA 3.0/GFDL
  /// Commons: commons.wikimedia.org/wiki/File:MNSF_SpaceTower.JPG
  static const spaceTower = FairPhoto(
    id: 'space_tower',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/1/1a/MNSF_SpaceTower.JPG/1280px-MNSF_SpaceTower.JPG',
    attribution: 'BenFranske · Wikimedia Commons',
    license: 'CC-BY-SA 3.0',
    caption: 'The Space Tower at the Minnesota State Fairgrounds',
  );

  /// MNSF_YeOldMill.JPG — BenFranske, CC BY-SA 3.0/GFDL
  /// Commons: commons.wikimedia.org/wiki/File:MNSF_YeOldMill.JPG
  static const yeOldMill = FairPhoto(
    id: 'ye_old_mill',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a3/MNSF_YeOldMill.JPG/1280px-MNSF_YeOldMill.JPG',
    attribution: 'BenFranske · Wikimedia Commons',
    license: 'CC-BY-SA 3.0',
    caption: 'Ye Old Mill dark boat ride entrance',
  );

  /// Fish_at_Minnesota_DNR...jpg — Tony Webster, CC BY 2.0
  /// Commons: commons.wikimedia.org/wiki/File:Fish_at_Minnesota_DNR_(Department_of_Natural_Resources)_Building,_State_Fair_(30583803748).jpg
  static const dnrBuildingFish = FairPhoto(
    id: 'dnr_building_fish',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/3/30/Fish_at_Minnesota_DNR_%28Department_of_Natural_Resources%29_Building%2C_State_Fair_%2830583803748%29.jpg/1280px-Fish_at_Minnesota_DNR_%28Department_of_Natural_Resources%29_Building%2C_State_Fair_%2830583803748%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Live fish in the aquarium at the DNR Building, Minnesota State Fair',
  );

  /// Machinery_Hill-Minnesota.jpg — Amy Mingo, CC BY 2.0
  /// Commons: commons.wikimedia.org/wiki/File:Machinery_Hill-Minnesota.jpg
  static const machineryHill = FairPhoto(
    id: 'machinery_hill',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e1/Machinery_Hill-Minnesota.jpg/1280px-Machinery_Hill-Minnesota.jpg',
    attribution: 'Amy Mingo · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'John Deere tractors on display at Machinery Hill',
  );

  /// CornDogs.JPG — BenFranske, CC BY-SA 3.0/GFDL
  /// Corn dogs photographed at the Minnesota State Fair.
  /// Commons: commons.wikimedia.org/wiki/File:CornDogs.JPG
  static const cornDogs = FairPhoto(
    id: 'corn_dogs',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/b/b5/CornDogs.JPG/1280px-CornDogs.JPG',
    attribution: 'BenFranske · Wikimedia Commons',
    license: 'CC-BY-SA 3.0',
    caption: 'Corn dogs (Pronto Pup style) at the Minnesota State Fair',
  );

  /// Corn_Roast_-_Minnesota_State_Fair_(48659817482).jpg — Tony Webster, CC BY-SA 2.0
  /// Shows the full Corn Roast booth facade with the giant corn sculpture.
  /// Commons: commons.wikimedia.org/wiki/File:Corn_Roast_-_Minnesota_State_Fair_(48659817482).jpg
  static const cornRoastBooth = FairPhoto(
    id: 'corn_roast_booth',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0b/Corn_Roast_-_Minnesota_State_Fair_%2848659817482%29.jpg/1280px-Corn_Roast_-_Minnesota_State_Fair_%2848659817482%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY-SA 2.0',
    caption: 'The Corn Roast booth with its iconic giant corn sculpture',
  );

  /// Batter_Dipped_Deep_Fried_Twinkies...jpg — Tony Webster, CC BY 2.0
  /// Shows the Deep Fried Twinkies vendor stand at the 2018 fair.
  /// Commons: commons.wikimedia.org/wiki/File:Batter_Dipped_Deep_Fried_Twinkies_-_Minnesota_State_Fair_(44403873722).jpg
  static const deepFriedTwinkies = FairPhoto(
    id: 'deep_fried_twinkies',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/a/ad/Batter_Dipped_Deep_Fried_Twinkies_-_Minnesota_State_Fair_%2844403873722%29.jpg/1280px-Batter_Dipped_Deep_Fried_Twinkies_-_Minnesota_State_Fair_%2844403873722%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Deep Fried Twinkies vendor stand at the Minnesota State Fair',
  );

  /// MinnesotaStateFairSkyride2006.JPG — Jonathunder, CC BY-SA 3.0/GFDL
  /// Gondola chairs in flight across the fairgrounds.
  /// Commons: commons.wikimedia.org/wiki/File:MinnesotaStateFairSkyride2006.JPG
  static const skyride2006 = FairPhoto(
    id: 'skyride_2006',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/4/40/MinnesotaStateFairSkyride2006.JPG/1280px-MinnesotaStateFairSkyride2006.JPG',
    attribution: 'Jonathunder · Wikimedia Commons',
    license: 'CC-BY-SA 3.0',
    caption: 'Sky Glider gondola chairs crossing the Minnesota State Fairgrounds',
  );

  // ── New verified photos — added 2026-06-01 (batch 2) ─────────────────────

  /// International Bazaar — Island Noodles food vendor.
  /// Commons: commons.wikimedia.org/wiki/File:Island_Noodles_at_the_Minnesota_State_Fair_International_Bazaar_7992924987_o.jpg
  static const internationalBazaarVendor = FairPhoto(
    id: 'international_bazaar_vendor',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a4/Island_Noodles_at_the_Minnesota_State_Fair_International_Bazaar_7992924987_o.jpg/1280px-Island_Noodles_at_the_Minnesota_State_Fair_International_Bazaar_7992924987_o.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY-SA 3.0',
    caption: 'Food vendor at the International Bazaar, Minnesota State Fair',
  );

  /// International Bazaar — wok cooking action shot.
  /// Commons: commons.wikimedia.org/wiki/File:Wok_Fire_(7992923523).jpg
  static const internationalBazaarWok = FairPhoto(
    id: 'international_bazaar_wok',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/7/70/Wok_Fire_%287992923523%29.jpg/1280px-Wok_Fire_%287992923523%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Wok cooking at the International Bazaar',
  );

  /// Fair entrance gate with crowds.
  /// Commons: commons.wikimedia.org/wiki/File:Fairgoers_enter_the_Minnesota_State_Fair_on_opening_day_morning_(48604203231).jpg
  static const fairEntrance = FairPhoto(
    id: 'fair_entrance',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e4/Fairgoers_enter_the_Minnesota_State_Fair_on_opening_day_morning_%2848604203231%29.jpg/1280px-Fairgoers_enter_the_Minnesota_State_Fair_on_opening_day_morning_%2848604203231%29.jpg',
    attribution: 'Lorie Shaull · Wikimedia Commons',
    license: 'CC-BY-SA 2.0',
    caption: 'Fairgoers entering the Minnesota State Fair on opening day',
  );

  /// Skyride gondola over fairgrounds crowds.
  /// Commons: commons.wikimedia.org/wiki/File:Minnesota_State_Fair_Skyride_(7992936587).jpg
  static const skyrideOverCrowd = FairPhoto(
    id: 'skyride_over_crowd',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/c/cf/Minnesota_State_Fair_Skyride_%287992936587%29.jpg/1280px-Minnesota_State_Fair_Skyride_%287992936587%29.jpg',
    attribution: 'Tony Webster · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Skyride gondola above fairgoers',
  );

  /// Fair crowd / general atmosphere (2010).
  /// Commons: commons.wikimedia.org/wiki/File:2010_MN_State_Fair_crowd.JPG
  static const fairCrowd = FairPhoto(
    id: 'fair_crowd',
    url:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/f/ff/2010_MN_State_Fair_crowd.JPG/1280px-2010_MN_State_Fair_crowd.JPG',
    attribution: 'Anndelion · Wikimedia Commons',
    license: 'CC-BY 3.0',
    caption: 'Afternoon crowd at the Minnesota State Fair',
  );

  /// Map building ID → photo (where we have one). Used by detail sheets to
  /// show a hero image for the tapped building. Buildings not in this map
  /// fall back to no hero (just the existing category disc + name layout).
  /// IDs verified against assets/data/buildings.json.
  static const Map<String, FairPhoto> byBuildingId = {
    'grandstand': grandstandExterior,
    'cattle-barn': cattleBarn,
    'giant-slide': giantSlideDay,
    // space-tower: updated from generic skyrideLookup to the actual tower photo.
    'space-tower': spaceTower,
    'mighty-midway': mightyMidway,
    'kidway': ferrisWheelDusk,
    'dairy-building': princessKayButter,
    'sheep-poultry-barn': sheepBarn,
    'horse-barn': draftHorses,
    'swine-area': pigSwineBarn,
    'agriculture-horticulture-building': cropArtButtons,
    'food-building': cheeseCurds,
    'haunted-house': mightyMidway,
    'international-bazaar': internationalBazaarVendor,  // verified CC photo
    'leinie-lodge-bandshell': crowdsGrandstand,  // kept for backwards compat
    'luther-auto-bandshell': crowdsGrandstand,   // 2026 renamed sponsor
    // New entries — verified June 2026.
    'ye-old-mill': yeOldMill,
    'dnr-building': dnrBuildingFish,
    'skyride': skyride2006,
  };

  /// Map vendor ID → photo. Detail sheet looks up by ID first, then by
  /// fuzzy lowercase-name match via [lookupVendorPhotoByName].
  /// IDs verified against assets/data/vendors.json.
  static const Map<String, FairPhoto> byVendorId = {
    'mouth-trap-cheese-curds': cheeseCurds,
    'sweet-marthas-grandstand': sweetMarthas,
    'sweet-marthas-carnes': sweetMarthas,
    'sweet-marthas-north-end': sweetMarthas,
    'tiny-tim-donuts': tinyTimsMiniDonuts,
    'tom-thumb-mini-donuts': tinyTimsMiniDonuts,
    // cornRoastBooth shows the full booth facade with the iconic corn sculpture
    // (a better hero than the food close-up for a detail page).
    'corn-roast': cornRoastBooth,
    'solems': cheeseCurds,
    'richies-cheese-curd-tacos': cheeseCurds,
    // pronto-pups: replaced wrong tinyTimsMiniDonuts with actual corn dog
    // photo taken at the Minnesota State Fair (BenFranske, CornDogs.JPG).
    'pronto-pups': cornDogs,
  };

  /// Fuzzy fallback lookup — given a vendor name (any case), returns the
  /// first photo whose key substring matches.
  static FairPhoto? lookupVendorPhotoByName(String name) {
    final lc = name.toLowerCase();
    if (lc.contains('sweet martha')) return sweetMarthas;
    if (lc.contains('tiny tim') || lc.contains('tom thumb')) {
      return tinyTimsMiniDonuts;
    }
    if (lc.contains('mouth trap') || lc.contains('cheese curd')) {
      return cheeseCurds;
    }
    if (lc.contains('corn roast') || lc.contains('roasted corn')) {
      // Use the booth photo for detail page hero — it shows the actual vendor.
      return cornRoastBooth;
    }
    if (lc.contains('pronto pup') || lc.contains('prontopup')) {
      return cornDogs;
    }
    if (lc.contains('deep fry') || lc.contains('deep-fry') ||
        lc.contains('twinkie')) {
      return deepFriedTwinkies;
    }
    return null;
  }

  // ── Grandstand performer photos ───────────────────────────────────────────
  // All URLs verified on Wikimedia Commons. Licenses confirmed free.
  // Sources checked June 2026.

  /// Bonnie Raitt — Public Domain (White House official photo, Adam Schultz)
  /// Kennedy Center Honors at the White House, December 8, 2024. US government work.
  static const bonnieRaitt = FairPhoto(
    id: 'bonnie_raitt',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e7/Bonnie_Raitt_on_December_8%2C_2024_in_the_White_House_Oval_Office_%28cropped%29.jpg/1280px-Bonnie_Raitt_on_December_8%2C_2024_in_the_White_House_Oval_Office_%28cropped%29.jpg',
    attribution: 'Adam Schultz / White House · Wikimedia Commons',
    license: 'Public Domain',
    caption: 'Bonnie Raitt — December 2024',
  );

  /// Weird Al Yankovic — CC-BY 2.0 (Super Festivals)
  /// GalaxyCon Richmond, March 2025. Recent photo.
  static const weirdAl = FairPhoto(
    id: 'weird_al',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/f/f8/Weird_Al_Yankovic_Photo_Op_GalaxyCon_Richmond_2025_%28portrait%29.jpg/1280px-Weird_Al_Yankovic_Photo_Op_GalaxyCon_Richmond_2025_%28portrait%29.jpg',
    attribution: 'Super Festivals · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: '"Weird Al" Yankovic — 2025',
  );

  /// Jimmy Jam & Terry Lewis together — CC-BY 4.0 (TeeJaai)
  /// Photographed September 27, 2025. Both producers visible. Third person also present.
  static const jimmyJam = FairPhoto(
    id: 'jimmy_jam_terry_lewis',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/a/af/Henry_The_III_with_Jimmy_Jam_and_Terry_Lewis.jpg/1280px-Henry_The_III_with_Jimmy_Jam_and_Terry_Lewis.jpg',
    attribution: 'TeeJaai · Wikimedia Commons',
    license: 'CC-BY 4.0',
    caption: 'Jimmy Jam & Terry Lewis — 2025',
  );

  /// Sierra Ferrell — CC-BY-SA 4.0
  /// Portrait, October 2022. Verified Wikimedia.
  static const sierraFerrell = FairPhoto(
    id: 'sierra_ferrell',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/7/7d/Sierra_Ferrell.jpg/1280px-Sierra_Ferrell.jpg',
    attribution: 'Radcliffe Kelso · Wikimedia Commons',
    license: 'CC-BY-SA 4.0',
    caption: 'Sierra Ferrell',
  );

  /// Tommy James & The Shondells — CC-BY-SA 3.0 (Jonathan Schilling)
  /// Free outdoor concert, New Jersey, June 12, 2010. 2304x1536px, 1280px capable.
  static const tommyJames = FairPhoto(
    id: 'tommy_james',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/5c/Tommy_James_and_the_Shondells_2010.jpg/1280px-Tommy_James_and_the_Shondells_2010.jpg',
    attribution: 'Jonathan Schilling · Wikimedia Commons',
    license: 'CC-BY-SA 3.0',
    caption: 'Tommy James & The Shondells',
  );

  /// Peter Noone — CC-BY 2.0 (Cindy Funk)
  /// Peter Noone performing live, 2007. Verified Wikimedia.
  static const peterNoone = FairPhoto(
    id: 'peter_noone',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/82/Peter_Noone.jpg/1280px-Peter_Noone.jpg',
    attribution: 'Cindy Funk · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Peter Noone (Herman\'s Hermits)',
  );

  /// Rod Stewart — CC-BY-SA 4.0 (Michael Cohn)
  /// Coca-Cola Amphitheater, Birmingham AL, 2025. Very recent. Verified Wikimedia.
  static const rodStewart = FairPhoto(
    id: 'rod_stewart',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e7/Rod_Stewart_at_Coca-Cola_Amphitheater%2C_Birmingham%2C_Alabama_2025.jpg/1280px-Rod_Stewart_at_Coca-Cola_Amphitheater%2C_Birmingham%2C_Alabama_2025.jpg',
    attribution: 'Michael Cohn · Wikimedia Commons',
    license: 'CC-BY-SA 4.0',
    caption: 'Rod Stewart — 2025',
  );

  /// Richard Marx — CC-BY-SA 4.0 (Michael Cohn)
  /// Birmingham AL, 2025. Same tour as Rod Stewart. Verified Wikimedia.
  static const richardMarx = FairPhoto(
    id: 'richard_marx',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/2/20/Richard_Marx%2C_Birmingham%2C_AL_2025_%28cropped%29.jpg/1280px-Richard_Marx%2C_Birmingham%2C_AL_2025_%28cropped%29.jpg',
    attribution: 'Michael Cohn · Wikimedia Commons',
    license: 'CC-BY-SA 4.0',
    caption: 'Richard Marx — 2025',
  );

  /// AJR — Public Domain (U.S. Army / Elsi Delgado)
  /// Performing "Bang!" for U.S. soldiers, Powidz, Poland, September 4, 2023.
  /// 6240x4160px original, 1280px thumbnail confirmed valid.
  static const ajr = FairPhoto(
    id: 'ajr',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/53/AJR_Bang_Powidz_2023.jpg/1280px-AJR_Bang_Powidz_2023.jpg',
    attribution: 'Elsi Delgado / U.S. Army · Wikimedia Commons',
    license: 'Public Domain',
    caption: 'AJR performing — 2023',
  );

  /// Brad Paisley — Public Domain (US Government / White House)
  /// Performing at the White House, 2009. Pete Souza photographer.
  static const bradPaisley = FairPhoto(
    id: 'brad_paisley',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/58/Brad_Paisley_at_the_White_House.jpg/1280px-Brad_Paisley_at_the_White_House.jpg',
    attribution: 'Pete Souza / White House · Wikimedia Commons',
    license: 'Public Domain',
    caption: 'Brad Paisley',
  );

  /// TLC — CC-BY 2.0 (The Come Up Show)
  /// Performing at TD Echo Beach, Toronto, September 2016. Verified Wikimedia.
  static const tlc = FairPhoto(
    id: 'tlc',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/84/TLC_2016.jpg/1280px-TLC_2016.jpg',
    attribution: 'The Come Up Show · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'TLC',
  );

  /// Salt-N-Pepa — CC-BY 2.0 (David Burke)
  /// Performing at Canberra Theatre, November 2013. Verified Wikimedia.
  static const saltNPepa = FairPhoto(
    id: 'salt_n_pepa',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/1/14/Salt-n-Pepa_2013.jpg/1280px-Salt-n-Pepa_2013.jpg',
    attribution: 'David Burke · Wikimedia Commons',
    license: 'CC-BY 2.0',
    caption: 'Salt-N-Pepa',
  );

  /// En Vogue — CC-BY-SA 4.0 (Cultureinject)
  /// Terry Ellis, Rhona Bennett, and Cindy Herron — studio photo, December 2017.
  /// Explicitly named in file title. Used on Wikipedia En Vogue article.
  static const enVogue = FairPhoto(
    id: 'en_vogue',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/4/47/En_Vogue_is_Terry_Ellis_Rhona_Bennett_and_Cindy_Herron.jpg/1280px-En_Vogue_is_Terry_Ellis_Rhona_Bennett_and_Cindy_Herron.jpg',
    attribution: 'Cultureinject · Wikimedia Commons',
    license: 'CC-BY-SA 4.0',
    caption: 'En Vogue — Terry Ellis, Rhona Bennett, Cindy Herron',
  );

  /// HARDY (Michael Wilson Hardy) — CC BY-SA 4.0 (Tanner Gallagher)
  /// On tour bus before concert in South Carolina, January 2020.
  /// Original is 828x919px — use direct URL (no 1280px thumbnail available).
  static const hardy = FairPhoto(
    id: 'hardy',
    url: 'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0b/Hardy_chilling_on_tour_bus_before_concert_in_South_Carolina.jpg/800px-Hardy_chilling_on_tour_bus_before_concert_in_South_Carolina.jpg',
    attribution: 'Tanner Gallagher · Wikimedia Commons',
    license: 'CC-BY-SA 4.0',
    caption: 'HARDY',
  );

  /// Map concert event IDs → performer photo.
  /// HARDY has no free Wikimedia photo — falls back to Grandstand venue photo.
  static const Map<String, FairPhoto> byConcertEventId = {
    'concert-bonnie-raitt':        bonnieRaitt,
    'concert-weird-al':            weirdAl,
    'concert-jimmy-jam-terry-lewis': jimmyJam,
    'concert-sierra-ferrell':      sierraFerrell,
    'concert-tommy-james':         tommyJames,
    'concert-rod-stewart':         rodStewart,
    'concert-ajr':                 ajr,
    'concert-brad-paisley':        bradPaisley,
    'concert-tlc-salt-n-pepa':     tlc,
    // HARDY: no free Wikimedia photo available — falls back to venue photo
    // 'concert-hardy': crowdsGrandstand,
  };
}

class FairPhoto {
  const FairPhoto({
    required this.id,
    required this.url,
    required this.attribution,
    required this.license,
    required this.caption,
  });
  final String id;
  final String url;
  final String attribution;
  final String license;
  final String caption;
}

/// Network image wrapper that:
///   - Sets a proper User-Agent so Wikimedia Commons doesn't reject us
///   - Renders a slate-100 placeholder with subtle shimmer
///   - Falls back to a neutral gradient on error (no broken-image icon)
class FairNetworkImage extends StatelessWidget {
  const FairNetworkImage({
    super.key,
    required this.photo,
    this.fit = BoxFit.cover,
    this.height,
    this.width,
    this.borderRadius,
  });

  final FairPhoto photo;
  final BoxFit fit;
  final double? height;
  final double? width;
  final BorderRadius? borderRadius;

  static const _userAgent =
      'MnStateFairApp/1.0 (https://github.com/keithgulbro/MN-State-Fair; '
      'flutter; cached_network_image)';

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.zero;
    return ClipRRect(
      borderRadius: radius,
      child: Image.network(
        photo.url,
        fit: fit,
        height: height,
        width: width,
        headers: const {'User-Agent': _userAgent},
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return _Placeholder(height: height, width: width);
        },
        errorBuilder: (context, error, stack) {
          debugPrint('FairNetworkImage error: $error for ${photo.url}');
          return _Placeholder(height: height, width: width);
        },
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({this.height, this.width});
  final double? height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    // Theme-aware placeholder: a light gray block would glare in dark mode, so
    // lean on the surface-container roles which invert with the active scheme.
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.surfaceContainerHigh,
            scheme.surfaceContainerHighest,
          ],
        ),
      ),
    );
  }
}

/// Tiny attribution chip — show in a corner of any displayed photo so we
/// satisfy CC-BY's attribution requirement without being intrusive.
class PhotoAttributionChip extends StatelessWidget {
  const PhotoAttributionChip({super.key, required this.photo});
  final FairPhoto photo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Text(
          photo.attribution,
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.92),
            fontSize: 11,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
      ),
    );
  }
}

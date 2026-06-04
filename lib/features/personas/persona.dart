import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/fair_colors.dart';

/// A curated "lens" on the fair, matched to a specific kind of fairgoer.
///
/// Personas are the user's framing for "what's relevant to me right now" —
/// each one drives a different home digest, a different default Find filter
/// chip, and a different ranking when the AI assistant has ambiguous input.
///
/// The personas were designed against the user's explicit examples:
///   * The 13-year-old chasing new food / the Midway
///   * The family with little kids
///   * The livestock + 4-H enthusiast
///   * The music + Grandstand-concert fan
///   * The first-time fairgoer
///   * The accessibility-first visitor (mobility, sensory needs)
@immutable
class Persona {
  const Persona({
    required this.id,
    required this.label,
    required this.tagline,
    required this.icon,
    required this.color,
    required this.searchHints,
    required this.featuredCategories,
    required this.skipsByDefault,
  });

  final String id;
  final String label;
  final String tagline;
  final IconData icon;
  final Color color;

  /// Quick-search suggestions surfaced on the home digest for this persona.
  final List<String> searchHints;

  /// Building / vendor categories to bubble to the top of curated lists.
  final List<String> featuredCategories;

  /// Categories de-emphasized for this persona (still findable via search;
  /// just not surfaced in the home digest).
  final List<String> skipsByDefault;

  static const Persona explorer = Persona(
    id: 'explorer',
    label: 'First-time fairgoer',
    tagline: 'Just tell me where to start and what to try.',
    icon: Symbols.travel_explore_rounded,
    color: FairColors.barnRed,
    searchHints: [
      'Sweet Martha\'s cookies',
      'Cheese curds',
      'Grandstand',
      'Where to start',
    ],
    featuredCategories: [
      'food',
      'entertainment',
      'midway',
      'info',
    ],
    skipsByDefault: [],
  );

  static const Persona foodie = Persona(
    id: 'foodie',
    label: 'Foodie',
    tagline: 'I came for the food. All 1,600+ options of it.',
    icon: Symbols.restaurant_rounded,
    color: FairColors.barnRed,
    searchHints: [
      'New in 2026',
      'On a stick',
      'Deep fried',
      'Mini donuts',
      'Cheese curds',
      'Bacon',
    ],
    featuredCategories: ['food', 'drink'],
    skipsByDefault: ['livestock', 'agriculture'],
  );

  static const Persona family = Persona(
    id: 'family',
    label: 'Family with kids',
    tagline: 'Strollers, nursing rooms, Kidway, and patience.',
    icon: Symbols.family_restroom_rounded,
    color: FairColors.midwayPink,
    searchHints: [
      'Kidway',
      'Miracle of Birth Center',
      'Giant Slide',
      'Skyride',
      'Free shows',
      'Nursing room',
    ],
    featuredCategories: ['kidway', 'midway', 'livestock', 'entertainment'],
    skipsByDefault: ['concert', 'drink'],
  );

  static const Persona teen = Persona(
    id: 'teen',
    label: 'Teen',
    tagline: 'New food, Midway, and things to post about.',
    icon: Symbols.skateboarding_rounded,
    color: FairColors.cornYellowDark,
    searchHints: [
      'Midway rides',
      'Tilt-a-Whirl',
      'New 2026',
      'Loaded fries',
      'Free games',
    ],
    featuredCategories: ['midway', 'food', 'entertainment'],
    skipsByDefault: ['agriculture', 'info'],
  );

  static const Persona livestock = Persona(
    id: 'livestock',
    label: 'Livestock + 4-H',
    tagline: 'Barns, ribbons, and the Purple Ribbon Auction.',
    icon: Symbols.pets_rounded,
    color: FairColors.dirtBrown,
    searchHints: [
      'Cattle Barn',
      'Horse Barn',
      'Sheep & Poultry',
      'Animal judging',
      'Miracle of Birth Center',
      '4-H',
    ],
    featuredCategories: [
      'livestock',
      'agriculture',
      'exhibit',
    ],
    skipsByDefault: ['midway', 'kidway'],
  );

  static const Persona music = Persona(
    id: 'music',
    label: 'Music lover',
    tagline: 'Grandstand or bust. Show me tonight\'s lineup.',
    icon: Symbols.music_note_rounded,
    color: FairColors.lakeBlueDark,
    searchHints: [
      'Grandstand',
      'Tonight\'s concert',
      'Bandshell',
      'Free music',
      'Bonnie Raitt',
    ],
    featuredCategories: ['concert', 'entertainment'],
    skipsByDefault: ['livestock', 'agriculture'],
  );

  static const Persona accessibility = Persona(
    id: 'accessibility',
    label: 'Accessibility-first',
    tagline: 'Scooters, ADA parking, and routes that work for me.',
    icon: Symbols.accessible_rounded,
    color: FairColors.pineGreen,
    searchHints: [
      'Wheelchair rental',
      'Quiet room',
      'Restrooms near me',
      'Accessible parking',
      'Nursing room',
      'First aid',
    ],
    featuredCategories: [
      'info',
      'restroom',
      'firstaid',
      'transit',
      'gate',
    ],
    skipsByDefault: ['midway'],
  );

  static const Persona driver = Persona(
    id: 'driver',
    label: 'Driving here',
    tagline: 'Which lot, which gate, how early do I need to leave?',
    icon: Symbols.directions_car_rounded,
    color: FairColors.dirtBrown,
    searchHints: [
      'Parking lots',
      'Gate 1',
      'Gate 9',
      'Paid parking',
      'Handicap parking',
      'Best time to arrive',
    ],
    featuredCategories: ['parking', 'gate', 'info'],
    skipsByDefault: ['transit'],
  );

  static const Persona transitRider = Persona(
    id: 'transitRider',
    label: 'Taking transit',
    tagline: 'Free Park & Ride, Gate 16, first bus 8 AM.',
    icon: Symbols.directions_bus_rounded,
    color: FairColors.lakeBlue,
    searchHints: [
      'Park & Ride',
      'Gate 16',
      'Metro Transit',
      'Bus schedule',
      'Light rail',
      'Shuttle',
    ],
    featuredCategories: ['transit', 'gate', 'info'],
    skipsByDefault: ['parking'],
  );

  static const List<Persona> all = [
    explorer,
    foodie,
    family,
    teen,
    livestock,
    music,
    accessibility,
    driver,
    transitRider,
  ];

  static Persona byId(String id) =>
      all.firstWhere((p) => p.id == id, orElse: () => explorer);
}

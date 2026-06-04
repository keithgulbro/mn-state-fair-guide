import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/features/personas/persona.dart';

void main() {
  test('personas are defined with unique ids', () {
    final ids = Persona.all.map((p) => p.id).toSet();
    // 9 personas: explorer, foodie, family, teen, livestock, music,
    // accessibility, driver, transitRider
    expect(Persona.all.length, greaterThanOrEqualTo(7),
        reason: 'at least 7 personas required');
    expect(ids.length, Persona.all.length,
        reason: 'persona ids must be unique');
  });

  test('every persona has hints and at least one featured category', () {
    for (final p in Persona.all) {
      expect(p.label, isNotEmpty);
      expect(p.tagline, isNotEmpty);
      expect(p.searchHints, isNotEmpty,
          reason: '${p.id} should suggest hint queries on the home');
      expect(p.featuredCategories, isNotEmpty,
          reason: '${p.id} should bubble some categories on the home');
    }
  });

  test('byId returns the explorer fallback for unknown ids', () {
    expect(Persona.byId('not-a-real-id').id, 'explorer');
  });

  test('accessibility persona surfaces info + restroom + firstaid', () {
    final cats = Persona.accessibility.featuredCategories.toSet();
    expect(cats.containsAll({'info', 'restroom', 'firstaid'}), isTrue);
  });

  test('foodie persona deprioritizes livestock and agriculture', () {
    final skips = Persona.foodie.skipsByDefault.toSet();
    expect(skips.contains('livestock'), isTrue);
    expect(skips.contains('agriculture'), isTrue);
  });
}

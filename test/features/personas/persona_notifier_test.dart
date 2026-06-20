import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/features/personas/persona.dart';
import 'package:mn_state_fair/features/personas/persona_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tests for [PersonaNotifier] — the persisted-persona state notifier.
///
/// Covers the full select / clear / restore lifecycle and the exact
/// SharedPreferences key (`persona_v1`) the notifier reads and writes.
void main() {
  // The persisted key, mirrored from persona_notifier.dart so this test
  // would fail loudly if the storage contract changed silently.
  const prefKey = 'persona_v1';

  group('PersonaNotifier hydration', () {
    test('empty prefs leaves state null', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final notifier = PersonaNotifier(prefs);

      expect(notifier.state, isNull);
    });

    test('a fresh notifier hydrates from previously persisted prefs', () async {
      // Seed disk as if a prior session had selected the foodie persona.
      SharedPreferences.setMockInitialValues({prefKey: Persona.foodie.id});
      final prefs = await SharedPreferences.getInstance();

      final notifier = PersonaNotifier(prefs);

      expect(notifier.state, isNotNull);
      expect(notifier.state!.id, Persona.foodie.id);
    });

    test('unknown persisted id falls back to the explorer persona', () async {
      // Persona.byId() resolves unknown ids to explorer rather than throwing.
      SharedPreferences.setMockInitialValues({prefKey: 'no-such-persona'});
      final prefs = await SharedPreferences.getInstance();

      final notifier = PersonaNotifier(prefs);

      expect(notifier.state, Persona.explorer);
    });
  });

  group('PersonaNotifier.select', () {
    test('sets the in-memory state', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final notifier = PersonaNotifier(prefs);

      await notifier.select(Persona.music);

      expect(notifier.state, Persona.music);
      expect(notifier.state!.id, 'music');
    });

    test('writes the persisted key to SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final notifier = PersonaNotifier(prefs);

      await notifier.select(Persona.livestock);

      expect(prefs.getString(prefKey), Persona.livestock.id);
    });

    test('persisted value survives into a brand-new notifier', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await PersonaNotifier(prefs).select(Persona.family);

      // A second notifier reading the same backing store rehydrates the pick.
      final reloaded = PersonaNotifier(prefs);
      expect(reloaded.state, isNotNull);
      expect(reloaded.state!.id, Persona.family.id);
    });

    test('selecting again overwrites the previous persisted persona',
        () async {
      SharedPreferences.setMockInitialValues({prefKey: Persona.teen.id});
      final prefs = await SharedPreferences.getInstance();
      final notifier = PersonaNotifier(prefs);
      expect(notifier.state, Persona.teen);

      await notifier.select(Persona.accessibility);

      expect(notifier.state, Persona.accessibility);
      expect(prefs.getString(prefKey), Persona.accessibility.id);
    });
  });

  group('PersonaNotifier.clear', () {
    test('resets state to null', () async {
      SharedPreferences.setMockInitialValues({prefKey: Persona.driver.id});
      final prefs = await SharedPreferences.getInstance();
      final notifier = PersonaNotifier(prefs);
      expect(notifier.state, Persona.driver);

      await notifier.clear();

      expect(notifier.state, isNull);
    });

    test('removes the persisted key from SharedPreferences', () async {
      SharedPreferences.setMockInitialValues(
        {prefKey: Persona.transitRider.id},
      );
      final prefs = await SharedPreferences.getInstance();
      final notifier = PersonaNotifier(prefs);

      await notifier.clear();

      expect(prefs.getString(prefKey), isNull);
      expect(prefs.containsKey(prefKey), isFalse);

      // A fresh notifier therefore hydrates back to the null first-run state.
      expect(PersonaNotifier(prefs).state, isNull);
    });
  });
}

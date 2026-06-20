import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/features/settings/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tests for AppPreferences / AppPreferencesNotifier in
/// lib/features/settings/preferences.dart.
///
/// These cover the three behaviours that matter for accessibility settings
/// surviving a cold start:
///   * text-scale is clamped to [minTextScale, maxTextScale] on restore;
///   * a setter persists to SharedPreferences and updates in-memory state; and
///   * an empty prefs store yields the documented defaults.
///
/// We drive the notifier directly with a real (mocked) SharedPreferences
/// instance rather than through `appPreferencesProvider`, because the provider
/// hydrates via an async FutureProvider — exercising the notifier directly is
/// deterministic and matches the unit under test.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SharedPreferences> prefsWith(Map<String, Object> seed) async {
    SharedPreferences.setMockInitialValues(seed);
    return SharedPreferences.getInstance();
  }

  group('AppPreferences defaults', () {
    test('const constructor uses documented defaults', () {
      const p = AppPreferences();
      expect(p.textScale, 1.0);
      expect(p.reduceMotion, isFalse);
      expect(p.highContrast, isFalse);
      expect(p.alwaysAutoSpeak, isFalse);
    });

    test('copyWith only changes the named field', () {
      const p = AppPreferences();
      final next = p.copyWith(highContrast: true);
      expect(next.highContrast, isTrue);
      // Untouched fields are preserved.
      expect(next.textScale, 1.0);
      expect(next.reduceMotion, isFalse);
      expect(next.alwaysAutoSpeak, isFalse);
    });
  });

  group('AppPreferencesNotifier restore', () {
    test('empty prefs restore to defaults', () async {
      final prefs = await prefsWith({});
      final notifier = AppPreferencesNotifier(prefs);
      expect(notifier.state.textScale, 1.0);
      expect(notifier.state.reduceMotion, isFalse);
      expect(notifier.state.highContrast, isFalse);
      expect(notifier.state.alwaysAutoSpeak, isFalse);
    });

    test('restores persisted in-range values verbatim', () async {
      final prefs = await prefsWith({
        'pref_text_scale': 1.25,
        'pref_reduce_motion': true,
        'pref_high_contrast': true,
        'pref_auto_speak': true,
      });
      final notifier = AppPreferencesNotifier(prefs);
      expect(notifier.state.textScale, 1.25);
      expect(notifier.state.reduceMotion, isTrue);
      expect(notifier.state.highContrast, isTrue);
      expect(notifier.state.alwaysAutoSpeak, isTrue);
    });

    test('clamps an out-of-range high text scale on restore', () async {
      // Seed above the 1.6 ceiling.
      final prefs = await prefsWith({'pref_text_scale': 9.0});
      final notifier = AppPreferencesNotifier(prefs);
      expect(notifier.state.textScale, AppPreferencesNotifier.maxTextScale);
      expect(notifier.state.textScale, 1.6);
    });

    test('clamps an out-of-range low text scale on restore', () async {
      // Seed below the 0.85 floor.
      final prefs = await prefsWith({'pref_text_scale': 0.1});
      final notifier = AppPreferencesNotifier(prefs);
      expect(notifier.state.textScale, AppPreferencesNotifier.minTextScale);
      expect(notifier.state.textScale, 0.85);
    });
  });

  group('AppPreferencesNotifier setters', () {
    test('setTextScale persists clamped value and updates state', () async {
      final prefs = await prefsWith({});
      final notifier = AppPreferencesNotifier(prefs);

      // Above the ceiling -> clamped to max in both state and storage.
      await notifier.setTextScale(5.0);
      expect(notifier.state.textScale, AppPreferencesNotifier.maxTextScale);
      expect(prefs.getDouble('pref_text_scale'),
          AppPreferencesNotifier.maxTextScale);

      // A valid in-range value round-trips unchanged.
      await notifier.setTextScale(1.1);
      expect(notifier.state.textScale, 1.1);
      expect(prefs.getDouble('pref_text_scale'), 1.1);
    });

    test('setReduceMotion persists and updates state', () async {
      final prefs = await prefsWith({});
      final notifier = AppPreferencesNotifier(prefs);
      await notifier.setReduceMotion(true);
      expect(notifier.state.reduceMotion, isTrue);
      expect(prefs.getBool('pref_reduce_motion'), isTrue);
    });

    test('setHighContrast persists and updates state', () async {
      final prefs = await prefsWith({});
      final notifier = AppPreferencesNotifier(prefs);
      await notifier.setHighContrast(true);
      expect(notifier.state.highContrast, isTrue);
      expect(prefs.getBool('pref_high_contrast'), isTrue);
    });

    test('setAlwaysAutoSpeak persists and updates state', () async {
      final prefs = await prefsWith({});
      final notifier = AppPreferencesNotifier(prefs);
      await notifier.setAlwaysAutoSpeak(true);
      expect(notifier.state.alwaysAutoSpeak, isTrue);
      expect(prefs.getBool('pref_auto_speak'), isTrue);
    });

    test('a persisted setter value survives a fresh restore', () async {
      final prefs = await prefsWith({});
      final notifier = AppPreferencesNotifier(prefs);
      await notifier.setTextScale(1.3);
      await notifier.setHighContrast(true);

      // Re-create the notifier off the same backing store (simulated cold
      // start) and confirm the values were durably persisted.
      final restored = AppPreferencesNotifier(prefs);
      expect(restored.state.textScale, 1.3);
      expect(restored.state.highContrast, isTrue);
    });
  });
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'persona.dart';

/// Persisted user persona — survives app restarts.
///
/// First-run: persona is null and the home screen surfaces a chooser. Once
/// picked, the persona biases the home digest, the default search filters,
/// and the AI assistant's tie-breaking. Users can change it any time from
/// Settings.
class PersonaNotifier extends StateNotifier<Persona?> {
  PersonaNotifier(this._prefs) : super(null) {
    _restore();
  }

  static const _prefKey = 'persona_v1';

  final SharedPreferences _prefs;

  void _restore() {
    final id = _prefs.getString(_prefKey);
    if (id != null) state = Persona.byId(id);
  }

  Future<void> select(Persona p) async {
    state = p;
    await _prefs.setString(_prefKey, p.id);
  }

  Future<void> clear() async {
    state = null;
    await _prefs.remove(_prefKey);
  }
}

final sharedPreferencesProvider = FutureProvider<SharedPreferences>(
  (ref) => SharedPreferences.getInstance(),
);

final personaProvider =
    StateNotifierProvider<PersonaNotifier, Persona?>((ref) {
  final prefsAsync = ref.watch(sharedPreferencesProvider);
  final prefs = prefsAsync.valueOrNull;
  // Until prefs hydrate we expose a no-op notifier so the UI can render
  // its "pick a persona" state immediately rather than waiting on disk.
  return PersonaNotifier(prefs ?? _DummyPrefs());
});

/// Bare-bones SharedPreferences stand-in used during first-frame hydration.
/// Writes are dropped on the floor; the real notifier replaces this once
/// prefs resolve.
class _DummyPrefs implements SharedPreferences {
  @override
  String? getString(String key) => null;
  @override
  Future<bool> setString(String key, String value) async => true;
  @override
  Future<bool> remove(String key) async => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

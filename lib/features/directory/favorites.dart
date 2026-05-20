import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted "starred" list — events, vendors, foods, buildings the user
/// wants to find again. Keyed by the same opaque `id` strings the search
/// index hands out (`event:foo`, `vendor:bar`, etc.) so any screen can ask
/// "is this thing in my day?" without knowing the kind.
class FavoritesNotifier extends StateNotifier<Set<String>> {
  FavoritesNotifier() : super(const <String>{}) {
    _hydrate();
  }

  static const String _prefsKey = 'directory.favorites';

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_prefsKey);
      if (raw != null) state = raw.toSet();
    } catch (_) {
      // Best-effort.
    }
  }

  bool contains(String id) => state.contains(id);

  /// Adds [id] to favorites and persists. Idempotent.
  Future<void> add(String id) async {
    if (state.contains(id)) return;
    state = {...state, id};
    await _persist();
  }

  /// Removes [id] from favorites and persists. Idempotent.
  Future<void> remove(String id) async {
    if (!state.contains(id)) return;
    final next = {...state}..remove(id);
    state = next;
    await _persist();
  }

  /// Flip the favorite flag for [id]. Returns the new state.
  Future<bool> toggle(String id) async {
    if (state.contains(id)) {
      await remove(id);
      return false;
    }
    await add(id);
    return true;
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, state.toList(growable: false));
    } catch (_) {
      // Persist failure shouldn't crash the toggle.
    }
  }
}

final favoritesProvider =
    StateNotifierProvider<FavoritesNotifier, Set<String>>(
  (ref) => FavoritesNotifier(),
);

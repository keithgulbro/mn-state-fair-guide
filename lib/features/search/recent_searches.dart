import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the user's last few search queries so the directory screen
/// can offer "try one of these again" suggestions when the field is empty.
///
/// Keeps at most [_maxItems] entries; most recent at index 0. Stored as a
/// single newline-joined string in `SharedPreferences`.
class RecentSearchesNotifier extends StateNotifier<List<String>> {
  RecentSearchesNotifier() : super(const []) {
    _hydrate();
  }

  static const String _prefsKey = 'directory.recent_searches';
  static const int _maxItems = 10;

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        state = raw.take(_maxItems).toList(growable: false);
      }
    } catch (_) {
      // Storage is best-effort — never block the UI on a hydration failure.
    }
  }

  /// Record a query the user actually searched. Short / empty / whitespace
  /// queries are ignored.
  Future<void> add(String raw) async {
    final q = raw.trim();
    if (q.length < 2) return;
    final next = <String>[
      q,
      ...state.where((s) => s.toLowerCase() != q.toLowerCase()),
    ].take(_maxItems).toList(growable: false);
    state = next;
    await _persist(next);
  }

  /// Remove a specific entry (used when the user taps the "×" on a chip).
  Future<void> remove(String query) async {
    final next =
        state.where((s) => s.toLowerCase() != query.toLowerCase()).toList(
              growable: false,
            );
    if (next.length == state.length) return;
    state = next;
    await _persist(next);
  }

  /// Wipe history entirely. Used by the "Clear" affordance in the recent
  /// list section header.
  Future<void> clear() async {
    state = const [];
    await _persist(const []);
  }

  Future<void> _persist(List<String> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, items);
    } catch (_) {
      // Persist failure shouldn't break the in-memory list.
    }
  }
}

final recentSearchesProvider =
    StateNotifierProvider<RecentSearchesNotifier, List<String>>(
  (ref) => RecentSearchesNotifier(),
);

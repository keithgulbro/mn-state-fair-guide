import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../personas/persona_notifier.dart' show sharedPreferencesProvider;

/// Snapshot of per-user UI / accessibility preferences. Immutable so widgets
/// that watch [appPreferencesProvider] rebuild via reference equality when any
/// knob changes.
class AppPreferences {
  const AppPreferences({
    this.textScale = 1.0,
    this.reduceMotion = false,
    this.highContrast = false,
    this.alwaysAutoSpeak = false,
    this.dismissedStartHere = false,
  });

  /// Body-copy multiplier. Clamped 0.85–1.6 by the notifier on write.
  final double textScale;

  /// If true, the app suppresses non-essential animations (carousels, hero
  /// transitions, large parallax) and propagates `disableAnimations` to
  /// MediaQuery so Flutter's own animations shorten.
  final bool reduceMotion;

  /// If true, themes tighten outlines and bump foreground text to pure
  /// black/white for sharper edges.
  final bool highContrast;

  /// If true, the AI assistant speaks every answer aloud whether the user
  /// spoke or typed the question. Defaults to off (only spoken when user
  /// used voice input) to avoid surprising people in public.
  final bool alwaysAutoSpeak;

  /// If true, the home-screen "Start Here" onboarding card has been
  /// dismissed by the user and should never be shown again. Persisted so
  /// power users don't keep seeing the first-timer pointer.
  final bool dismissedStartHere;

  AppPreferences copyWith({
    double? textScale,
    bool? reduceMotion,
    bool? highContrast,
    bool? alwaysAutoSpeak,
    bool? dismissedStartHere,
  }) {
    return AppPreferences(
      textScale: textScale ?? this.textScale,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      highContrast: highContrast ?? this.highContrast,
      alwaysAutoSpeak: alwaysAutoSpeak ?? this.alwaysAutoSpeak,
      dismissedStartHere: dismissedStartHere ?? this.dismissedStartHere,
    );
  }
}

/// Persists the accessibility / display knobs via SharedPreferences. Mirrors
/// the pattern in [PersonaNotifier] — restore on construction, write on each
/// setter so the next cold start picks the values up.
class AppPreferencesNotifier extends StateNotifier<AppPreferences> {
  AppPreferencesNotifier(this._prefs) : super(const AppPreferences()) {
    _restore();
  }

  // Storage keys
  static const _kTextScale = 'pref_text_scale';
  static const _kReduceMotion = 'pref_reduce_motion';
  static const _kHighContrast = 'pref_high_contrast';
  static const _kAutoSpeak = 'pref_auto_speak';
  static const _kDismissedStartHere = 'pref_dismissed_start_here';

  // Clamp bounds — kept here so UI sliders can reference them and stay in
  // sync with what we'll actually persist.
  static const double minTextScale = 0.85;
  static const double maxTextScale = 1.6;

  final SharedPreferences _prefs;

  void _restore() {
    state = AppPreferences(
      textScale: _clampScale(_prefs.getDouble(_kTextScale) ?? 1.0),
      reduceMotion: _prefs.getBool(_kReduceMotion) ?? false,
      highContrast: _prefs.getBool(_kHighContrast) ?? false,
      alwaysAutoSpeak: _prefs.getBool(_kAutoSpeak) ?? false,
      dismissedStartHere: _prefs.getBool(_kDismissedStartHere) ?? false,
    );
  }

  Future<void> setTextScale(double v) async {
    final clamped = _clampScale(v);
    state = state.copyWith(textScale: clamped);
    await _prefs.setDouble(_kTextScale, clamped);
  }

  Future<void> setReduceMotion(bool v) async {
    state = state.copyWith(reduceMotion: v);
    await _prefs.setBool(_kReduceMotion, v);
  }

  Future<void> setHighContrast(bool v) async {
    state = state.copyWith(highContrast: v);
    await _prefs.setBool(_kHighContrast, v);
  }

  Future<void> setAlwaysAutoSpeak(bool v) async {
    state = state.copyWith(alwaysAutoSpeak: v);
    await _prefs.setBool(_kAutoSpeak, v);
  }

  Future<void> setDismissedStartHere(bool v) async {
    state = state.copyWith(dismissedStartHere: v);
    await _prefs.setBool(_kDismissedStartHere, v);
  }

  static double _clampScale(double v) =>
      v.clamp(minTextScale, maxTextScale).toDouble();
}

/// Stand-in used during first-frame hydration (before SharedPreferences
/// resolves). Reads return defaults; writes are dropped on the floor and the
/// real notifier replaces this once prefs land.
class _DummyPrefs implements SharedPreferences {
  @override
  double? getDouble(String key) => null;
  @override
  bool? getBool(String key) => null;
  @override
  Future<bool> setDouble(String key, double value) async => true;
  @override
  Future<bool> setBool(String key, bool value) async => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

final appPreferencesProvider =
    StateNotifierProvider<AppPreferencesNotifier, AppPreferences>((ref) {
  final prefsAsync = ref.watch(sharedPreferencesProvider);
  final prefs = prefsAsync.valueOrNull;
  return AppPreferencesNotifier(prefs ?? _DummyPrefs());
});

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Per-user UI / accessibility preferences persisted via SharedPreferences.
///
/// Each preference is a separate provider so a widget only rebuilds when
/// the specific knob it watches changes (rather than the whole bag).
class AppPreferences {
  AppPreferences(this._prefs);
  final SharedPreferences _prefs;

  // Keys
  static const _kTextScale = 'pref_text_scale';
  static const _kReduceMotion = 'pref_reduce_motion';
  static const _kHighContrast = 'pref_high_contrast';
  static const _kAutoSpeak = 'pref_auto_speak';

  double get textScale => _prefs.getDouble(_kTextScale) ?? 1.0;
  Future<void> setTextScale(double v) => _prefs.setDouble(_kTextScale, v);

  bool get reduceMotion => _prefs.getBool(_kReduceMotion) ?? false;
  Future<void> setReduceMotion(bool v) => _prefs.setBool(_kReduceMotion, v);

  bool get highContrast => _prefs.getBool(_kHighContrast) ?? false;
  Future<void> setHighContrast(bool v) => _prefs.setBool(_kHighContrast, v);

  /// If true, the AI assistant speaks every answer aloud whether the user
  /// spoke or typed the question. Defaults to off (only spoken when user
  /// used voice input) to avoid surprising people in public.
  bool get alwaysAutoSpeak => _prefs.getBool(_kAutoSpeak) ?? false;
  Future<void> setAlwaysAutoSpeak(bool v) => _prefs.setBool(_kAutoSpeak, v);
}

final appPreferencesProvider = FutureProvider<AppPreferences>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return AppPreferences(prefs);
});

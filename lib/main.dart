import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/fair_constants.dart';
import 'core/theme/fair_theme.dart';
import 'features/settings/preferences.dart';
import 'routing/app_router.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const ProviderScope(child: MnStateFairApp()));
}

class MnStateFairApp extends ConsumerWidget {
  const MnStateFairApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final prefs = ref.watch(appPreferencesProvider);
    return MaterialApp.router(
      title: FairConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: FairTheme.light(highContrast: prefs.highContrast),
      darkTheme: FairTheme.dark(highContrast: prefs.highContrast),
      themeMode: ThemeMode.system,
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en', 'US')],
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        // First clamp the OS-provided text scaler into our supported window so
        // pathological accessibility settings don't blow out layout, then
        // multiply by the user's in-app preference.
        final clamped = mq.textScaler.clamp(
          minScaleFactor: 1.0,
          maxScaleFactor: 1.6,
        );
        final scaled = _MultipliedTextScaler(clamped, prefs.textScale);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: scaled,
            disableAnimations: prefs.reduceMotion,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

/// Composes an existing [TextScaler] with a user-chosen multiplier. Lets the
/// OS-level scaler stay in charge of accessibility ramps while the in-app
/// "Text size" slider applies an additional, persisted nudge on top.
class _MultipliedTextScaler extends TextScaler {
  const _MultipliedTextScaler(this._base, this._multiplier);
  final TextScaler _base;
  final double _multiplier;

  @override
  double scale(double fontSize) => _base.scale(fontSize) * _multiplier;

  // textScaleFactor is deprecated in modern Flutter but still required by the
  // [TextScaler] contract for backward compatibility.
  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => _base.textScaleFactor * _multiplier;

  @override
  bool operator ==(Object other) =>
      other is _MultipliedTextScaler &&
      other._base == _base &&
      other._multiplier == _multiplier;

  @override
  int get hashCode => Object.hash(_base, _multiplier);
}

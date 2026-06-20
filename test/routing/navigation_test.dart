import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';
import 'package:mn_state_fair/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Smoke-test every named route resolves to a screen that builds without
/// throwing. Real data is loaded once (setUpAll) and injected via an
/// override so individual route renders don't deadlock on the loading
/// shimmer.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FairData data;

  setUpAll(() async {
    data = await FairRepository().load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fairDataProvider.overrideWith((ref) async => data),
        ],
        child: const MnStateFairApp(),
      ),
    );
    // The shimmer skeleton animates forever; bounded pumps let the
    // Provider land its data without deadlocking pumpAndSettle.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('app boots and renders the home shell', (tester) async {
    await pumpApp(tester);
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('home → today via bottom nav', (tester) async {
    await pumpApp(tester);
    // Tap the Today destination (last in the nav). The bottom navigation
    // bar uses NavigationDestination internally.
    await tester.tap(find.text('Today').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    // Just verify we didn't throw — content varies with date / data.
    expect(tester.takeException(), isNull);
  });

  testWidgets('home → directory via bottom nav', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Find').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('home → ask via bottom nav', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Ask').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('assistant show-on-map (go to /map?focus=) does not crash',
      (tester) async {
    await pumpApp(tester);
    final context = tester.element(find.byType(NavigationBar));
    // This is what the Ask "show on map" action now does. Pushing this
    // shell-branch route instead re-instantiated the StatefulShellRoute and
    // duplicated its per-branch navigator GlobalKeys (keyReservation crash).
    GoRouter.of(context).go('/map?focus=grandstand');
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationBar), findsOneWidget); // still one shell
  });

  testWidgets('/directory?q= deep link seeds the search box', (tester) async {
    await pumpApp(tester);
    final context = tester.element(find.byType(NavigationBar));
    GoRouter.of(context).go('/directory?q=cookies');
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    // The "New foods → See all" CTA and search hand-offs rely on this; before
    // the fix the param was ignored and the box stayed empty.
    expect(find.text('cookies'), findsWidgets);
  });
}

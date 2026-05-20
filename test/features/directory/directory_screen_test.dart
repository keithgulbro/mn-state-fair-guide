import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/core/theme/fair_theme.dart';
import 'package:mn_state_fair/core/widgets/search_bar_field.dart';
import 'package:mn_state_fair/data/repositories/fair_repository.dart';
import 'package:mn_state_fair/features/directory/directory_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pumps the directory screen against the real bundled JSON. The
/// FutureProvider is awaited synchronously in setUp and the resolved
/// data is injected via an override so the screen never enters its
/// shimmer-loading state (which would deadlock pumpAndSettle).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FairData data;

  setUpAll(() async {
    data = await FairRepository().load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fairDataProvider.overrideWith((ref) async => data),
        ],
        child: MaterialApp(
          theme: FairTheme.light(),
          home: const DirectoryScreen(),
        ),
      ),
    );
    // A handful of bounded pumps lets the data-resolved frame land
    // without getting stuck on any continuous animation.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('renders the search field + category tiles when idle',
      (tester) async {
    await pumpScreen(tester);

    expect(find.byType(SearchBarField), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Livestock'), findsOneWidget);
  });

  testWidgets('typing a query renders results', (tester) async {
    await pumpScreen(tester);

    await tester.enterText(find.byType(TextField), 'cattle');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.textContaining('Cattle', findRichText: false), findsWidgets);
  });

  testWidgets('quick filter row exposes pre-canned chips', (tester) async {
    await pumpScreen(tester);
    expect(find.textContaining('On a stick'), findsOneWidget);
    expect(find.textContaining('Cheese curds'), findsOneWidget);
  });
}

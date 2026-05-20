import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mn_state_fair/core/theme/fair_theme.dart';
import 'package:mn_state_fair/core/widgets/search_bar_field.dart';
import 'package:mn_state_fair/features/directory/directory_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pumps the directory screen against the real bundled JSON, types a
/// query into the search field, and asserts results appear.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: FairTheme.light(),
          home: const DirectoryScreen(),
        ),
      ),
    );
    // Allow the FutureProvider to settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle(const Duration(seconds: 2));
  }

  testWidgets('renders the search field + category tiles when idle',
      (tester) async {
    await pumpScreen(tester);

    expect(find.byType(SearchBarField), findsOneWidget);
    // Plain-English copy.
    expect(find.text('Find food, places, and events.'), findsOneWidget);
    // Category tiles render.
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Livestock'), findsOneWidget);
  });

  testWidgets('typing a query renders results', (tester) async {
    await pumpScreen(tester);

    await tester.enterText(find.byType(TextField), 'cattle');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    // The Cattle Barn building should show up as a result.
    expect(find.textContaining('Cattle', findRichText: false), findsWidgets);
  });

  testWidgets('quick filter row exposes pre-canned chips', (tester) async {
    await pumpScreen(tester);

    // Drag the horizontal chip row to make sure at least one filter is
    // visible. The "On a stick" filter is first so it should already be
    // on-screen.
    expect(find.textContaining('On a stick'), findsOneWidget);
    expect(find.textContaining('Cheese curds'), findsOneWidget);
  });
}

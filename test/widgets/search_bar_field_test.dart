import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mn_state_fair/core/theme/fair_theme.dart';
import 'package:mn_state_fair/core/widgets/search_bar_field.dart';

Widget _harness(Widget child) => MaterialApp(
      theme: FairTheme.light(),
      home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
    );

void main() {
  group('SearchBarField', () {
    testWidgets('shows mic when empty, clear when text is present',
        (tester) async {
      final controller = TextEditingController();
      var micTaps = 0;

      await tester.pumpWidget(_harness(SearchBarField(
        controller: controller,
        onMicTap: () => micTaps++,
      )));

      // Mic icon visible, clear icon not yet rendered.
      expect(find.byIcon(Icons.mic_rounded), findsNothing);
      // material_symbols_icons uses different IconData — search by tooltip.
      expect(find.bySemanticsLabel('Search by voice'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'cheese curds');
      await tester.pump();

      expect(find.bySemanticsLabel('Search by voice'), findsNothing);
      expect(find.bySemanticsLabel('Clear search'), findsOneWidget);

      // Tap clear → text empties, mic returns.
      await tester.tap(find.bySemanticsLabel('Clear search'));
      await tester.pump();
      expect(controller.text, '');
      expect(find.bySemanticsLabel('Search by voice'), findsOneWidget);
      // Mic was never tapped — we only tapped clear.
      expect(micTaps, 0);
    });

    testWidgets('calls onSubmit on enter', (tester) async {
      final controller = TextEditingController();
      String? submitted;

      await tester.pumpWidget(_harness(SearchBarField(
        controller: controller,
        onSubmit: (s) => submitted = s,
      )));

      await tester.enterText(find.byType(TextField), 'mini donuts');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();

      expect(submitted, 'mini donuts');
    });

    testWidgets('renders a textField semantic node', (tester) async {
      final handle = tester.ensureSemantics();
      final controller = TextEditingController();
      await tester.pumpWidget(_harness(SearchBarField(
        controller: controller,
        hintText: 'Search the fair',
      )));

      expect(
        find.bySemanticsLabel('Search'),
        findsWidgets,
      );
      handle.dispose();
    });
  });
}

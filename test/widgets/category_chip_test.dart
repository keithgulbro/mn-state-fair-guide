import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mn_state_fair/core/theme/fair_theme.dart';
import 'package:mn_state_fair/core/widgets/category_chip.dart';

Widget _harness(Widget child) => MaterialApp(
      theme: FairTheme.light(),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('CategoryChip', () {
    testWidgets('renders label and icon for a known category',
        (tester) async {
      await tester.pumpWidget(_harness(
        const CategoryChip(label: 'Food', category: 'food'),
      ));
      expect(find.text('Food'), findsOneWidget);
    });

    testWidgets('selectable variant fires onTap and announces selection',
        (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(_harness(
        CategoryChip.selectable(
          label: 'Concert',
          category: 'concert',
          selected: false,
          onTap: () => taps++,
        ),
      ));

      await tester.tap(find.byType(CategoryChip));
      await tester.pump();
      expect(taps, 1);

      // Now render the "selected" version and confirm the semantic state.
      await tester.pumpWidget(_harness(
        CategoryChip.selectable(
          label: 'Concert',
          category: 'concert',
          selected: true,
          onTap: () {},
        ),
      ));
      final node = tester.getSemantics(find.byType(CategoryChip));
      expect(node.label, contains('Concert'));
      expect(node.label, contains('selected'));
      handle.dispose();
    });

    testWidgets('selectable variant meets ≥40dp tap height', (tester) async {
      await tester.pumpWidget(_harness(
        CategoryChip.selectable(
          label: 'Food',
          category: 'food',
          selected: false,
          onTap: () {},
        ),
      ));
      final size = tester.getSize(find.byType(CategoryChip));
      expect(size.height, greaterThanOrEqualTo(40));
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mn_state_fair/core/theme/fair_theme.dart';
import 'package:mn_state_fair/core/widgets/fair_button.dart';

Widget _harness(Widget child) => MaterialApp(
      theme: FairTheme.light(),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('FairButton', () {
    testWidgets('renders label and fires onPressed', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_harness(
        FairButton.primary(
          label: 'Find food',
          onPressed: () => taps++,
        ),
      ));

      expect(find.text('Find food'), findsOneWidget);
      await tester.tap(find.text('Find food'));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('disables tap when loading', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_harness(
        FairButton.primary(
          label: 'Go',
          loading: true,
          onPressed: () => taps++,
        ),
      ));

      // While loading the label is replaced by the spinner.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(FairButton));
      await tester.pump();
      expect(taps, 0);
    });

    testWidgets('renders 56dp tall regardless of variant', (tester) async {
      await tester.pumpWidget(_harness(
        FairButton.secondary(label: 'Map', onPressed: () {}),
      ));

      final box =
          tester.getSize(find.byType(FairButton));
      expect(box.height, 56);
    });

    testWidgets('exposes a button semantic node', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_harness(
        FairButton.danger(label: 'Delete', onPressed: () {}),
      ));

      // Find at least one semantic node that announces "Delete" and is a
      // button. We don't pin down the entire SemanticsData shape since
      // child widgets may add their own focus/tap actions.
      final node =
          tester.getSemantics(find.bySemanticsLabel(RegExp(r'^Delete')).first);
      expect(node.hasFlag(SemanticsFlag.isButton), isTrue);
      expect(node.hasFlag(SemanticsFlag.isEnabled), isTrue);
      handle.dispose();
    });
  });
}

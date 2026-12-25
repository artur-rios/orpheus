import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/features/shell/presentation/brand.dart';

import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The application's name at the head of the sidebar.
void main() {
  testWidgets('GivenTheBrand_WhenItIsDrawn_ThenItIsTheNameInTheTitleStyle', (
    tester,
  ) async {
    await tester.pumpHarness(
      Harness(),
      const Scaffold(body: Center(child: OrpheusBrand())),
    );

    final name = tester.widget<Text>(
      find.descendant(
        of: find.byType(OrpheusBrand),
        matching: find.byType(Text),
      ),
    );
    expect(name.data, 'Orpheus');
    expect(
      name.style,
      Theme.of(tester.element(find.byType(OrpheusBrand))).textTheme.titleMedium,
    );
  });

  testWidgets(
    'GivenTheBrand_WhenAScreenReaderReadsIt_ThenItIsOneNodeReadingOrpheus',
    (tester) async {
      final semantics = tester.ensureSemantics();

      await tester.pumpHarness(
        Harness(),
        const Scaffold(body: Center(child: OrpheusBrand())),
      );

      expect(
        tester.getSemantics(find.byType(OrpheusBrand)),
        matchesSemantics(label: 'Orpheus'),
      );
      expect(find.bySemanticsLabel('Orpheus'), findsOneWidget);
      semantics.dispose();
    },
  );
}

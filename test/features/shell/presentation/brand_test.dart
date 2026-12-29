import 'dart:ui' show SemanticsFlag;

import 'package:bifrost_ui/bifrost_ui.dart';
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

  testWidgets(
    'GivenTheBrand_WhenItIsDrawn'
    '_ThenTheMarkStandsAt32PxBeforeTheNameAndOnlyTheNameIsReadOut',
    (tester) async {
      final semantics = tester.ensureSemantics();

      await tester.pumpHarness(
        Harness(),
        const Scaffold(body: Center(child: OrpheusBrand())),
      );

      final mark = find.descendant(
        of: find.byType(OrpheusBrand),
        matching: find.byType(Image),
      );
      final name = find.text('Orpheus');
      expect(mark, findsOneWidget);
      expect(tester.widget<Image>(mark).image, orpheusMark);
      expect(orpheusMark, const AssetImage('assets/brand/mark.png'));
      expect(tester.widget<Image>(mark).excludeFromSemantics, isTrue);
      expect(tester.getSize(mark), const Size.square(BifrostSpace.s32));
      expect(tester.getRect(mark).right, lessThan(tester.getRect(name).left));
      // The name is read out once; the mark adds no node of its own.
      expect(find.bySemanticsLabel('Orpheus'), findsOneWidget);
      expect(find.semantics.byFlag(SemanticsFlag.isImage), findsNothing);
      semantics.dispose();
    },
  );
}

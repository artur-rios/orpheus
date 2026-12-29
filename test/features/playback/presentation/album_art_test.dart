import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/features/playback/presentation/album_art.dart';

import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The sleeve, in the size the full player draws it.
void main() {
  testWidgets(
    'GivenTheSleeve_WhenItIsDrawn_ThenItCastsNoShadowAndHasATokenCorner',
    (tester) async {
      await tester.pumpHarness(
        Harness(),
        const Scaffold(
          body: Center(child: RaisedAlbumArt(coverId: null, side: 240)),
        ),
      );

      final sleeve = find.byType(RaisedAlbumArt);
      // Flat, by tone: nothing under it casts a shadow.
      for (final box in tester.widgetList<DecoratedBox>(
        find.descendant(of: sleeve, matching: find.byType(DecoratedBox)),
      )) {
        final decoration = box.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow ?? const <BoxShadow>[], isEmpty);
        }
      }
      for (final model in tester.widgetList<PhysicalModel>(
        find.descendant(of: sleeve, matching: find.byType(PhysicalModel)),
      )) {
        expect(model.elevation, 0);
      }
      for (final material in tester.widgetList<Material>(
        find.descendant(of: sleeve, matching: find.byType(Material)),
      )) {
        expect(material.elevation, 0);
      }

      // Its corner is the card's.
      final clip = tester.widget<ClipRRect>(
        find.descendant(of: sleeve, matching: find.byType(ClipRRect)),
      );
      expect(clip.borderRadius, BorderRadius.circular(BifrostRadius.card));
    },
  );
}

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/core/theme/app_theme.dart';
import 'package:orpheus/features/shell/presentation/icon_beside_text.dart';

/// A state said in a line of words, with its icon before them.
void main() {
  /// The line, 240 wide, at text [scale].
  Future<void> pump(WidgetTester tester, {double scale = 1}) async {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => SizedBox(
              width: 240,
              child: IconBesideText(
                text: 'Something went wrong with this, at some length',
                icon: Icons.error_outline,
                colour: BifrostColors.of(context).error,
                style: Theme.of(context).textTheme.bodySmall,
                iconSize: BifrostSpace.s16,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'GivenAStateInWords_WhenItIsDrawn_ThenItsIconIsBeforeThemInItsColourAndNotReadOut',
    (tester) async {
      await pump(tester);

      final icon = find.byIcon(Icons.error_outline);
      final words = find.text('Something went wrong with this, at some length');
      expect(
        tester.widget<Icon>(icon).color,
        AppTheme.light.extension<BifrostColors>()!.error,
      );
      expect(tester.widget<Icon>(icon).size, BifrostSpace.s16);
      expect(
        tester.getRect(icon).right,
        lessThanOrEqualTo(tester.getRect(words).left),
      );
      expect(
        find.ancestor(of: icon, matching: find.byType(ExcludeSemantics)),
        findsWidgets,
      );
    },
  );

  for (final scale in const [1.0, 2.0]) {
    testWidgets(
      'GivenWordsOnSeveralLines_WhenDrawnAtTextScale$scale'
      '_ThenTheIconIsCentredOnTheFirstLine',
      (tester) async {
        await pump(tester, scale: scale);

        final words = tester.getRect(
          find.text('Something went wrong with this, at some length'),
        );
        final style = Theme.of(
          tester.element(find.byType(IconBesideText)),
        ).textTheme.bodySmall!;
        final line = style.fontSize! * scale * style.height!;
        // More than one line, so "the first" means something.
        expect(words.height, greaterThan(line * 1.5));
        expect(
          tester.getRect(find.byIcon(Icons.error_outline)).center.dy,
          closeTo(words.top + line / 2, 0.5),
        );
      },
    );
  }

  /// A failure's [line] in [theme], 240 wide.
  Future<void> pumpLine(
    WidgetTester tester,
    IconBesideText line, {
    required ThemeData theme,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(body: SizedBox(width: 240, child: line)),
      ),
    );
  }

  for (final (name, theme) in [
    ('Light', AppTheme.light),
    ('Dark', AppTheme.dark),
  ]) {
    testWidgets(
      'GivenAFailureIn${name}_WhenItsLineIsDrawn'
      '_ThenTheErrorIconAndTheWordsAreInTheThemesErrorColour',
      (tester) async {
        await pumpLine(
          tester,
          const IconBesideText.error('It could not be written'),
          theme: theme,
        );

        final error = theme.extension<BifrostColors>()!.error;
        final icon = tester.widget<Icon>(find.byIcon(Icons.error_outline));
        expect(icon.color, error);
        expect(icon.size, BifrostSpace.s20);
        expect(
          tester.widget<Text>(find.text('It could not be written')).style,
          TextStyle(color: error),
        );
      },
    );
  }

  testWidgets(
    'GivenAFailureWithAStyleAndASize_WhenItsLineIsDrawn'
    '_ThenTheWordsKeepTheStyleInTheErrorColourBesideTheIconAtThatSize',
    (tester) async {
      final small = AppTheme.light.textTheme.bodySmall!;
      await pumpLine(
        tester,
        IconBesideText.error(
          'It could not be read',
          style: small,
          iconSize: BifrostSpace.s16,
        ),
        theme: AppTheme.light,
      );

      final error = AppTheme.light.extension<BifrostColors>()!.error;
      expect(
        tester.widget<Icon>(find.byIcon(Icons.error_outline)).size,
        BifrostSpace.s16,
      );
      expect(
        tester.widget<Text>(find.text('It could not be read')).style,
        small.copyWith(color: error),
      );
      expect(
        find.ancestor(
          of: find.byIcon(Icons.error_outline),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
    },
  );
}

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/features/shell/presentation/confirmation_dialog.dart';

import '../../../support/dialogs.dart';
import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The one confirmation: a sheet on a phone, a dialog from 600 px, and a no
/// for every way of leaving it unanswered.
void main() {
  /// A button that asks, and keeps the answer in [answers].
  Widget asker(List<bool> answers, {bool destructive = true}) => Scaffold(
    body: Builder(
      builder: (context) => TextButton(
        onPressed: () async => answers.add(
          await ConfirmationDialog.ask(
            context,
            title: 'Remove this folder?',
            body: 'Its tracks leave the library at the next scan.',
            confirmLabel: 'Remove',
            destructive: destructive,
          ),
        ),
        child: const Text('Ask'),
      ),
    ),
  );

  Future<List<bool>> open(
    WidgetTester tester,
    Size window, {
    bool destructive = true,
  }) async {
    final answers = <bool>[];
    await tester.pumpHarness(
      Harness(),
      asker(answers, destructive: destructive),
      window: window,
    );
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();

    return answers;
  }

  testWidgets(
    'GivenAPhone_WhenAQuestionIsAsked_ThenItIsABottomSheetWithItsActionsStackedFullWidth',
    (tester) async {
      await open(tester, questionPhoneWindow);

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      final cancel = tester.getRect(find.widgetWithText(TextButton, 'Cancel'));
      final remove = tester.getRect(
        find.widgetWithText(FilledButton, 'Remove'),
      );
      // One under the other, the destructive answer lowest, both as wide.
      expect(remove.top, greaterThan(cancel.bottom));
      expect(remove.width, cancel.width);
      expect(remove.width, greaterThan(questionPhoneWindow.width / 2));
    },
  );

  testWidgets(
    'GivenADesktop_WhenAQuestionIsAsked_ThenItIsACentredDialogNoWiderThanBifrostsDialogMax',
    (tester) async {
      await open(tester, desktopWindow);

      expectCentredDialog(tester, desktopWindow);
    },
  );

  testWidgets(
    'GivenAQuestionThatDestroys_WhenItIsDrawn_ThenItsConfirmingButtonIsTheDestructiveOne',
    (tester) async {
      await open(tester, desktopWindow);

      final colours = BifrostColors.of(
        tester.element(find.widgetWithText(FilledButton, 'Remove')),
      );
      final style = tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Remove'))
          .style!;
      expect(style.backgroundColor!.resolve({}), colours.error);
      expect(style.foregroundColor!.resolve({}), colours.onError);
    },
  );

  testWidgets(
    'GivenAQuestionThatStartsSomething_WhenItIsDrawn_ThenItsConfirmingButtonIsTheOrdinaryFilledOne',
    (tester) async {
      await open(tester, desktopWindow, destructive: false);

      // The theme's own filled button: no style of its own.
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Remove'))
            .style,
        isNull,
      );
    },
  );

  testWidgets('GivenAQuestionOnAPhone_WhenItIsConfirmed_ThenTheAnswerIsYes', (
    tester,
  ) async {
    final answers = await open(tester, questionPhoneWindow);

    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();

    expect(answers, [true]);
  });

  for (final how in Leaving.values) {
    testWidgets(
      'GivenAQuestionOnAPhone_WhenItIsLeftBy${how.name[0].toUpperCase()}${how.name.substring(1)}_ThenTheAnswerIsNo',
      (tester) async {
        final answers = await open(tester, questionPhoneWindow);

        await leaveQuestion(tester, how, title: 'Remove this folder?');

        expect(answers, [false]);
      },
    );
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/features/playlists/presentation/playlist_name_dialog.dart';

import '../../../support/dialogs.dart';
import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The name a playlist is given: a form on a phone, a dialog from 600 px,
/// its field focused and answered by return.
void main() {
  /// What each [PlaylistNameDialog.ask] answered, in order.
  late List<String?> answers;

  Future<void> open(WidgetTester tester, {Size window = desktopWindow}) async {
    answers = [];
    await tester.pumpHarness(
      Harness(),
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => answers.add(
              await PlaylistNameDialog.ask(
                context,
                title: 'New playlist',
                confirmLabel: 'Create',
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
      window: window,
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'GivenAPhone_WhenThePlaylistNameOpens_ThenItIsAFullScreenFormWithItsCloseAction',
    (tester) async {
      await open(tester, window: phoneWindow);

      expectFullScreenForm(tester, phoneWindow);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(find.byType(PlaylistNameDialog), findsNothing);
      expect(answers, [null]);
    },
  );

  testWidgets(
    'GivenADesktop_WhenThePlaylistNameOpens_ThenItIsACentredDialogNoWiderThanBifrostsDialogMax',
    (tester) async {
      await open(tester);

      expectCentredDialog(tester, desktopWindow);
    },
  );

  for (final (name, window) in [
    ('Phone', phoneWindow),
    ('Desktop', desktopWindow),
  ]) {
    testWidgets(
      'GivenA${name}_WhenANameIsTypedAndReturnPressed_ThenItIsTheAnswer',
      (tester) async {
        await open(tester, window: window);

        // Focused when it opens: typing goes straight into the field.
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isTrue,
        );
        await tester.enterText(find.byType(TextField), '  Road trip ');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(answers, ['Road trip']);
      },
    );
  }

  testWidgets(
    'GivenThePlaylistNameHalfTyped_WhenTheWindowWidensFrom360To1280'
    '_ThenTheTextAndTheFocusAreKept',
    (tester) async {
      const narrow = Size(360, 760);
      const wide = Size(1280, 820);
      await open(tester, window: narrow);
      expectFullScreenForm(tester, narrow);
      await tester.enterText(find.byType(TextField), 'Road tr');
      await tester.pumpAndSettle();
      final before = tester.state(find.byType(PlaylistNameDialog));

      tester.view.physicalSize = wide;
      await tester.pumpAndSettle();

      // The same form, not a new one that happens to look alike. (Its shape
      // is chosen when it opens: Bifrost keeps the window class it opened
      // in for as long as it is open.)
      expect(tester.state(find.byType(PlaylistNameDialog)), same(before));
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.controller.text, 'Road tr');
      expect(field.focusNode.hasFocus, isTrue);
      // And typing carries on where it was.
      tester.testTextInput.enterText('Road trip');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(answers, ['Road trip']);
    },
  );
}

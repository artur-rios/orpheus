import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The window the questions are left in: a phone's, where a question is a
/// bottom sheet that can also be dragged away.
const Size questionPhoneWindow = Size(360, 760);

/// The ways out of a question that are not one of its answers.
enum Leaving {
  /// A tap on the dimmed window around it.
  barrier,

  /// The system's back: the Android button, the escape key.
  back,

  /// On a phone, the sheet dragged down off the window.
  drag,
}

/// Leaves the question titled [title] by [how], without answering it.
Future<void> leaveQuestion(
  WidgetTester tester,
  Leaving how, {
  required String title,
}) async {
  expect(find.text(title), findsOneWidget);
  switch (how) {
    case Leaving.barrier:
      // The window's top corner: above a phone's sheet, beside a dialog.
      await tester.tapAt(const Offset(4, 4));
    case Leaving.back:
      await tester.binding.handlePopRoute();
    case Leaving.drag:
      await tester.drag(find.text(title), const Offset(0, 600));
  }
  await tester.pumpAndSettle();
  expect(find.text(title), findsNothing);
}

/// The card a centred dialog draws: the [AlertDialog]'s own [Material], not
/// the window-wide box it is centred in.
Rect dialogCard(WidgetTester tester) => tester.getRect(
  find
      .descendant(of: find.byType(AlertDialog), matching: find.byType(Material))
      .first,
);

/// Asserts that the one dialog open is a centred [AlertDialog] no wider than
/// Bifrost's dialog, in a window of [window].
void expectCentredDialog(WidgetTester tester, Size window) {
  expect(find.byType(AlertDialog), findsOneWidget);
  final card = dialogCard(tester);
  expect(card.width, lessThanOrEqualTo(BifrostSizes.dialogMax));
  expect(card.center.dx, closeTo(window.width / 2, 1));
  expect(card.center.dy, closeTo(window.height / 2, 1));
}

/// Asserts that the one dialog open is a full-screen form over a window of
/// [window]: no [AlertDialog], the form's bar with its close action, filling
/// the window.
void expectFullScreenForm(WidgetTester tester, Size window) {
  expect(find.byType(AlertDialog), findsNothing);
  final form = find.byType(Dialog);
  expect(form, findsOneWidget);
  expect(tester.getRect(form), Offset.zero & window);
  expect(
    find.descendant(of: form, matching: find.byTooltip('Close')),
    findsOneWidget,
  );
}

/// Asserts that [words] carry [icon] beside them: before them on their first
/// line, in the same [Row], and unread by a screen reader, which reads the
/// words.
void expectIconBeside(
  WidgetTester tester,
  Finder words, {
  IconData icon = Icons.error_outline,
}) {
  expect(words, findsOneWidget);
  final line = find.ancestor(of: words, matching: find.byType(Row)).first;
  final drawn = find.descendant(of: line, matching: find.byIcon(icon));
  expect(drawn, findsOneWidget);

  final iconBox = tester.getRect(drawn);
  final wordsBox = tester.getRect(words);
  expect(iconBox.right, lessThanOrEqualTo(wordsBox.left));
  expect(iconBox.top, lessThan(wordsBox.top + iconBox.height));
  expect(
    tester
        .widget<ExcludeSemantics>(
          find
              .ancestor(of: drawn, matching: find.byType(ExcludeSemantics))
              .first,
        )
        .excluding,
    isTrue,
  );
}

/// The ways out of a form that are not one of its actions.
enum FormExit {
  /// The system's back: the Android button.
  back,

  /// A full-screen form's close button, in its bar.
  closeButton,

  /// A tap on the dimmed window around a centred dialog.
  barrier,

  /// The escape key, on a desktop.
  escape,
}

/// The ways out a phone's full-screen form has.
const List<FormExit> phoneExits = [FormExit.back, FormExit.closeButton];

/// The ways out a desktop's centred dialog has.
const List<FormExit> desktopExits = [
  FormExit.back,
  FormExit.barrier,
  FormExit.escape,
];

/// Tries to leave the open form by [exit], and gives it a second to go.
///
/// Not settled: a form at work shows a spinner, which never settles.
Future<void> tryToLeave(WidgetTester tester, FormExit exit) async {
  switch (exit) {
    case FormExit.back:
      await tester.binding.handlePopRoute();
    case FormExit.closeButton:
      // Tapped even when it is disabled: a disabled button does nothing.
      await tester.tap(find.byTooltip('Close'), warnIfMissed: false);
    case FormExit.barrier:
      await tester.tapAt(const Offset(4, 4));
    case FormExit.escape:
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  }
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// Whether the form's close button, on a phone, can be pressed.
bool closeButtonEnabled(WidgetTester tester) =>
    tester
        .widget<IconButton>(
          find.ancestor(
            of: find.byTooltip('Close'),
            matching: find.byType(IconButton),
          ),
        )
        .onPressed !=
    null;

/// Whether the open question's confirming button, labelled [label], wears
/// the destructive look: Bifrost's error colour rather than the theme's
/// filled button.
bool confirmsDestructively(WidgetTester tester, String label) {
  final button = find.widgetWithText(FilledButton, label);
  final style = tester.widget<FilledButton>(button).style;

  return style?.backgroundColor?.resolve({}) ==
      BifrostColors.of(tester.element(button)).error;
}

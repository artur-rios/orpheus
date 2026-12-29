import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';

/// The one confirmation dialog.
///
/// One, rather than a hand-built dialog at each call site, so that every
/// question this application asks is worded, laid out and dismissed the same
/// way — and so that "the destructive button is the one that is not focused"
/// is a property of the application rather than a habit.
///
/// Bifrost's confirmation: a bottom sheet on a phone, its actions stacked
/// full width, and a centred dialog from 600 px up.
class ConfirmationDialog extends StatelessWidget {
  /// Creates the dialog.
  const ConfirmationDialog({
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.destructive,
    super.key,
  });

  /// The question.
  final String title;

  /// What confirming will actually do.
  final String body;

  /// The word on the confirming button.
  final String confirmLabel;

  /// Whether confirming deletes, removes, discards or stops something.
  ///
  /// Such a confirming button wears the destructive look; one that starts
  /// or continues something is the ordinary filled button. Stated at every
  /// call site rather than defaulted, so that each question is classified
  /// by whoever asks it.
  final bool destructive;

  /// Asks, and answers what the owner said.
  ///
  /// `false` for a question left without an answer — the escape key or the
  /// back button, a tap outside it, or on a phone the sheet dragged away —
  /// which is the same answer as cancelling: a question nobody answered is
  /// not a yes.
  static Future<bool> ask(
    BuildContext context, {
    required String title,
    required String body,
    required String confirmLabel,
    required bool destructive,
  }) async =>
      await showBifrostDialogRoute<bool>(
        context: context,
        size: BifrostDialogSize.confirmation,
        builder: (context) => ConfirmationDialog(
          title: title,
          body: body,
          confirmLabel: confirmLabel,
          destructive: destructive,
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colours = BifrostColors.of(context);

    return BifrostDialogLayout(
      title: title,
      size: BifrostDialogSize.confirmation,
      content: Text(body),
      actions: [
        TextButton(
          // Focused, and deliberately the safe one: a dialog answered by
          // whoever pressed return without reading it should do nothing.
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        // The destructive button, styled as Bifrost's adopting guide allows
        // until its theme has a danger style, only where confirming loses
        // something; otherwise the theme's own filled button.
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: colours.error,
                  foregroundColor: colours.onError,
                )
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}

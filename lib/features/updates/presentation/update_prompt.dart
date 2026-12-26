import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../shell/presentation/icon_beside_text.dart';
import '../application/update_controller.dart';
import '../domain/update_installer.dart';

/// Watches for an offered update and puts the prompt on screen.
///
/// A listener wrapped around the shell rather than a widget inside it, because
/// what it shows is a dialog and a dialog needs a navigator above whatever
/// asked for it. It draws nothing itself.
class UpdatePromptScope extends ConsumerStatefulWidget {
  /// Wraps [child].
  const UpdatePromptScope({required this.child, super.key});

  /// The application under it.
  final Widget child;

  @override
  ConsumerState<UpdatePromptScope> createState() => _UpdatePromptScopeState();
}

class _UpdatePromptScopeState extends ConsumerState<UpdatePromptScope> {
  /// The dialog on screen, or `null` when there is none.
  Route<void>? _dialog;

  @override
  Widget build(BuildContext context) {
    // Opened when a release is found and never re-opened while it is up: the
    // dialog reads the same provider it was opened from, so every later stage
    // — downloading, failed, handed off — is a rebuild of the dialog already
    // on screen rather than a second one over it.
    //
    // And closed when the state goes back to idle — "Not now", "Skip",
    // "Close". The buttons only answer the controller; without this the
    // dialog emptied itself and left its barrier up, dimming the application
    // and swallowing the next click.
    ref.listen(updateControllerProvider, (previous, next) {
      if (next.stage == UpdateStage.idle) {
        _close();
        return;
      }
      if (_dialog != null) return;

      final navigator = Navigator.of(context);
      // Bifrost's dialog, in the route this scope keeps hold of so that it
      // can take it away again: a centred dialog from 600 px, a full-screen
      // form below, as `showBifrostDialogRoute` opens one — which is why the
      // form's route leaves the safe area to the form's own bar.
      final windowClass = context.bifrostWindowClass;
      final dialog = DialogRoute<void>(
        context: context,
        themes: InheritedTheme.capture(from: context, to: navigator.context),
        useSafeArea: windowClass != BifrostWindowClass.compact,
        builder: (context) => BifrostWindowClassScope(
          windowClass: windowClass,
          child: const _UpdateDialog(),
        ),
      );
      _dialog = dialog;

      unawaited(
        navigator.push(dialog).whenComplete(() {
          if (_dialog == dialog) _dialog = null;
          // Dismissed from outside — the barrier, the escape key — while the
          // offer was still standing. The same answer as "Not now", so the
          // controller is not left offering a release nobody can see.
          final stage = ref.read(updateControllerProvider).stage;
          if (stage != UpdateStage.idle &&
              stage != UpdateStage.downloading &&
              stage != UpdateStage.handedOff) {
            ref.read(updateControllerProvider.notifier).dismiss();
          }
        }),
      );
    });

    return widget.child;
  }

  void _close() {
    final dialog = _dialog;
    _dialog = null;
    if (dialog == null || !dialog.isActive) return;

    dialog.navigator?.removeRoute(dialog);
  }
}

class _UpdateDialog extends ConsumerWidget {
  const _UpdateDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(updateControllerProvider);
    final controller = ref.read(updateControllerProvider.notifier);

    final release = state.release;
    if (release == null) return const SizedBox.shrink();

    final current = ref.read(runningVersionProvider);

    final actions = switch (state.stage) {
      UpdateStage.downloading || UpdateStage.handedOff => null,
      UpdateStage.needsCommand => [
        TextButton(
          onPressed: controller.dismiss,
          child: Text(l10n.updateClose),
        ),
      ],
      UpdateStage.failed => [
        TextButton(
          onPressed: controller.dismiss,
          child: Text(l10n.updateClose),
        ),
        // Absent for a checksum mismatch. What failed there is not the
        // network, and offering to run it again invites the owner to keep
        // trying until something they should not run finally does.
        if (state.failure != UpdateFailure.checksumMismatch)
          FilledButton(
            onPressed: () => unawaited(controller.download()),
            child: Text(l10n.updateRetry),
          ),
      ],
      _ => [
        TextButton(
          onPressed: () => unawaited(controller.skip()),
          child: Text(l10n.updateSkip),
        ),
        TextButton(
          onPressed: controller.dismiss,
          child: Text(l10n.updateLater),
        ),
        FilledButton(
          onPressed: () => unawaited(controller.download()),
          child: Text(l10n.updateNow),
        ),
      ],
    };

    return BifrostDialogLayout(
      title: state.stage == UpdateStage.needsCommand
          ? l10n.updateNeedsCommandTitle
          : l10n.updateAvailableTitle('${release.version}'),
      // As wide as Bifrost's dialog lets it be, whatever the stage: a dialog
      // that narrowed to a progress bar and widened again for a failure
      // would jump under the owner's pointer.
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: switch (state.stage) {
            UpdateStage.needsCommand => [
              Text(l10n.updateNeedsCommandBody),
              const SizedBox(height: BifrostSpace.s16),
              _Command(command: state.command ?? ''),
            ],
            // Every byte in is what the installer reports as 1, and what
            // follows is the checksum. A size the server did not give is
            // `null` throughout the download, and still a download.
            UpdateStage.downloading => [
              Text(
                (state.progress ?? 0) >= 1
                    ? l10n.updateVerifying
                    : l10n.updateDownloading,
              ),
              const SizedBox(height: BifrostSpace.s16),
              LinearProgressIndicator(
                value: (state.progress ?? 0) >= 1 ? null : state.progress,
              ),
            ],
            UpdateStage.handedOff => [Text(l10n.updateHandedOff)],
            UpdateStage.failed => [
              IconBesideText(
                text: switch (state.failure) {
                  UpdateFailure.noPackage => l10n.updateFailedNoPackage,
                  UpdateFailure.checksumMismatch => l10n.updateFailedChecksum,
                  UpdateFailure.launchFailed => l10n.updateFailedLaunch,
                  _ => l10n.updateFailedDownload,
                },
                icon: Icons.error_outline,
                colour: BifrostColors.of(context).error,
                style: TextStyle(color: BifrostColors.of(context).error),
              ),
            ],
            _ => [
              if (current != null) Text(l10n.updateCurrentVersion('$current')),
              if (release.notes case final notes?) ...[
                const SizedBox(height: BifrostSpace.s16),
                Text(
                  l10n.updateReleaseNotes,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: BifrostSpace.s4),
                // The notes as the release wrote them. Not rendered as
                // Markdown: this application has no Markdown renderer, and
                // one added for a paragraph an owner reads twice a year
                // would be a dependency for a paragraph.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      notes,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
            ],
          },
        ),
      ),
      actions: actions,
    );
  }
}

/// The command to run, in a box that can be copied rather than retyped.
class _Command extends StatefulWidget {
  const _Command({required this.command});

  final String command;

  @override
  State<_Command> createState() => _CommandState();
}

class _CommandState extends State<_Command> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(BifrostSpace.s8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(BifrostRadius.field),
      ),
      child: Row(
        children: [
          Expanded(
            child: SelectableText(
              widget.command,
              style: BifrostTextStyles.mono,
            ),
          ),
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: widget.command));
              if (mounted) setState(() => _copied = true);
            },
            icon: Icon(_copied ? Icons.check : Icons.copy, size: 16),
            label: Text(
              _copied ? l10n.updateCommandCopied : l10n.updateCopyCommand,
            ),
          ),
        ],
      ),
    );
  }
}

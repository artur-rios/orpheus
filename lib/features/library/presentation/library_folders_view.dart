import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/di/providers.dart';
import '../../../core/failures/failure.dart';
import '../../../core/failures/failure_messages.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../shell/presentation/confirmation_dialog.dart';
import '../../shell/presentation/page_end.dart';
import '../data/default_music_folders.dart';

/// The folders the library is built from, and what the last scan found.
///
/// The only screen in this application that talks about the filesystem, and it
/// says what it does in a sentence: the folders are read, and nothing in them
/// is ever moved, changed or deleted. That promise is the reason an owner
/// points a program at their music collection at all.
class LibraryFoldersView extends ConsumerWidget {
  /// Creates the area.
  const LibraryFoldersView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colours = BifrostColors.of(context);
    final folders = ref.watch(libraryFoldersControllerProvider);
    final scan = ref.watch(scanControllerProvider);
    final library = ref.watch(musicLibraryControllerProvider).value;

    return ListView(
      padding: pageEndPadding(context),
      children: [
        Text(l10n.foldersDescription, style: theme.textTheme.bodyMedium),
        const SizedBox(height: BifrostSpace.s16),

        if (folders.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: BifrostSpace.s16),
            child: Text(
              l10n.foldersEmpty,
              style: theme.textTheme.bodyMedium?.copyWith(color: colours.muted),
            ),
          )
        else
          for (final folder in folders)
            _FolderRow(folder: folder, key: ValueKey(folder)),

        const SizedBox(height: BifrostSpace.s16),
        const _Actions(),

        const SizedBox(height: BifrostSpace.s24),
        const Divider(),
        const SizedBox(height: BifrostSpace.s16),

        if (scan.failure case final failure?) _ScanFailure(failure: failure),

        Text(
          library == null || library.scannedAt == null
              ? l10n.scanNever
              : l10n.scanLastAt(
                  DateFormat.yMMMd(
                    Localizations.localeOf(context).toString(),
                  ).add_jm().format(library.scannedAt!.toLocal()),
                ),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: BifrostSpace.s4),
        Text(
          l10n.scanTracksFound(library?.entries.length ?? 0),
          style: theme.textTheme.bodyMedium?.copyWith(color: colours.muted),
        ),

        if (scan.report case final report?) ...[
          const SizedBox(height: BifrostSpace.s8),
          Text(
            l10n.scanReport(
              report.tracks,
              report.added,
              report.updated,
              report.removed,
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: colours.muted),
          ),
          for (final folder in report.unreachableFolders)
            Padding(
              padding: const EdgeInsets.only(top: BifrostSpace.s4),
              child: _FailureLine(
                text: l10n.scanUnreachable(folder),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colours.error,
                ),
                iconSize: BifrostSpace.s16,
              ),
            ),
          // Only where a folder actually failed. An owner whose music is
          // where Android expects it should never be asked for a permission
          // this broad, and offering it on a screen nothing has gone wrong on
          // would be asking for the run of the device on the off chance.
          if (report.unreachableFolders.isNotEmpty) ...[
            const _EveryFolderOffer(),
            const _EveryFolderAlreadyGranted(),
          ],
          if (report.unreadable.isNotEmpty)
            _Unreadable(paths: report.unreadable),
        ],
      ],
    );
  }
}

/// One registered folder, and the way to take it out again.
class _FolderRow extends ConsumerWidget {
  const _FolderRow({required this.folder, super.key});

  final String folder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.folder_outlined),
      title: Text(folder, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: IconButton(
        tooltip: l10n.foldersRemove,
        icon: const Icon(Icons.close),
        onPressed: () async {
          // Asked before it happens, because it changes what the library holds
          // — even though nothing on disk is touched, which is what the
          // question says.
          final confirmed = await ConfirmationDialog.ask(
            context,
            title: l10n.foldersRemoveTitle,
            body: l10n.foldersRemoveBody,
            confirmLabel: l10n.remove,
          );
          if (!confirmed) return;

          // Both read before the removal: the removal takes this row off the
          // screen, and a `ref` whose widget has gone throws rather than
          // answering — which left the scan that empties the folder's tracks
          // out of the library never started.
          final folders = ref.read(libraryFoldersControllerProvider.notifier);
          final scanner = ref.read(scanControllerProvider.notifier);
          await folders.remove(folder);
          await scanner.scan();
        },
      ),
    );
  }
}

/// Add a folder, add the conventional one, and scan.
class _Actions extends ConsumerWidget {
  const _Actions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final folders = ref.watch(libraryFoldersControllerProvider);
    final scanning = ref.watch(scanControllerProvider).isRunning;

    // Offered only while it would do something: once the conventional folder
    // is registered, a button to register it again is a button that reports
    // nothing happened.
    final defaults = [
      for (final folder in defaultMusicFolders(
        platform: ref.watch(hostPlatformProvider),
      ))
        if (!folders.contains(folder)) folder,
    ];

    return Wrap(
      spacing: BifrostSpace.s8,
      runSpacing: BifrostSpace.s8,
      children: [
        FilledButton.icon(
          onPressed: () async {
            final added = await ref
                .read(libraryFoldersControllerProvider.notifier)
                .addByPicking();
            if (added) await ref.read(scanControllerProvider.notifier).scan();
          },
          icon: const Icon(Icons.create_new_folder_outlined),
          label: Text(l10n.foldersAdd),
        ),
        if (defaults.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () async {
              final added = await ref
                  .read(libraryFoldersControllerProvider.notifier)
                  .addAll(defaults);
              if (added) await ref.read(scanControllerProvider.notifier).scan();
            },
            icon: const Icon(Icons.library_music_outlined),
            label: Text(l10n.foldersAddDefault),
          ),
        OutlinedButton.icon(
          // Disabled while one runs rather than queued behind it: a second
          // scan would walk the same folders the first is already walking.
          onPressed: scanning || folders.isEmpty
              ? null
              : () => unawaited(ref.read(scanControllerProvider.notifier).scan()),
          icon: const Icon(Icons.refresh),
          label: Text(l10n.scanNow),
        ),
      ],
    );
  }
}

/// Why the last scan could not run, and what can be done about it.
class _ScanFailure extends ConsumerWidget {
  const _ScanFailure({required this.failure});

  final Failure failure;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Card(
      // The error's own tint, as the scan strip's and the playback bar's
      // notices have it.
      color: theme.colorScheme.errorContainer,
      margin: const EdgeInsets.only(bottom: BifrostSpace.s16),
      child: Padding(
        padding: const EdgeInsets.all(BifrostSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FailureLine(
              text: failure.localizedMessage(l10n),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
              iconSize: BifrostSpace.s20,
            ),
            // The settings screen is the only way out of a permission the
            // system will no longer ask about, so it is offered exactly there
            // and nowhere else.
            if (failure case StoragePermissionDenied(permanently: true)) ...[
              const SizedBox(height: BifrostSpace.s8),
              FilledButton(
                onPressed: () => unawaited(
                  ref
                      .read(libraryAccessControllerProvider.notifier)
                      .openSettings(),
                ),
                child: Text(l10n.openSettings),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The way to read a folder Android will not hand over by path.
///
/// A memory card, or a drive plugged into the phone: both are mounted outside
/// the storage an audio permission covers, so the walk finds nothing and
/// reports the folder as one that is not there. That report is true as far as
/// an ordinary read can tell, and it is also not what the owner needs to know
/// — which is that there is a way, and what it costs.
///
/// Absent on the desktops and absent once it has been granted, because in both
/// cases there is nothing left to offer: the access seam answers that every
/// folder is already readable, and a button to grant what is already granted
/// is a button that reports nothing happened.
class _EveryFolderOffer extends ConsumerWidget {
  const _EveryFolderOffer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    // Only once the platform has answered, and only where the answer is no.
    // While it is still being asked there is nothing to say, and an offer that
    // flickered into a screen a moment after it was opened would be worse than
    // one that arrives with the rest of it.
    if (ref.watch(everyFolderAccessProvider).value != false) {
      return const SizedBox.shrink();
    }

    // The theme's card: a step off the page, by tone.
    return Card(
      margin: const EdgeInsets.only(top: BifrostSpace.s16),
      child: Padding(
        padding: const EdgeInsets.all(BifrostSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.foldersEveryFolderTitle,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: BifrostSpace.s4),
            Text(
              l10n.foldersEveryFolderBody,
              style: theme.textTheme.bodySmall?.copyWith(
                color: BifrostColors.of(context).muted,
              ),
            ),
            const SizedBox(height: BifrostSpace.s8),
            FilledButton(
              onPressed: () async {
                // Both read before the asking, because granting it takes this
                // card off the screen: the answer arriving is what makes the
                // offer moot, and a `ref` reached for afterwards would be one
                // belonging to a widget that is no longer there.
                final access = ref.read(everyFolderAccessProvider.notifier);
                final scan = ref.read(scanControllerProvider.notifier);

                // Straight into a scan, because the folder the owner is
                // standing in front of is the reason they granted it — and
                // asking them to press the other button afterwards would be
                // this screen knowing what to do next and not doing it.
                if (await access.ask()) await scan.scan();
              },
              child: Text(l10n.foldersEveryFolderGrant),
            ),
          ],
        ),
      ),
    );
  }
}

/// What is left to try once all-files access is already granted.
///
/// The other half of [_EveryFolderOffer], and the half an owner reaches by
/// doing exactly what that card asked: the permission is granted, the scan
/// runs again, and the folder on the pen drive still reports as one that is
/// not there. Nothing on this screen used to say why, because the offer takes
/// itself off the screen the moment it is granted — which left the true and
/// useless sentence about a folder that was not there as the last word.
///
/// Why it happens is the mount, not the permission. Android settles what
/// storage a process may reach when the process starts, so a volume mounted
/// after that — a card slotted in, a drive plugged in — and a permission
/// granted after that are both outside the view this run was handed. The next
/// launch is given a new one, and that is the whole of the fix.
///
/// Android only. On the desktops the access seam answers that every folder is
/// readable because there is nothing to ask, and a folder that is missing
/// there is a folder that is genuinely missing.
class _EveryFolderAlreadyGranted extends ConsumerWidget {
  const _EveryFolderAlreadyGranted();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    if (!ref.watch(hostPlatformProvider).needsStoragePermission) {
      return const SizedBox.shrink();
    }
    // Granted, and only granted: while the platform is still being asked there
    // is nothing to say, and where the answer is no the offer above is what
    // belongs on the screen.
    if (ref.watch(everyFolderAccessProvider).value != true) {
      return const SizedBox.shrink();
    }

    // The theme's card: a step off the page, by tone.
    return Card(
      margin: const EdgeInsets.only(top: BifrostSpace.s16),
      child: Padding(
        padding: const EdgeInsets.all(BifrostSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.foldersEveryFolderGrantedTitle,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: BifrostSpace.s4),
            Text(
              l10n.foldersEveryFolderGrantedBody,
              style: theme.textTheme.bodySmall?.copyWith(
                color: BifrostColors.of(context).muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The files whose tags could not be read.
///
/// Named, behind a disclosure: they are still in the library and still play,
/// so this is a list to look at when something is listed as untitled — not a
/// problem the owner has to deal with before they can listen to anything.
class _Unreadable extends StatelessWidget {
  const _Unreadable({required this.paths});

  final List<String> paths;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(
        l10n.scanUnreadable(paths.length),
        style: theme.textTheme.bodySmall?.copyWith(
          color: BifrostColors.of(context).muted,
        ),
      ),
      children: [
        for (final path in paths)
          Padding(
            padding: const EdgeInsets.only(bottom: BifrostSpace.s4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SelectableText(path, style: theme.textTheme.bodySmall),
            ),
          ),
      ],
    );
  }
}

/// Words that report a failure, with the error icon before them: a failure
/// is never told by colour alone.
///
/// The icon is centred on the words' first line, however the text is
/// scaled, and is not read out: the words already say it.
class _FailureLine extends StatelessWidget {
  const _FailureLine({
    required this.text,
    required this.style,
    required this.iconSize,
  });

  final String text;
  final TextStyle? style;

  /// How large the icon is beside words of [style].
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final drawn = DefaultTextStyle.of(context).style.merge(style);
    final fontSize = drawn.fontSize ?? iconSize;
    final line =
        MediaQuery.textScalerOf(context).scale(fontSize) * (drawn.height ?? 1);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: line < iconSize ? iconSize : line,
            child: Icon(
              Icons.error_outline,
              size: iconSize,
              color: BifrostColors.of(context).error,
            ),
          ),
        ),
        const SizedBox(width: BifrostSpace.s8),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}

import 'dart:async';
import 'dart:typed_data';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/breakpoints.dart';
import '../../library/domain/library_access.dart';
import '../../library/domain/music_entry.dart';
import '../application/autofill_controller.dart';
import '../domain/autofill_field.dart';
import '../domain/metadata_source.dart';
import '../domain/proposals.dart';
import '../domain/release.dart';
import '../domain/tag_writer.dart';
import 'autofill_field_names.dart';

/// Where the owner sees every change an autofill would make, and confirms it.
class AutofillScreen extends ConsumerStatefulWidget {
  /// Creates the screen for [entries].
  const AutofillScreen({
    required this.entries,
    required this.fields,
    required this.kind,
    this.matchAgainst,
    this.onWritten,
    super.key,
  });

  /// The files to fill.
  final List<MusicEntry> entries;

  /// The tags the owner chose.
  final Set<AutofillField> fields;

  /// A record or a lone track.
  final AutofillKind kind;

  /// The whole record [entries] belong to, where they are only some of it: the
  /// record is matched as a whole and only [entries] are proposed changes.
  final List<MusicEntry>? matchAgainst;

  /// Called once when the writing finishes with at least one file written.
  final void Function()? onWritten;

  @override
  ConsumerState<AutofillScreen> createState() => _AutofillScreenState();
}

class _AutofillScreenState extends ConsumerState<AutofillScreen> {
  final TextEditingController _query = TextEditingController();
  bool _notified = false;

  @override
  void initState() {
    super.initState();
    // Once, though a retry can finish a second time.
    ref.listenManual(autofillControllerProvider, (_, next) {
      if (_notified || next.stage != AutofillStage.finished) return;
      if (!next.outcomes.values.contains(WriteOutcome.written)) return;

      _notified = true;
      widget.onWritten?.call();
    });
    // After the first frame, so the controller is being watched — kept alive —
    // before the lookup starts.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(autofillControllerProvider.notifier)
            .start(
              widget.entries,
              widget.fields,
              kind: widget.kind,
              matchAgainst: widget.matchAgainst,
            ),
      );
    });
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(autofillControllerProvider);
    final controller = ref.read(autofillControllerProvider.notifier);

    ref.listen(autofillControllerProvider.select((s) => s.query), (_, query) {
      if (_query.text != query) _query.text = query;
    });

    return Scaffold(
      appBar: AppBar(title: Text(l10n.autofillAction)),
      body: switch (state.stage) {
        AutofillStage.idle ||
        AutofillStage.searching => _Waiting(text: l10n.autofillSearching),
        AutofillStage.failed => _Failed(
          failure: state.failure,
          onRetry: () => unawaited(controller.retryLookup()),
        ),
        AutofillStage.writing => _Waiting(
          text: l10n.autofillWriting(state.written, state.total),
        ),
        AutofillStage.finished => _Summary(
          state: state,
          onRetry: () => unawaited(controller.retry()),
        ),
        AutofillStage.reviewing => _Review(state: state, query: _query),
      },
      bottomNavigationBar: switch (state.stage) {
        AutofillStage.reviewing => _WriteBar(state: state),
        AutofillStage.writing => Padding(
          padding: const EdgeInsets.all(BifrostSpace.s16),
          child: OutlinedButton(
            onPressed: controller.cancel,
            child: Text(l10n.autofillCancel),
          ),
        ),
        AutofillStage.finished => Padding(
          padding: const EdgeInsets.all(BifrostSpace.s16),
          child: FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.autofillClose),
          ),
        ),
        _ => null,
      },
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: BifrostSpace.s16),
        Text(text),
      ],
    ),
  );
}

class _Failed extends StatelessWidget {
  const _Failed({required this.failure, required this.onRetry});

  final MetadataSourceFailure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            failure == MetadataSourceFailure.rateLimited
                ? l10n.autofillRateLimited
                : l10n.autofillUnreachable,
          ),
          const SizedBox(height: BifrostSpace.s16),
          FilledButton(onPressed: onRetry, child: Text(l10n.autofillTryAgain)),
        ],
      ),
    );
  }
}

class _Review extends ConsumerWidget {
  const _Review({required this.state, required this.query});

  final AutofillState state;
  final TextEditingController query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = ref.read(autofillControllerProvider.notifier);
    final release = state.release;

    final field = TextField(
      controller: query,
      decoration: InputDecoration(labelText: l10n.autofillSearchLabel),
      onSubmitted: (text) => unawaited(controller.search(text)),
    );
    void searchAgain() => unawaited(controller.search(query.text));

    return ListView(
      padding: const EdgeInsets.all(BifrostSpace.s16),
      children: [
        // On a phone the action has a line of its own under the field, at
        // its edge: beside it, it leaves the field no room for the words,
        // and with large text it does not fit at all.
        if (Breakpoint.from(context) == Breakpoint.phone)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              field,
              BifrostLinkButton(
                onPressed: searchAgain,
                label: Text(l10n.autofillSearchAgain),
              ),
            ],
          )
        else
          Row(
            children: [
              Expanded(child: field),
              const SizedBox(width: BifrostSpace.s8),
              TextButton(
                onPressed: searchAgain,
                child: Text(l10n.autofillSearchAgain),
              ),
            ],
          ),
        const SizedBox(height: BifrostSpace.s16),
        if (release == null)
          Text(l10n.autofillNothingFound, style: theme.textTheme.titleMedium)
        else ...[
          _ReleaseHeader(
            release: release.release,
            candidates: state.candidates,
          ),
          if (state.refusal != null) AutofillRefusal(decision: state.refusal!),
          if (state.coverMissing)
            Padding(
              padding: const EdgeInsets.only(top: BifrostSpace.s8),
              child: Text(
                l10n.autofillCoverMissing,
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (state.coverUnavailable)
            Padding(
              padding: const EdgeInsets.only(top: BifrostSpace.s8),
              child: Text(
                l10n.autofillCoverUnavailable,
                style: theme.textTheme.bodySmall,
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => controller.toggleAll(state.acceptedCount == 0),
              child: Text(
                state.acceptedCount == 0
                    ? l10n.autofillTickAll
                    : l10n.autofillUntickAll,
              ),
            ),
          ),
          for (final proposal in state.proposals)
            _ProposalCard(proposal: proposal),
        ],
      ],
    );
  }
}

class _ReleaseHeader extends ConsumerWidget {
  const _ReleaseHeader({required this.release, required this.candidates});

  final ReleaseCandidate release;
  final List<ReleaseCandidate> candidates;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final tile = ListTile(
      title: Text(release.title, style: theme.textTheme.titleMedium),
      subtitle: Text(_describe(release)),
    );
    if (candidates.length < 2) return Card(child: tile);

    // The other releases are offered on a line of their own under the
    // release's text, at its keyline: beside the title, a button competes
    // with it for one row and loses on a phone.
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          tile,
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: BifrostSpace.s16,
              end: BifrostSpace.s16,
              bottom: BifrostSpace.s4,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: MenuAnchor(
                menuChildren: [
                  for (final candidate in candidates)
                    MenuItemButton(
                      onPressed: () => unawaited(
                        ref
                            .read(autofillControllerProvider.notifier)
                            .chooseRelease(candidate.id),
                      ),
                      child: Text(
                        '${candidate.title} — ${_describe(candidate)}',
                      ),
                    ),
                ],
                builder: (context, menu, _) => BifrostLinkButton(
                  onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                  label: Text(l10n.autofillDifferentRelease),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A release's artist, year, country, format and disambiguation, as one line.
String _describe(ReleaseCandidate release) => [
  release.artist,
  if (release.year case final year?) '$year',
  ?release.country,
  ?release.format,
  ?release.disambiguation,
].where((part) => part.isNotEmpty).join(' · ');

/// Says the owner refused write access, and offers the system settings where
/// the refusal is for good.
class AutofillRefusal extends ConsumerWidget {
  /// Creates the notice for [decision].
  const AutofillRefusal({required this.decision, super.key});

  /// What the owner said; not a grant.
  final LibraryAccessDecision decision;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: BifrostSpace.s8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.autofillAccessRefused,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
          if (decision == LibraryAccessDecision.deniedPermanently)
            TextButton(
              onPressed: () => unawaited(
                ref
                    .read(libraryAccessControllerProvider.notifier)
                    .openSettings(),
              ),
              child: Text(l10n.autofillOpenSettings),
            ),
        ],
      ),
    );
  }
}

class _ProposalCard extends ConsumerWidget {
  const _ProposalCard({required this.proposal});

  final FileProposal proposal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = ref.read(autofillControllerProvider.notifier);
    final path = proposal.entry.file.path;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final allTicked = proposal.acceptedCount == proposal.changes.length;

    final note = switch (proposal.blockedBecause) {
      ProposalBlock.unwritableFormat => l10n.autofillUnwritable,
      ProposalBlock.unsafeTags => l10n.autofillUnsafeTags,
      ProposalBlock.noMatch => l10n.autofillNoMatch,
      null when proposal.changes.isEmpty => l10n.autofillNoChanges,
      null => null,
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(BifrostSpace.s8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    proposal.entry.file.name,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                // This file's changes, all at once: ticked where every one is,
                // dashed where some are, and a tap ticks them all unless all
                // already are.
                if (proposal.changes.isNotEmpty)
                  Checkbox(
                    key: ValueKey('autofill-file-toggle-$path'),
                    tristate: true,
                    value: allTicked
                        ? true
                        : (proposal.acceptedCount == 0 ? false : null),
                    onChanged: (_) => controller.toggleFile(path, !allTicked),
                    semanticLabel: allTicked
                        ? l10n.autofillUntickAll
                        : l10n.autofillTickAll,
                  ),
              ],
            ),
            if (note != null) Text(note, style: muted),
            if (proposal.notWritable.isNotEmpty)
              Text(
                l10n.autofillNotWritableFields(
                  [
                    for (final f in proposal.notWritable)
                      autofillFieldName(l10n, f),
                  ].join(', '),
                ),
                style: muted,
              ),
            for (final change in proposal.changes)
              CheckboxListTile(
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                value: change.accepted,
                onChanged: (_) => controller.toggle(path, change.field),
                title: Text(autofillFieldName(l10n, change.field)),
                subtitle: change.field == AutofillField.cover
                    ? _CoverChange(
                        before: change.before as Uint8List?,
                        after: change.after as Uint8List?,
                      )
                    : Row(
                        children: [
                          Flexible(
                            child: Text(_shown(change.before), style: muted),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: BifrostSpace.s4,
                            ),
                            child: Icon(Icons.arrow_forward, size: 14),
                          ),
                          Flexible(child: Text(_shown(change.after))),
                        ],
                      ),
              ),
          ],
        ),
      ),
    );
  }

  static String _shown(Object? value) => value == null ? '—' : '$value';
}

class _CoverChange extends StatelessWidget {
  const _CoverChange({required this.before, required this.after});

  final Uint8List? before;
  final Uint8List? after;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _thumb(before),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: BifrostSpace.s4),
        child: Icon(Icons.arrow_forward, size: 14),
      ),
      _thumb(after),
    ],
  );

  Widget _thumb(Uint8List? bytes) => SizedBox.square(
    dimension: 48,
    child: bytes == null
        ? const Icon(Icons.album_outlined)
        : Image.memory(
            bytes,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
          ),
  );
}

class _WriteBar extends ConsumerWidget {
  const _WriteBar({required this.state});

  final AutofillState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(BifrostSpace.s16),
        child: FilledButton(
          onPressed: state.acceptedCount == 0
              ? null
              : () => unawaited(
                  ref.read(autofillControllerProvider.notifier).write(),
                ),
          child: Text(
            l10n.autofillWrite(state.acceptedCount, state.filesWithChanges),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.state, required this.onRetry});

  final AutofillState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final written = state.outcomes.values
        .where((o) => o == WriteOutcome.written)
        .length;
    final refused = {
      for (final MapEntry(:key, :value) in state.outcomes.entries)
        if (value != WriteOutcome.written) key: value,
    };
    // Files that had ticked changes but were never reached: cancelled first.
    final unreached = [
      for (final p in state.proposals)
        if (p.acceptedCount > 0 &&
            !state.outcomes.containsKey(p.entry.file.path))
          p.entry.file.path,
    ];
    final retryable = refused.values.any(
      (o) => o == WriteOutcome.inUse || o == WriteOutcome.failed,
    );

    return ListView(
      padding: const EdgeInsets.all(BifrostSpace.s16),
      children: [
        Text(l10n.autofillWritten(written), style: theme.textTheme.titleMedium),
        for (final MapEntry(key: path, value: outcome) in refused.entries)
          ListTile(
            dense: true,
            title: Text(path.split(RegExp(r'[/\\]')).last),
            subtitle: Text(writeOutcomeReason(l10n, path, outcome)),
          ),
        for (final path in unreached)
          ListTile(
            dense: true,
            title: Text(path.split(RegExp(r'[/\\]')).last),
            subtitle: Text(l10n.autofillOutcomeNotWritten),
          ),
        if (retryable)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onRetry,
              child: Text(l10n.autofillTryAgain),
            ),
          ),
      ],
    );
  }
}

/// Why the file at [path] was not written, as [outcome] says.
String writeOutcomeReason(
  AppLocalizations l10n,
  String path,
  WriteOutcome outcome,
) => switch (outcome) {
  WriteOutcome.changedSinceRead => l10n.autofillOutcomeChanged,
  WriteOutcome.inUse => l10n.autofillOutcomeInUse,
  WriteOutcome.denied => l10n.autofillOutcomeDenied,
  // A kind of file Orpheus writes, whose tag the editor refused.
  WriteOutcome.unsupported when canWriteTagsTo(path) => l10n.autofillUnsafeTags,
  WriteOutcome.unsupported => l10n.autofillOutcomeUnsupported,
  _ => l10n.autofillOutcomeFailed,
};

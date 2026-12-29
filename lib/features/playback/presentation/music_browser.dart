import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/breakpoints.dart';
import '../../library/domain/music_entry.dart';
import '../../library/domain/music_grouping.dart';
import '../application/music_browse_controller.dart';
import '../application/music_navigator.dart';
import '../domain/music_layout.dart';
import 'music_display_name.dart';
import 'music_rows.dart';
import 'music_scope.dart';

/// One step of the breadcrumb: what it says, and where it leads — `null` for
/// a crumb that is only text.
typedef MusicCrumb = ({String label, VoidCallback? onTap});

/// Artists, Albums and Songs, the drills into them, and the way back out.
///
/// Not the Music tab itself but what the Music tab draws, so that a genre
/// opened in Genres is browsed exactly as the whole library is: the same
/// views, the same rows and tiles, the same breadcrumb. What differs between
/// the two is handed in — what is browsed, which navigator keeps the owner's
/// place, what the root of the breadcrumb is called and what shuffle plays.
///
/// The rows below it navigate and play through the nearest `MusicScope`, so
/// a browser away from the Music tab is drawn inside one naming the same
/// [navigator].
class MusicBrowser extends ConsumerWidget {
  /// Creates the browser.
  const MusicBrowser({
    required this.state,
    required this.library,
    required this.songs,
    required this.navigator,
    required this.rootLabel,
    required this.onShuffle,
    required this.shuffleTooltip,
    required this.selectionPlace,
    this.leadingCrumbs = const [],
    this.fallbackLibrary,
    this.listFrame,
    this.onAutofill,
    super.key,
  });

  /// Where the owner is.
  final MusicBrowseState state;

  /// What Artists, Albums and an open artist or record are drawn from.
  final List<MusicEntry> library;

  /// The Songs view, already in the order it is shown in.
  ///
  /// Handed in rather than derived from [library]: under a genre, Songs lists
  /// only the tracks tagged with it, while [library] holds the genre's records
  /// whole.
  ///
  /// Read only where [showsSongs] says the Songs list is on screen, and a
  /// caller passes `const []` everywhere else: putting a library in song
  /// order is a sort of every track, and this browser is rebuilt on every
  /// drill, view switch and change of layout.
  final List<MusicEntry> songs;

  /// Whether [state] puts the Songs list on screen — the one place [songs]
  /// is read.
  ///
  /// An open record shows its own tracks whichever view it was opened from;
  /// every other state of the Songs view is the list.
  static bool showsSongs(MusicBrowseState state) =>
      !state.inAlbum && state.view == MusicView.songs;

  /// What the view switcher and the breadcrumb steer.
  final MusicNavigator navigator;

  /// The breadcrumb's own root — what the top of this browser is called.
  final String rootLabel;

  /// Crumbs drawn before [rootLabel], each leading where its own `onTap`
  /// says.
  ///
  /// Where there are any, the breadcrumb is shown at the top as well: it is
  /// then the way back out of the browser, not only out of a drill. Where
  /// there are none, it is hidden at the top, where it would say nothing but
  /// the name of the view the owner is already in.
  final List<MusicCrumb> leadingCrumbs;

  /// Where an open record with no tracks in [library] is drawn from instead,
  /// or `null` to draw it from [library] alone.
  ///
  /// A record that lost a genre's tag while it was open under that genre is
  /// still the record the owner is looking at; drawing it from the genre
  /// would empty the screen under its own name.
  final List<MusicEntry>? fallbackLibrary;

  /// What the controls bar's shuffle button plays at the top of the browser,
  /// before an artist or a record is opened — below that, it shuffles what is
  /// open.
  final VoidCallback onShuffle;

  /// What the controls bar's shuffle button says it does at the top of the
  /// browser.
  final String shuffleTooltip;

  /// Which browser this is, as the start of every song list's identity —
  /// `'music'` for the Music tab, the genre for one opened in Genres.
  ///
  /// Songs under Music and Songs under Rock are two lists, and a selection
  /// made in one is not the other's; the rest of the identity is where the
  /// owner has drilled to.
  final Object selectionPlace;

  /// What *Autofill tags…* in the controls bar's ⋮ menu does, or `null` for
  /// a browser with no such menu.
  ///
  /// Autofills what [onShuffle] plays: the whole library under Music, the
  /// genre's songs inside one.
  final VoidCallback? onAutofill;

  /// What the list is drawn inside, or `null` for the list alone.
  ///
  /// The Music tab's: its loading, failure and empty states take the list's
  /// place under the controls and the breadcrumb, which stay on screen
  /// through all of them — the owner can still choose a view, or shuffle,
  /// while the library is read.
  final Widget Function(BuildContext context, Widget list)? listFrame;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(musicLayoutControllerProvider);
    final list = _List(
      state: state,
      library: library,
      songs: songs,
      fallbackLibrary: fallbackLibrary,
      layout: layout,
      selectionPlace: selectionPlace,
    );

    final (shuffle, tooltip) = _shuffleHere(context, ref);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Controls(
          view: state.view,
          layout: layout,
          navigator: navigator,
          onShuffle: shuffle,
          shuffleTooltip: tooltip,
          onAutofill: onAutofill,
        ),
        const SizedBox(height: BifrostSpace.s8),
        _Breadcrumb(
          state: state,
          navigator: navigator,
          rootLabel: rootLabel,
          leadingCrumbs: leadingCrumbs,
        ),
        Expanded(child: listFrame?.call(context, list) ?? list),
      ],
    );
  }

  /// What the toolbar's shuffle plays where the owner is, and what it says.
  ///
  /// What they are looking at: [onShuffle] at the top of the browser, the
  /// artist once one is open, the record once one is. Gathered as the row's
  /// own shuffle gathers it — from the group's first track, within the
  /// nearest [MusicScope] — so the toolbar and the row it came from always
  /// queue the same tracks. A level with nothing left in it offers no
  /// shuffle at all rather than the top level's under another name.
  (VoidCallback?, String) _shuffleHere(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final within = musicWithinOf(context);
    final player = ref.read(audioPlaybackControllerProvider.notifier);

    if (state.inAlbum) {
      final tracks = _openRecordTracks(state, library, fallbackLibrary);
      final seed = tracks.isEmpty ? null : tracks.first.file;

      return (
        seed == null
            ? null
            : () => unawaited(
                player.playAlbum(seed, shuffled: true, within: within),
              ),
        l10n.audioShuffleAlbum,
      );
    }

    if (state.view == MusicView.artists && state.inArtist) {
      final records = albumsOfArtist(state.artist, library);
      final seed = records.isEmpty || records.first.entries.isEmpty
          ? null
          : records.first.entries.first.file;

      return (
        seed == null
            ? null
            : () => unawaited(
                player.playArtist(seed, shuffled: true, within: within),
              ),
        l10n.audioShuffleArtist,
      );
    }

    return (onShuffle, shuffleTooltip);
  }
}

/// The tracks of the record [state] has open: from [library], or from
/// [fallbackLibrary] where [library] no longer holds any of them.
List<MusicEntry> _openRecordTracks(
  MusicBrowseState state,
  List<MusicEntry> library,
  List<MusicEntry>? fallbackLibrary,
) {
  final tracks = tracksOfAlbum(state.album, state.artist, library);

  return tracks.isEmpty && fallbackLibrary != null
      ? tracksOfAlbum(state.album, state.artist, fallbackLibrary)
      : tracks;
}

/// The view switcher, the shuffle button, the ⋮ menu where there is one and the
/// layout switcher.
///
/// One row wherever one row holds them, and two on a phone, where it does not.
/// The three of them want about 545 logical pixels together — 585 in
/// Portuguese, whose words for these are longer — and a 393-pixel handset
/// offers 361 between its margins. What that shortfall used to buy was a
/// segmented control squeezed until its labels wrapped mid-word: "Albu / ms".
///
/// Reflowed rather than reshaped. Nothing here changes what it is or what it
/// says on a narrow screen — the switcher takes a row of its own, at the full
/// width, which is what a segmented control does on a phone anyway, and the
/// two controls that are already icons sit under its right edge. The tiers
/// above it are untouched.
class _Controls extends StatelessWidget {
  const _Controls({
    required this.view,
    required this.layout,
    required this.navigator,
    required this.onShuffle,
    required this.shuffleTooltip,
    required this.onAutofill,
  });

  final MusicView view;
  final MusicLayout layout;
  final MusicNavigator navigator;
  final VoidCallback? onShuffle;
  final String shuffleTooltip;
  final VoidCallback? onAutofill;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final autofill = onAutofill;
    final shuffle = IconButton(
      tooltip: shuffleTooltip,
      icon: const Icon(Icons.shuffle),
      onPressed: onShuffle,
    );
    // Beside shuffle, since both are about everything the browser shows, and
    // only where the caller has something to offer in it.
    final more = autofill == null
        ? null
        : MenuAnchor(
            menuChildren: [
              MenuItemButton(
                leadingIcon: const Icon(Icons.auto_fix_high_outlined),
                onPressed: autofill,
                child: Text(l10n.autofillAction),
              ),
            ],
            builder: (context, menu, _) => IconButton(
              tooltip: l10n.musicGroupActions,
              icon: const Icon(Icons.more_vert),
              onPressed: () => menu.isOpen ? menu.close() : menu.open(),
            ),
          );

    if (!Breakpoint.from(context).usesBottomNavigation) {
      return Row(
        children: [
          Expanded(
            child: _ViewSwitcher(selected: view, navigator: navigator),
          ),
          shuffle,
          ?more,
          MusicLayoutSwitcher(selected: layout),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ViewSwitcher(selected: view, navigator: navigator, fillsWidth: true),
        const SizedBox(height: BifrostSpace.s4),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            shuffle,
            ?more,
            MusicLayoutSwitcher(selected: layout),
          ],
        ),
      ],
    );
  }
}

/// Which list the browser is showing, given where the owner has drilled to.
class _List extends StatelessWidget {
  const _List({
    required this.state,
    required this.library,
    required this.songs,
    required this.fallbackLibrary,
    required this.layout,
    required this.selectionPlace,
  });

  final MusicBrowseState state;
  final List<MusicEntry> library;
  final List<MusicEntry> songs;
  final List<MusicEntry>? fallbackLibrary;
  final Object selectionPlace;

  /// Rows or tiles, the same choice wherever the owner has drilled to: a
  /// layout that changed under them as they went into a record would be a
  /// setting they had to re-make at every level.
  final MusicLayout layout;

  /// The open record's tracks: from [library], or from [fallbackLibrary]
  /// where [library] no longer holds any of them.
  List<MusicEntry> _recordTracks() =>
      _openRecordTracks(state, library, fallbackLibrary);

  /// Which song list is on screen: this browser, and where in it the owner
  /// is. Opening another record, or switching views, names another list, and
  /// a selection made in the last one ends.
  Object get _selectionScope =>
      (selectionPlace, state.view, state.artist, state.album, state.inAlbum);

  /// Where this list keeps how far it is scrolled: one place for every list
  /// the owner can be in, rows and tiles apart.
  ///
  /// Each list is built afresh as the owner drills in and out, and a new list
  /// starts at the top. Keyed like this, it starts instead where the last
  /// list of the same name was left — which is what lets an owner open an
  /// artist halfway down the Artists, come back by the breadcrumb, and carry
  /// on from where they were rather than from A.
  Key get _scrollKey => PageStorageKey<Object>((
    selectionPlace,
    state.view,
    state.artist,
    state.album,
    state.inArtist,
    state.inAlbum,
    layout,
  ));

  @override
  Widget build(BuildContext context) => switch (state) {
    MusicBrowseState(inAlbum: true) => MusicTrackList(
      key: _scrollKey,
      entries: _recordTracks(),
      numbered: true,
      selectionScope: _selectionScope,
    ),
    MusicBrowseState(view: MusicView.artists, inArtist: true) => MusicGroupList(
      key: _scrollKey,
      groups: albumsOfArtist(state.artist, library),
      kind: MusicGroupKind.album,
      layout: layout,
    ),
    MusicBrowseState(view: MusicView.artists) => MusicGroupList(
      key: _scrollKey,
      groups: artistsIn(library),
      kind: MusicGroupKind.artist,
      layout: layout,
      indexed: true,
    ),
    MusicBrowseState(view: MusicView.albums) => MusicGroupList(
      key: _scrollKey,
      groups: albumsIn(library),
      kind: MusicGroupKind.album,
      layout: layout,
      indexed: true,
    ),
    MusicBrowseState(view: MusicView.songs) => MusicTrackList(
      key: _scrollKey,
      entries: songs,
      numbered: false,
      selectionScope: _selectionScope,
      indexed: true,
    ),
  };
}

/// Rows or tiles, remembered.
///
/// One choice for every browser, not one per screen: an owner who prefers a
/// wall of sleeves prefers it under a genre too, and for their playlists.
class MusicLayoutSwitcher extends ConsumerWidget {
  /// Creates the switcher, showing [selected].
  const MusicLayoutSwitcher({required this.selected, super.key});

  /// The layout in use.
  final MusicLayout selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    return SegmentedButton<MusicLayout>(
      segments: [
        for (final layout in MusicLayout.values)
          ButtonSegment(
            value: layout,
            icon: Icon(layout.icon),
            tooltip: layout.label(l10n),
          ),
      ],
      selected: {selected},
      showSelectedIcon: false,
      onSelectionChanged: (chosen) => unawaited(
        ref.read(musicLayoutControllerProvider.notifier).choose(chosen.single),
      ),
    );
  }
}

/// How each layout presents itself in the switcher.
extension _MusicLayoutPresentation on MusicLayout {
  IconData get icon => switch (this) {
    MusicLayout.list => Icons.view_list_outlined,
    MusicLayout.grid => Icons.grid_view_outlined,
  };

  String label(AppLocalizations l10n) => switch (this) {
    MusicLayout.list => l10n.layoutList,
    MusicLayout.grid => l10n.layoutGrid,
  };
}

/// The three views.
class _ViewSwitcher extends StatelessWidget {
  const _ViewSwitcher({
    required this.selected,
    required this.navigator,
    this.fillsWidth = false,
  });

  final MusicView selected;
  final MusicNavigator navigator;

  /// Whether it spreads across everything it is given.
  ///
  /// It does on a phone, where it has a row to itself and the three views
  /// divide it evenly — which is what stops the labels wrapping, since each
  /// segment is then a third of the row rather than a third of what two other
  /// controls left over. Everywhere else it is one of three controls sharing a
  /// row, and takes only the width its words need.
  final bool fillsWidth;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final button = SegmentedButton<MusicView>(
      segments: [
        for (final view in MusicView.values)
          ButtonSegment(
            value: view,
            // On one line always: a label that does not fit its segment, as
            // on a small phone with large text, is drawn smaller rather than
            // broken mid-word.
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(view.label(l10n)),
            ),
          ),
      ],
      selected: {selected},
      showSelectedIcon: false,
      // What makes it divide the row rather than sit at its natural width.
      // `Alignment.center` would not: an [Align] loosens what it passes down,
      // and a segmented button given a loose width takes only what its
      // longest label asks for.
      expandedInsets: fillsWidth ? EdgeInsets.zero : null,
      onSelectionChanged: (chosen) => navigator.show(chosen.single),
    );

    return fillsWidth
        ? button
        : Align(alignment: Alignment.centerLeft, child: button);
  }
}

/// How each view names itself.
extension _MusicViewPresentation on MusicView {
  String label(AppLocalizations l10n) => switch (this) {
    MusicView.artists => l10n.musicViewArtists,
    MusicView.albums => l10n.musicViewAlbums,
    MusicView.songs => l10n.musicViewSongs,
  };
}

/// How far in the owner is, and the way back out.
class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({
    required this.state,
    required this.navigator,
    required this.rootLabel,
    required this.leadingCrumbs,
  });

  final MusicBrowseState state;
  final MusicNavigator navigator;
  final String rootLabel;
  final List<MusicCrumb> leadingCrumbs;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final drilled = state.inArtist || state.inAlbum;

    // At the top with nothing before the root, the breadcrumb would be the
    // root alone: the name of the view the owner is already in.
    if (!drilled && leadingCrumbs.isEmpty) return const SizedBox.shrink();

    final crumbs = <MusicCrumb>[
      ...leadingCrumbs,
      (label: rootLabel, onTap: drilled ? navigator.upToArtists : null),
      // The record's artist, on both paths into a record: whose record it is
      // is a fact about the record, not about how the owner reached it — so on
      // the Albums path, where no artist was ever drilled through, this crumb
      // is the only place an ordinary record's artist is named at all.
      if (drilled)
        (
          label: state.artist ?? l10n.musicUnknownArtist,
          // A control only where it leads somewhere the owner has been: the
          // Artists path came through this artist's own list of albums and
          // goes back to it. Reached from Albums there is no such list to
          // return to — inventing one would take the owner somewhere they
          // never were — so the name is plain text.
          onTap: state.inArtist && state.inAlbum ? navigator.upToArtist : null,
        ),
      if (state.inAlbum)
        (label: state.album ?? l10n.musicUnknownAlbum, onTap: null),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: BifrostSpace.s8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (index, (:label, :onTap)) in crumbs.indexed) ...[
              if (index > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: BifrostSpace.s8,
                  ),
                  child: Text(
                    '›',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: BifrostColors.of(context).muted,
                    ),
                  ),
                ),
              // The last crumb is where the owner already is, so it is text
              // rather than a control that would do nothing.
              if (onTap == null)
                Text(label, style: theme.textTheme.bodySmall)
              else
                // A link on the keyline: its label starts at the edge of its
                // box, so the first crumb lines up with the page under the
                // controls, and the gaps either side of a separator match.
                BifrostLinkButton(onPressed: onTap, label: Text(label)),
            ],
          ],
        ),
      ),
    );
  }
}

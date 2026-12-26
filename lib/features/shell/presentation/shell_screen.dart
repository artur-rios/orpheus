import 'dart:async';
import 'dart:math';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/breakpoints.dart';
import '../../autofill/presentation/batch_autofill_indicator.dart';
import '../../library/presentation/library_folders_view.dart';
import '../../library/presentation/scan_strip.dart';
import '../../playback/presentation/genres_view.dart';
import '../../playback/presentation/music_library_view.dart';
import '../../playback/presentation/now_playing_screen.dart';
import '../../playback/presentation/queue_view.dart';
import '../../playback/presentation/search_results_view.dart';
import '../../playlists/presentation/playlists_view.dart';
import '../../stats/presentation/music_stats_screen.dart';
import '../application/shell_controller.dart';
import '../domain/shell_destination.dart';
import 'brand.dart';
import 'playback_bar.dart';
import 'preferences_dialog.dart';
import 'shell_navigation.dart';

/// The application shell.
///
/// Four regions and no more: the bar across the top, the destinations, the
/// content area, and the playback bar across the bottom. Everything the owner
/// does happens inside the content area, which is why this widget stays this
/// small — it is a frame, and a frame that grew feature logic would be the
/// thing every later change has to edit.
///
/// The frame itself is Bifrost's: where the destinations go changes with the
/// window — a bar across the bottom on a phone, a rail with its labels from a
/// tablet's width, a sidebar with the brand from a desktop's — and the scan
/// strip and the playback bar are its footer, above the phone's bar and a
/// panel of their own under the rest from a tablet's width up.
class ShellScreen extends ConsumerWidget {
  /// Creates the shell.
  const ShellScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final destination = ref.watch(shellControllerProvider);

    // The player opens itself when a track starts, from wherever it was
    // started — the shell is where every path into playback converges, so a
    // listener here is the one place that covers all of them without any call
    // site having to remember to open it.
    //
    // `ref.listen` rather than reading the queue in `build` and pushing from
    // inside it: a route push is a side effect, and Riverpod only calls the
    // callback once the state change has been committed — after this build,
    // not during it — which is what lets `Navigator.push` run here safely.
    ref.listen(audioPlaybackControllerProvider, (previous, next) {
      final started = next.current?.path;
      if (started == null || started == previous?.current?.path) return;
      // The owner's own switch: off means a track starts where they left the
      // player, rather than in front of it.
      if (!ref.read(preferencesControllerProvider).opensPlayerOnPlay) return;

      unawaited(NowPlayingScreen.show(context));
    });

    return BifrostScaffold(
      destinations: [
        for (final destination in ShellDestination.values)
          BifrostDestination(
            icon: destination.icon,
            selectedIcon: destination.selectedIcon,
            label: destination.label(l10n),
          ),
      ],
      selectedIndex: ShellDestination.values.indexOf(destination),
      onDestinationSelected: (index) => ref
          .read(shellControllerProvider.notifier)
          .go(ShellDestination.values[index]),
      appBar: _appBar(context, destination),
      brand: const OrpheusBrand(),
      // Always there, so that the phone's navigation bar under it is never
      // rebuilt: the playback bar says "Nothing is playing" rather than
      // leaving.
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Whatever the scan is doing, above the playback bar and below
          // everything else. It takes no height when there is nothing to say.
          //
          // Not its failures while the folders screen is open: that screen
          // says the same thing at length and offers the settings button a
          // permanent refusal needs, and the same sentence twice on one screen
          // reads as two problems.
          ScanStrip(showsFailure: destination != ShellDestination.folders),
          const PlaybackBar(),
        ],
      ),
      body: _Content(destination: destination),
    );
  }

  /// The bar across the top: where the owner is, what they are searching for,
  /// and the preferences. A plain [AppBar], which the shell lines up with the
  /// page and gives its page title.
  AppBar _appBar(BuildContext context, ShellDestination destination) {
    final title = destination.label(AppLocalizations.of(context));

    return AppBar(
      title: Text(title),
      // One entry, which lays the bar's actions out in the room the bar
      // really has: the rail or the sidebar beside it takes part of the
      // window's width.
      actions: [_BarActions(title: title)],
    );
  }
}

/// The bar's actions: the search, a batch autofill's indicator, statistics
/// and preferences, in that order.
///
/// Laid out in the room the bar offers them rather than by the window's tier
/// alone: from a tablet's width the rail or the sidebar sits beside the bar,
/// so the bar is narrower than the window. The title keeps [titleRoom], or its
/// own width at the headline size where that is more; the search field gives
/// up what the others need, down to [minSearchWidth] (less what a title wider
/// than [titleRoom] lacks, and what a badge's label reaches past its button);
/// and the indicator is its sentence only where its
/// tier gives it one and the sentence, at its widest for the batch, leaves the
/// field at least [compactSearchWidth].
class _BarActions extends ConsumerWidget {
  const _BarActions({required this.title});

  /// The bar's title, whose room the actions leave.
  final String title;

  /// The least the title is left: the room it has in Portuguese at the
  /// headline size, and the toolbar's spacing either side of it.
  static const double titleRoom = 144 + _titleSpacing * 2;

  /// The toolbar's spacing either side of its title, which the shell sets.
  static const double _titleSpacing = BifrostSpace.s12;

  /// The largest text scale an app bar draws its title at (Material's).
  static const double _titleMaxScale = 1.34;

  /// The search field's width in a compact window, and where a medium one
  /// gives the indicator its sentence.
  static const double compactSearchWidth = 272;

  /// The search field's width from the medium tier up, room allowing.
  static const double searchWidth = 320;

  /// The narrowest the search field gets, still wide enough to read what was
  /// typed into it, wherever the title fits [titleRoom] and no badge's label
  /// reaches past its button.
  static const double minSearchWidth = 160;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final breakpoint = Breakpoint.from(context);
    // Watched here rather than inside the builder below, which only reads
    // what this build captured: the actions follow a batch that starts or
    // ends through this widget's own rebuild.
    final batch = ref.watch(batchAutofillControllerProvider);
    final stats = IconButton(
      tooltip: l10n.statsOpen,
      icon: const Icon(Icons.insights_outlined),
      onPressed: () => unawaited(MusicStatsScreen.show(context)),
    );
    final preferences = IconButton(
      tooltip: l10n.settingsTitle,
      icon: const Icon(Icons.settings_outlined),
      onPressed: () => unawaited(PreferencesDialog.show(context)),
    );

    // Flexible, so that the bar's row tells the actions how wide it is.
    return Flexible(
      child: breakpoint.usesBottomNavigation
          // A field that takes the bar over: a search box squeezed into a
          // phone's app bar beside a title is a box too small to read what
          // was typed into it.
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _PhoneSearchButton(),
                // A batch autofill outlives its screen: this is the way back
                // to it for as long as it runs or waits for the owner.
                const BatchAutofillIndicator(),
                stats,
                preferences,
              ],
            )
          : LayoutBuilder(
              builder: (context, room) {
                final whole = _titleWidth(context);
                final available = room.maxWidth - max(titleRoom, whole);
                // The two icon buttons, each a whole target wide.
                const buttons = BifrostSizes.minTarget * 2;
                var sentence = false;
                var indicator = 0.0;
                if (batch.showsIndicator) {
                  if (breakpoint
                      case Breakpoint.medium || Breakpoint.expanded) {
                    final width = BatchAutofillIndicator.sentenceWidth(
                      context,
                      batch,
                    );
                    sentence =
                        available - buttons - width >= compactSearchWidth;
                    indicator = width;
                  }
                  // The badge's whole target, and room after it for all its
                  // label reaches past it.
                  if (!sentence) {
                    indicator =
                        BifrostSizes.minTarget +
                        BatchAutofillIndicator.badgeOverhang(context, batch);
                  }
                }
                // The field gives up its floor by what a title wider than
                // [titleRoom] still lacks, so that no title is cut while the
                // field has room to give, and by what a badge's label reaches
                // past its button, so that the label is drawn over neither
                // neighbour; wherever the title fits that room and there is
                // no such label, the floor holds.
                final floor = max(
                  0.0,
                  minSearchWidth -
                      max(0.0, whole - titleRoom) -
                      (sentence || !batch.showsIndicator
                          ? 0.0
                          : indicator - BifrostSizes.minTarget),
                );
                final field = (available - buttons - indicator).clamp(
                  floor,
                  breakpoint == Breakpoint.compact
                      ? compactSearchWidth
                      : searchWidth,
                );

                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: field, child: const _SearchField()),
                    // A batch autofill outlives its screen: this is the way
                    // back to it for as long as it runs or waits for the
                    // owner.
                    BatchAutofillIndicator(showsSentence: sentence),
                    stats,
                    preferences,
                  ],
                );
              },
            ),
    );
  }

  /// The room the title needs whole: its own width at the headline size (the
  /// smallest the bar steps it down to) and the toolbar's spacing either side
  /// of it. Where that is more than [titleRoom], the title keeps it, and the
  /// search field gives way first.
  double _titleWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: title,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context)
          .clamp(maxScaleFactor: _titleMaxScale),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();

    return width + _titleSpacing * 2;
  }
}

/// The search field.
class _SearchField extends ConsumerStatefulWidget {
  const _SearchField({this.autofocus = false});

  final bool autofocus;

  @override
  ConsumerState<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends ConsumerState<_SearchField> {
  late final TextEditingController _text = TextEditingController(
    text: ref.read(searchTermProvider),
  );

  @override
  void initState() {
    super.initState();
    // Only to bring the clear button in and out; the results themselves come
    // from the provider. Watching the controller rather than the keystrokes
    // means it follows a term cleared from anywhere too.
    _text.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _text
      ..removeListener(_onTextChanged)
      ..dispose();
    super.dispose();
  }

  void _onTextChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    // The field follows the term, not only the other way about. The back
    // gesture clears a search from outside this widget, and a box still
    // showing what it was cleared of is a box that disagrees with the listing
    // under it about whether anything is being searched for.
    ref.listen(searchTermProvider, (_, term) {
      if (_text.text == term) return;

      _text.value = TextEditingValue(
        text: term,
        selection: TextSelection.collapsed(offset: term.length),
      );
    });

    return TextField(
      controller: _text,
      autofocus: widget.autofocus,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: l10n.searchHint,
        isDense: true,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _text.text.isEmpty
            ? null
            : IconButton(
                tooltip: l10n.searchClear,
                icon: const Icon(Icons.close),
                onPressed: () {
                  _text.clear();
                  ref.read(searchTermProvider.notifier).clear();
                },
              ),
      ),
      onChanged: ref.read(searchTermProvider.notifier).type,
    );
  }
}

/// Search on a phone: a button that opens a sheet with the field in it.
class _PhoneSearchButton extends ConsumerWidget {
  const _PhoneSearchButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final searching = isSearchable(ref.watch(searchTermProvider));

    return IconButton(
      tooltip: l10n.searchHint,
      // Filled once a term is active, so an owner who left the sheet with
      // something typed can see why their library is showing results.
      icon: Icon(searching ? Icons.search_off : Icons.search),
      onPressed: () {
        if (searching) {
          ref.read(searchTermProvider.notifier).clear();

          return;
        }

        unawaited(
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (context) => Padding(
              padding: EdgeInsets.only(
                left: BifrostSpace.s16,
                right: BifrostSpace.s16,
                top: BifrostSpace.s16,
                // Above the keyboard, which is most of a phone's screen while
                // this is open.
                bottom:
                    MediaQuery.viewInsetsOf(context).bottom + BifrostSpace.s16,
              ),
              child: const _SearchField(autofocus: true),
            ),
          ),
        );
      },
    );
  }
}

/// The content area.
class _Content extends ConsumerWidget {
  const _Content({required this.destination});

  final ShellDestination destination;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The search is across the whole library, so it belongs to the shell
    // rather than to any one area — and while a term is present, the results
    // are what the content area shows.
    final searching = isSearchable(ref.watch(searchTermProvider));

    // On the page inset at the sides, where the bar's title starts. Under
    // the bar by 16, not by the inset: the display toolbar is already 96
    // high, and its 40 again at 1440 left a hole between the title and the
    // page's first control. Not above the panel's bottom edge, which a list
    // runs to (each keeps its own end padding, `pageEndPadding`, so its last
    // row clears it).
    final inset = context.bifrostPageInset;

    return Padding(
      padding: EdgeInsets.fromLTRB(inset, BifrostSpace.s16, inset, 0),
      child: switch (destination) {
        // An empty term is not a search, and the library is already what an
        // absent search shows. The folders area is exempt: it lists folders,
        // not tracks, and a term left over from the music area must not
        // replace it with matching files.
        _ when searching && destination != ShellDestination.folders =>
          const SearchResultsView(),
        ShellDestination.music => const MusicLibraryView(),
        ShellDestination.genres => const GenresView(),
        ShellDestination.playlists => const PlaylistsView(),
        ShellDestination.queue => const QueueView(),
        ShellDestination.folders => const LibraryFoldersView(),
      },
    );
  }
}

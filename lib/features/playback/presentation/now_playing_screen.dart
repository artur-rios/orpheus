import 'dart:async';
import 'dart:math' as math;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/breakpoints.dart';
import '../../lyrics/presentation/lyrics_view.dart';
import '../domain/media_player.dart';
import '../domain/playback_queue.dart';
import 'album_art.dart';
import 'music_display_name.dart';
import 'sound_bars.dart';

/// The full player.
///
/// There is no drawn hardware on this screen and there never was going to be.
/// What an owner is listening to is a track: it has a name, it has a sleeve,
/// and it is making a sound right now. So that is the screen — the record's own
/// picture as large as the window allows, what is playing named underneath it,
/// and the bars, which move while the music does and settle when it stops.
class NowPlayingScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const NowPlayingScreen({super.key});

  /// The largest the sleeve is ever drawn, and the smallest.
  ///
  /// Bounded at the top because a cover blown up to fill a wide window is a
  /// low-resolution picture stretched past what it holds; bounded at the
  /// bottom because below this it stops being the thing the screen is about.
  static const double coverMaximum = 420;

  /// See [coverMaximum].
  static const double coverMinimum = 120;

  /// Whether a [NowPlayingScreen] is currently on screen.
  ///
  /// What [show] checks before pushing another one: the shell's own auto-open
  /// and the playback bar's button are two independent paths to the same
  /// route, and either could otherwise stack a second copy on top of a first
  /// that is already open.
  ///
  /// Raised by [show] and lowered by the screen's own `dispose`, rather than
  /// by whatever happens to the future the push returns. A route can go away
  /// without that future ever completing — the navigator holding it is torn
  /// down, which is every widget test that ends with the player open — and
  /// clearing the flag there left it raised for the rest of the process, so
  /// the player could never be opened again.
  static bool _open = false;

  /// Pushes the full-window player over [context], unless one is already open.
  static Future<void> show(BuildContext context) {
    if (_open) return Future<void>.value();

    _open = true;

    return Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (context) => const NowPlayingScreen()),
    );
  }

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen> {
  @override
  void dispose() {
    NowPlayingScreen._open = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(audioPlaybackControllerProvider);
    final controller = ref.read(audioPlaybackControllerProvider.notifier);
    final current = state.current;
    final entry = current == null ? null : musicEntryForFile(ref, current);
    final showLyrics = ref.watch(lyricsVisibilityProvider);

    final colours = BifrostColors.of(context);

    // A page of its own, pushed over the shell: the window's background and
    // its own bar, with no panel. The bar's glyphs sit on the page inset as
    // Bifrost puts a page's, in the standard form at every width: the
    // display form's taller toolbar would take its room from the sleeve and
    // push the volume off a desktop window, and the queue's name set larger
    // than the track's would outrank what is playing.
    return Scaffold(
      backgroundColor: colours.background,
      appBar: bifrostPageBar(
        context,
        AppBar(
          toolbarHeight: kToolbarHeight,
          titleTextStyle: theme.appBarTheme.titleTextStyle,
          // The player is a place the owner came *to*, so the way out of it
          // is the ordinary one — a down chevron, pointing back at the bar it
          // rose from, rather than a cross that reads as closing what is
          // playing.
          leading: IconButton(
            tooltip: l10n.audioClosePlayer,
            icon: const Icon(Icons.keyboard_arrow_down),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(queueLabelOf(state.queue, l10n) ?? l10n.appTitle),
          actions: const [_LyricsButton(), _RepeatButton()],
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            // The most the sleeve is: bounded both ways, so a tall narrow
            // window does not print a postage stamp and a wide one does not
            // blow a 300-pixel picture up to fill it.
            final largest = math
                .min(
                  viewport.maxWidth - BifrostSpace.s24 * 2,
                  viewport.maxHeight * 0.42,
                )
                .clamp(
                  NowPlayingScreen.coverMinimum,
                  NowPlayingScreen.coverMaximum,
                )
                .toDouble();

            return SingleChildScrollView(
              padding: const EdgeInsets.all(BifrostSpace.s24),
              child: _SleeveAbove(
                room: viewport.maxHeight - BifrostSpace.s24 * 2,
                largest: largest,
                smallest: NowPlayingScreen.coverMinimum,
                gap: BifrostSpace.s24,
                // The sleeve, or the words in its place. They are the same
                // region of the screen because they want the same room: the
                // widest, tallest thing the window has left.
                sleeve: LayoutBuilder(
                  builder: (context, slot) => showLyrics && current != null
                      ? ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: LyricsPanel(
                            trackPath: current.path,
                            height: slot.maxHeight,
                          ),
                        )
                      : RaisedAlbumArt(
                          coverId: entry?.metadata.coverId,
                          side: slot.maxHeight,
                        ),
                ),
                rest: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The words hold the room they take at their most, two
                    // lines of title, the artist's line and the record's,
                    // whether or not a track has them all: the sleeve is what
                    // is left, so it keeps one size from track to track in a
                    // window, and nothing below it moves. They sit centred
                    // in that room. Every line of them, reserved or drawn, is
                    // its style's own line ([_lineOf]): a title drawn from a
                    // fallback font (CJK, an emoji) would otherwise take that
                    // font's taller line and the sleeve's room with it.
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Visibility(
                          visible: false,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                ' \n ',
                                style: theme.textTheme.headlineSmall,
                                strutStyle: _lineOf(
                                  theme.textTheme.headlineSmall,
                                ),
                                maxLines: 2,
                              ),
                              const SizedBox(height: BifrostSpace.s4),
                              Text(
                                ' ',
                                style: theme.textTheme.titleMedium,
                                strutStyle: _lineOf(
                                  theme.textTheme.titleMedium,
                                ),
                              ),
                              const SizedBox(height: BifrostSpace.s4),
                              Text(
                                ' ',
                                style: theme.textTheme.bodyMedium,
                                strutStyle: _lineOf(theme.textTheme.bodyMedium),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              // Never the file name: the metadata title, the
                              // same one the bar and the browsing area agree a
                              // track is called.
                              current == null
                                  ? l10n.playbackNothingPlaying
                                  : musicTitleForFile(ref, current, l10n),
                              style: theme.textTheme.headlineSmall,
                              strutStyle: _lineOf(
                                theme.textTheme.headlineSmall,
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (current != null) ...[
                              const SizedBox(height: BifrostSpace.s4),
                              Text(
                                // The record's artist rather than the track's
                                // performer: it is whose record this is, which
                                // is what the browsing area files it under.
                                musicAlbumArtistForFile(ref, current, l10n),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: colours.muted,
                                ),
                                strutStyle: _lineOf(
                                  theme.textTheme.titleMedium,
                                ),
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: BifrostSpace.s4),
                              Text(
                                musicAlbumForFile(ref, current, l10n),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colours.muted,
                                ),
                                strutStyle: _lineOf(theme.textTheme.bodyMedium),
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: BifrostSpace.s24),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: Semantics(
                        label: l10n.audioSoundBarsLabel,
                        child: SoundBars(
                          isPlaying: state.isPlaying,
                          position: state.status.position,
                          height: viewport.maxHeight < 620 ? 72 : 120,
                          energy: current == null
                              ? null
                              : ref.watch(trackEnergyProvider(current.path)),
                        ),
                      ),
                    ),
                    const SizedBox(height: BifrostSpace.s16),

                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: _Progress(status: state.status),
                    ),
                    const SizedBox(height: BifrostSpace.s16),

                    // Stop, back, play, forward — the order every machine with
                    // these four keys prints them in.
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: l10n.audioStop,
                          iconSize: 36,
                          icon: const Icon(Icons.stop),
                          onPressed: current == null
                              ? null
                              : () => unawaited(controller.stop()),
                        ),
                        const SizedBox(width: BifrostSpace.s8),
                        IconButton(
                          tooltip: l10n.audioPrevious,
                          iconSize: 40,
                          icon: const Icon(Icons.skip_previous),
                          onPressed: current == null
                              ? null
                              : () => unawaited(controller.previous()),
                        ),
                        const SizedBox(width: BifrostSpace.s8),
                        IconButton(
                          tooltip: state.isPlaying
                              ? l10n.audioPause
                              : l10n.audioPlay,
                          iconSize: 72,
                          icon: Icon(
                            state.isPlaying
                                ? Icons.pause_circle
                                : Icons.play_circle,
                          ),
                          onPressed: current == null
                              ? null
                              : () => unawaited(controller.togglePlaying()),
                        ),
                        const SizedBox(width: BifrostSpace.s8),
                        IconButton(
                          tooltip: l10n.audioNext,
                          iconSize: 40,
                          icon: const Icon(Icons.skip_next),
                          onPressed:
                              state.canAdvance(
                                continuation: ref.watch(
                                  preferencesControllerProvider.select(
                                    (preferences) => preferences.continuation,
                                  ),
                                ),
                              )
                              ? () => unawaited(controller.next())
                              : null,
                        ),
                      ],
                    ),

                    // The volume lives here and not in the bar: on a phone the
                    // hardware keys are the volume, and on a desktop this is
                    // the screen an owner is on when they reach for it.
                    if (Breakpoint.from(context) != Breakpoint.phone) ...[
                      const SizedBox(height: BifrostSpace.s8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 320),
                        child: const _Volume(),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Every line of text in [style] exactly [style]'s line high, whatever font
/// draws its glyphs.
StrutStyle _lineOf(TextStyle? style) => StrutStyle.fromTextStyle(
  style ?? const TextStyle(),
  forceStrutHeight: true,
);

/// The sleeve over the rest of the player, the sleeve taking the height the
/// rest leaves.
///
/// The rest (the words, the bars, the seek bar, the transport and the
/// volume) is laid out first, at its own height; the sleeve takes what is
/// left of [room] after it and the [gap], never more than [largest] and
/// never less than [smallest]. Where even [smallest] does not fit, the two
/// are taller than [room] and the page scrolls. Both are centred across, and
/// the pair is centred down [room] when it is shorter.
///
/// The sleeve's slot is given its side as its height (a [LayoutBuilder]
/// there reads it).
class _SleeveAbove extends MultiChildRenderObjectWidget {
  _SleeveAbove({
    required this.room,
    required this.largest,
    required this.smallest,
    required this.gap,
    required Widget sleeve,
    required Widget rest,
  }) : super(children: [sleeve, rest]);

  final double room;
  final double largest;
  final double smallest;
  final double gap;

  @override
  _RenderSleeveAbove createRenderObject(BuildContext context) =>
      _RenderSleeveAbove(room, largest, smallest, gap);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSleeveAbove renderObject,
  ) {
    renderObject
      ..room = room
      ..largest = largest
      ..smallest = smallest
      ..gap = gap;
  }
}

class _SleeveAboveData extends ContainerBoxParentData<RenderBox> {}

class _RenderSleeveAbove extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SleeveAboveData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SleeveAboveData> {
  _RenderSleeveAbove(this._room, this._largest, this._smallest, this._gap);

  double get room => _room;
  double _room;
  set room(double value) {
    if (value == _room) return;
    _room = value;
    markNeedsLayout();
  }

  double get largest => _largest;
  double _largest;
  set largest(double value) {
    if (value == _largest) return;
    _largest = value;
    markNeedsLayout();
  }

  double get smallest => _smallest;
  double _smallest;
  set smallest(double value) {
    if (value == _smallest) return;
    _smallest = value;
    markNeedsLayout();
  }

  double get gap => _gap;
  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SleeveAboveData) {
      child.parentData = _SleeveAboveData();
    }
  }

  @override
  void performLayout() {
    final sleeve = firstChild!;
    final rest = childAfter(sleeve)!;
    final width = constraints.maxWidth;

    rest.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    final left = room - gap - rest.size.height;
    final side = math.max(smallest, math.min(largest, left));
    sleeve.layout(
      BoxConstraints(maxWidth: width, maxHeight: side),
      parentUsesSize: true,
    );

    final total = sleeve.size.height + gap + rest.size.height;
    size = constraints.constrain(Size(width, math.max(room, total)));
    final top = (size.height - total) / 2;
    (sleeve.parentData! as _SleeveAboveData).offset = Offset(
      (width - sleeve.size.width) / 2,
      top,
    );
    (rest.parentData! as _SleeveAboveData).offset = Offset(
      (width - rest.size.width) / 2,
      top + sleeve.size.height + gap,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// What happens when the queue runs out.
class _RepeatButton extends ConsumerWidget {
  const _RepeatButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mode = ref.watch(audioPlaybackControllerProvider).repeat;

    // Off is drawn, not hidden: a control that vanished when it was doing
    // nothing would be one the owner could not find to turn on.
    return _Toggle(
      on: mode != QueueRepeat.off,
      // The tooltip names the state, so it is what a screen reader hears.
      tooltip: switch (mode) {
        QueueRepeat.off => l10n.audioRepeatOff,
        QueueRepeat.all => l10n.audioRepeatAll,
        QueueRepeat.one => l10n.audioRepeatOne,
      },
      icon: mode == QueueRepeat.one ? Icons.repeat_one : Icons.repeat,
      onPressed: () => unawaited(
        ref.read(audioPlaybackControllerProvider.notifier).cycleRepeat(),
      ),
    );
  }
}

/// The sleeve, or the words.
///
/// Always enabled, and always the same button, whether or not the track has
/// words on this machine: a control that disabled itself for most of a library
/// would be one an owner never learned was there, and the panel behind it is
/// what explains where words come from.
class _LyricsButton extends ConsumerWidget {
  const _LyricsButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final showing = ref.watch(lyricsVisibilityProvider);

    return _Toggle(
      on: showing,
      tooltip: showing ? l10n.lyricsHide : l10n.lyricsShow,
      // The filled glyph while the words are showing, the outline while not.
      icon: showing ? Icons.lyrics : Icons.lyrics_outlined,
      onPressed: ref.read(lyricsVisibilityProvider.notifier).toggle,
    );
  }
}

/// One of the bar's two toggles, told by more than its colour.
///
/// On, its glyph is the accent on the accent's tint, the tone Bifrost's
/// theme gives a selected segment; off, it is muted with nothing behind
/// it. The tone is what tells repeating the queue from not repeating, whose
/// glyph is the same.
class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.on,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final bool on;
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colours = BifrostColors.of(context);

    return Ink(
      decoration: ShapeDecoration(
        color: on ? colours.accentTint : null,
        shape: const CircleBorder(),
      ),
      child: IconButton(
        tooltip: tooltip,
        color: on ? colours.accent : colours.muted,
        icon: Icon(icon),
        onPressed: onPressed,
      ),
    );
  }
}

/// How loud playback is.
class _Volume extends ConsumerWidget {
  const _Volume();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final volume = ref.watch(preferencesControllerProvider).volume;

    return Row(
      children: [
        Icon(
          volume == 0 ? Icons.volume_off_outlined : Icons.volume_up_outlined,
          semanticLabel: l10n.audioVolume,
        ),
        Expanded(
          child: Slider(
            value: volume,
            onChanged: (next) => unawaited(
              ref.read(preferencesControllerProvider.notifier).setVolume(next),
            ),
          ),
        ),
      ],
    );
  }
}

/// Where the track has got to, and how to move it.
///
/// A slider rather than a plain bar: an owner watching a player expects the
/// line under it to be the thing they drag.
class _Progress extends ConsumerStatefulWidget {
  const _Progress({required this.status});

  final PlaybackStatus status;

  @override
  ConsumerState<_Progress> createState() => _ProgressState();
}

class _ProgressState extends ConsumerState<_Progress> {
  /// Where the owner has dragged to, while they are dragging.
  ///
  /// The engine keeps reporting the position it is actually at for as long as
  /// a drag lasts, and a slider that took its value from that would spring
  /// back under the thumb on every report. This is the thumb's own position
  /// until the drag ends, and `null` at every other time.
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final duration = widget.status.duration;
    final elapsed = widget.status.position;

    final fraction = duration == null || duration == Duration.zero
        ? null
        : (elapsed.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
    final value = _dragging ?? fraction;

    final label = theme.textTheme.bodySmall?.copyWith(
      color: BifrostColors.of(context).muted,
    );

    return Column(
      children: [
        // The theme's slider, as the volume's is.
        Slider(
          value: value ?? 0,
          // A track whose length the engine has not worked out yet cannot be
          // seeked into: there is nothing to be a fraction of.
          onChanged: duration == null
              ? null
              : (next) => setState(() => _dragging = next),
          onChangeEnd: duration == null
              ? null
              : (next) {
                  setState(() => _dragging = null);
                  unawaited(
                    ref
                        .read(audioPlaybackControllerProvider.notifier)
                        .seekTo(duration * next),
                  );
                },
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              formatPlaybackPosition(
                // What the thumb says while it is being dragged, so the time
                // under it is the time it would seek to rather than the time
                // playback has reached behind it.
                _dragging == null || duration == null
                    ? elapsed
                    : duration * _dragging!,
              ),
              style: label,
            ),
            if (duration != null)
              Text(formatPlaybackPosition(duration), style: label),
          ],
        ),
      ],
    );
  }
}

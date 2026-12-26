import 'dart:async';
import 'dart:math';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/app.dart';
import 'package:orpheus/core/di/providers.dart';
import 'package:orpheus/core/settings/in_memory_settings_store.dart';
import 'package:orpheus/core/theme/app_theme.dart';
import 'package:orpheus/features/playback/domain/media_player.dart';
import 'package:orpheus/features/playback/domain/playback_queue.dart';
import 'package:orpheus/features/playback/presentation/album_art.dart';
import 'package:orpheus/features/playback/presentation/now_playing_screen.dart';
import 'package:orpheus/features/playback/presentation/sound_bars.dart';
import 'package:orpheus/features/shell/presentation/shell_screen.dart';

import '../../../support/entries.dart';
import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The full player.
void main() {
  final library = [
    entry(
      id: '1',
      title: 'Airbag',
      artist: 'Radiohead',
      album: 'OK Computer',
      track: 1,
    ),
    entry(
      id: '2',
      title: 'Karma Police',
      artist: 'Radiohead',
      album: 'OK Computer',
      track: 2,
    ),
  ];

  Future<Harness> playing(WidgetTester tester) async {
    final harness = Harness(library: library);
    await harness.library();
    await harness
        .read(audioPlaybackControllerProvider.notifier)
        .playAlbum(library.first.file);
    await tester.pumpHarness(harness, const NowPlayingScreen());

    return harness;
  }

  testWidgets(
    'GivenARecordIsPlaying_WhenThePlayerIsOpened_ThenTheTrackItsArtistAndItsRecordAreNamed',
    (tester) async {
      await playing(tester);

      expect(find.text('Airbag'), findsOneWidget);
      expect(find.text('Radiohead'), findsOneWidget);
      expect(find.text('OK Computer'), findsWidgets);
    },
  );

  testWidgets(
    'GivenNothingIsPlaying_WhenThePlayerIsOpened_ThenItSaysSoRatherThanShowingAnEmptyFrame',
    (tester) async {
      final harness = Harness(library: library);

      await tester.pumpHarness(harness, const NowPlayingScreen());

      expect(find.text('Nothing is playing'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenARecordIsPlaying_WhenThePlayerIsOpened_ThenTheBarsAreThere',
    (tester) async {
      await playing(tester);

      expect(find.byType(SoundBars), findsOneWidget);
    },
  );

  testWidgets(
    'GivenATrackIsPlaying_WhenTheOwnerPressesPause_ThenTheEngineIsPaused',
    (tester) async {
      final harness = await playing(tester);
      harness.player.report(const PlaybackStatus(isPlaying: true));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.pause_circle));
      await tester.pumpAndSettle();

      expect(harness.player.pauses, 1);
    },
  );

  testWidgets(
    'GivenAQueueWithATrackAfterThisOne_WhenTheOwnerPressesNext_ThenItOpens',
    (tester) async {
      final harness = await playing(tester);

      await tester.tap(find.byIcon(Icons.skip_next));
      await tester.pumpAndSettle();

      expect(harness.player.opened.last, library[1].file.path);
    },
  );

  testWidgets(
    'GivenTheEngineKnowsHowLongTheTrackIs_WhenThePlayerIsOpened_ThenBothTimesAreShown',
    (tester) async {
      final harness = await playing(tester);

      harness.player.report(
        const PlaybackStatus(
          isPlaying: true,
          position: Duration(minutes: 1, seconds: 5),
          duration: Duration(minutes: 4, seconds: 44),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('01:05'), findsOneWidget);
      expect(find.text('04:44'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenTheEngineHasNotWorkedOutTheLength_WhenThePlayerIsOpened_ThenThereIsNothingToSeekInto',
    (tester) async {
      // A track with no duration has nothing to be a fraction of.
      await playing(tester);

      final slider = tester.widget<Slider>(find.byType(Slider).first);
      expect(slider.onChanged, isNull);
    },
  );

  testWidgets(
    'GivenRepeatIsOff_WhenTheOwnerPressesTheRepeatButton_ThenTheQueueRepeats',
    (tester) async {
      final harness = await playing(tester);

      await tester.tap(find.byIcon(Icons.repeat));
      await tester.pumpAndSettle();

      expect(
        harness.read(audioPlaybackControllerProvider).repeat,
        QueueRepeat.all,
      );
    },
  );

  testWidgets(
    'GivenRepeatOrTheWords_WhenTurnedOn_ThenTheirButtonSitsOnTheAccentsTint',
    (tester) async {
      await playing(tester);
      final colours = AppTheme.light.extension<BifrostColors>()!;

      /// The tone behind the button whose glyph is [icon], and the glyph's
      /// colour.
      (Color?, Color?) drawn(IconData icon) {
        final glyph = find.byIcon(icon);
        final ink = tester.widget<Ink>(
          find.ancestor(of: glyph, matching: find.byType(Ink)).first,
        );
        final tone = (ink.decoration! as ShapeDecoration).color;
        final button = tester.widget<IconButton>(
          find.ancestor(of: glyph, matching: find.byType(IconButton)).first,
        );

        return (tone, button.color);
      }

      // Off: muted, nothing behind. Repeating the queue keeps the same
      // glyph, so the tone is what tells it from off.
      expect(drawn(Icons.repeat), (null, colours.muted));
      expect(drawn(Icons.lyrics_outlined), (null, colours.muted));

      await tester.tap(find.byIcon(Icons.repeat));
      await tester.tap(find.byIcon(Icons.lyrics_outlined));
      await tester.pumpAndSettle();

      expect(drawn(Icons.repeat), (colours.accentTint, colours.accent));
      expect(drawn(Icons.lyrics), (colours.accentTint, colours.accent));

      // Repeating this track: its own glyph, on the same tint.
      await tester.tap(find.byIcon(Icons.repeat));
      await tester.pumpAndSettle();

      expect(drawn(Icons.repeat_one), (colours.accentTint, colours.accent));
    },
  );

  testWidgets(
    'GivenAPhoneSizedWindow_WhenThePlayerIsOpened_ThenTheVolumeSliderIsLeftToTheHardwareKeys',
    (tester) async {
      final harness = Harness(library: library);
      await harness.library();
      await harness
          .read(audioPlaybackControllerProvider.notifier)
          .playAlbum(library.first.file);

      await tester.pumpHarness(
        harness,
        const NowPlayingScreen(),
        window: phoneWindow,
      );

      // One slider — the progress bar — and no second one for the volume.
      expect(find.byType(Slider), findsOneWidget);
    },
  );

  testWidgets(
    'GivenThePlayer_WhenItIsDrawn_ThenItsSlidersTakeTheThemesLook',
    (tester) async {
      await playing(tester);

      // The seek bar and the volume, both drawn as the theme draws a slider:
      // no slider theme of the page's own above them.
      expect(find.byType(Slider), findsNWidgets(2));
      expect(
        find.descendant(
          of: find.byType(NowPlayingScreen),
          matching: find.byType(SliderTheme),
        ),
        findsNothing,
      );
      for (final slider in find.byType(Slider).evaluate()) {
        expect(SliderTheme.of(slider), AppTheme.light.sliderTheme);
      }
    },
  );

  testWidgets(
    'GivenADesktopWindow_WhenThePlayerIsDrawn_ThenItsBarIsTheStandardOneOnThePageInset',
    (tester) async {
      await playing(tester);

      // The standard bar's height, not the display form's, so the room goes
      // to the sleeve; its glyphs on the page inset as a page's are.
      final bar = find.byType(AppBar);
      expect(tester.getSize(bar).height, kToolbarHeight);
      final inset = bifrostPageInset(
        bifrostWindowClassFor(desktopWindow.width),
      );
      expect(
        tester.getRect(find.byIcon(Icons.keyboard_arrow_down)).left,
        inset,
      );
      expect(
        desktopWindow.width - tester.getRect(find.byIcon(Icons.repeat)).right,
        inset,
      );
    },
  );

  testWidgets(
    'GivenThePlayerInDark_WhenOpenedOverALightSystem_ThenItsPageIsDark',
    (tester) async {
      final harness = Harness(
        library: library,
        settings: InMemorySettingsStore(themeMode: ThemeMode.dark),
      );
      await harness.library();
      // Before the first frame, so the shell does not open the player for
      // it: the test opens it as the bar's button does.
      await harness
          .read(audioPlaybackControllerProvider.notifier)
          .playAlbum(library.first.file);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      // The bars stand still, so the page settles.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.view.physicalSize = desktopWindow;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const OrpheusApp(),
        ),
      );
      await tester.pumpAndSettle();

      unawaited(
        NowPlayingScreen.show(tester.element(find.byType(ShellScreen))),
      );
      await tester.pumpAndSettle();

      final dark = AppTheme.dark.extension<BifrostColors>()!;
      final page = find.byType(NowPlayingScreen);
      // The page's own tone and its bar's: the window's background, dark.
      Color toneOf(Finder widget) => tester
          .widget<Material>(
            find.descendant(of: widget, matching: find.byType(Material)).first,
          )
          .color!;
      expect(
        toneOf(find.descendant(of: page, matching: find.byType(Scaffold))),
        dark.background,
      );
      expect(
        toneOf(find.descendant(of: page, matching: find.byType(AppBar))),
        dark.background,
      );
      // And what is written on it is in the dark theme's text colour.
      expect(
        tester
            .renderObject<RenderParagraph>(
              find.descendant(of: page, matching: find.text('Airbag')),
            )
            .text
            .style
            ?.color,
        dark.text,
      );
    },
  );

  testWidgets(
    'GivenASmallPhoneWithLargeText_WhenThePlayerIsOpen_ThenNothingOverflowsAndTheTransportIsReachedByScrolling',
    (tester) async {
      final harness = Harness(library: library);
      await harness.library();
      await harness
          .read(audioPlaybackControllerProvider.notifier)
          .playAlbum(library.first.file);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpHarness(
        harness,
        const NowPlayingScreen(),
        window: const Size(360, 640),
      );

      expect(tester.takeException(), isNull);

      final next = find.byTooltip('Next track');
      await tester.scrollUntilVisible(
        next,
        64,
        scrollable: find
            .descendant(
              of: find.byType(NowPlayingScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final toggle = harness.read(audioPlaybackControllerProvider).isPlaying
          ? 'Pause'
          : 'Play';
      for (final tooltip in ['Stop', 'Previous track', toggle, 'Next track']) {
        final button = find.byTooltip(tooltip);
        expect(button, findsOneWidget, reason: tooltip);
        final box = tester.getRect(button);
        expect(box.top, greaterThanOrEqualTo(0), reason: tooltip);
        expect(box.bottom, lessThanOrEqualTo(640), reason: tooltip);
      }
      await tester.tap(next);
      await tester.pumpAndSettle();

      expect(harness.player.opened.last, library[1].file.path);
    },
  );

  /// The player over a record that is playing, [window] large, with the
  /// engine reporting a length so the seek bar is the one an owner sees.
  Future<Harness> playingIn(WidgetTester tester, Size window) async {
    final harness = Harness(library: library);
    await harness.library();
    await harness
        .read(audioPlaybackControllerProvider.notifier)
        .playAlbum(library.first.file);
    await tester.pumpHarness(harness, const NowPlayingScreen(), window: window);
    harness.player.report(
      const PlaybackStatus(
        isPlaying: true,
        position: Duration(minutes: 1),
        duration: Duration(minutes: 4),
      ),
    );
    await tester.pumpAndSettle();

    return harness;
  }

  for (final (name, window) in const [
    ('APhoneAt360By760', Size(360, 760)),
    ('TheDesktopsDefaultWindow', Size(1280, 820)),
    ('ADesktopAt1440By900', Size(1440, 900)),
  ]) {
    testWidgets(
      'Given${name}_WhenThePlayerIsOpen_ThenTheTransportAndTheVolumeAreWholeInTheWindow',
      (tester) async {
        await playingIn(tester, window);

        final inside = Offset.zero & window;
        final controls = [
          find.byTooltip('Stop'),
          find.byTooltip('Previous track'),
          find.byTooltip('Pause'),
          find.byTooltip('Next track'),
          // The volume, where there is one: not on a phone.
          if (window.width >= 600) find.byType(Slider).last,
        ];
        for (final control in controls) {
          expect(control, findsOneWidget, reason: '$control');
          final box = tester.getRect(control);
          expect(
            inside.intersect(box),
            box,
            reason: '$control at $box, in $inside',
          );
        }
        expect(
          tester.getSize(find.byType(RaisedAlbumArt)).height,
          greaterThanOrEqualTo(NowPlayingScreen.coverMinimum),
        );
      },
    );
  }

  // Each window lands on one branch of the rule: its largest side, the
  // window's height (0.42 of the body under the bar) and its width (less the
  // page's padding either side). The side each comes to is written out, so a
  // window that slid onto another branch would say so.
  for (final (window, side) in const [
    (Size(1280, 1400), NowPlayingScreen.coverMaximum),
    (Size(480, 1060), NowPlayingScreen.coverMaximum),
    // A phone's width, with no volume under the transport: about 64 px to
    // spare under the rule in the test font (the sleeve's top is 32 below
    // the least it could be).
    (Size(560, 1050), (1050 - kToolbarHeight) * 0.42),
    (Size(400, 1000), 400.0 - 48),
  ]) {
    testWidgets(
      'GivenAWindowWithRoomToSpare_WhenThePlayerIsOpen_ThenTheSleeveIsWhatItWas'
      ' (${window.width.round()} × ${window.height.round()})',
      (tester) async {
        await playingIn(tester, window);

        // The rule the sleeve had: the most it ever is.
        final body = window.height - kToolbarHeight;
        final rule = min(window.width - 48, body * 0.42)
            .clamp(NowPlayingScreen.coverMinimum, NowPlayingScreen.coverMaximum)
            .toDouble();
        expect(rule, side);
        expect(tester.getSize(find.byType(RaisedAlbumArt)).height, rule);
      },
    );
  }

  // A title that takes two lines in any window, after one that takes one.
  const twoLines =
      'The Song Whose Title Runs Long Enough To Take Two Lines In Any Window '
      'Of Them';
  final titled = [
    library.first,
    entry(
      id: '3',
      title: twoLines,
      artist: 'Radiohead',
      album: 'OK Computer',
      track: 2,
    ),
  ];

  /// The side the sleeve is drawn at.
  double sleeveOf(WidgetTester tester) =>
      tester.getSize(find.byType(RaisedAlbumArt)).height;

  for (final window in const [Size(360, 760), Size(1280, 820)]) {
    testWidgets(
      'GivenAOneLineAndATwoLineTitle_WhenEachPlaysInTheSameWindow_ThenTheSleeveIsTheSameSize'
      ' (${window.width.round()} × ${window.height.round()})',
      (tester) async {
        final harness = Harness(library: titled);
        await harness.library();
        final controller = harness.read(
          audioPlaybackControllerProvider.notifier,
        );
        await controller.playAlbum(titled.first.file);
        await tester.pumpHarness(
          harness,
          const NowPlayingScreen(),
          window: window,
        );

        final oneLine = tester
            .renderObject<RenderParagraph>(find.text('Airbag'))
            .size
            .height;
        final withOneLine = sleeveOf(tester);

        await controller.next();
        await tester.pumpAndSettle();

        // The second title does take its two lines.
        expect(
          tester.renderObject<RenderParagraph>(find.text(twoLines)).size.height,
          greaterThanOrEqualTo(oneLine * 2),
        );
        expect(sleeveOf(tester), withOneLine);
      },
    );

    testWidgets(
      'GivenNothingPlaying_WhenThePlayerIsOpen_ThenTheSleeveIsTheSizeItIsWhilePlaying'
      ' (${window.width.round()} × ${window.height.round()})',
      (tester) async {
        final harness = Harness(library: library);
        await harness.library();
        await tester.pumpHarness(
          harness,
          const NowPlayingScreen(),
          window: window,
        );
        expect(find.text('Nothing is playing'), findsOneWidget);
        final idle = sleeveOf(tester);

        await harness
            .read(audioPlaybackControllerProvider.notifier)
            .playAlbum(library.first.file);
        await tester.pumpAndSettle();

        expect(find.text('Radiohead'), findsOneWidget);
        expect(sleeveOf(tester), idle);
      },
    );
  }

  testWidgets(
    'GivenATitleInAScriptTheFontLacks_WhenItPlays_ThenTheSleeveIsTheSameSize',
    (tester) async {
      // CJK and an emoji, which a platform draws from fallback fonts whose
      // lines can be taller than the app's.
      const elsewhere = '夜に駆ける 🌙';
      final tracks = [
        library.first,
        entry(
          id: '4',
          title: elsewhere,
          artist: 'Radiohead',
          album: 'OK Computer',
          track: 2,
        ),
      ];
      final harness = Harness(library: tracks);
      await harness.library();
      final controller = harness.read(audioPlaybackControllerProvider.notifier);
      await controller.playAlbum(tracks.first.file);
      await tester.pumpHarness(
        harness,
        const NowPlayingScreen(),
        window: const Size(1280, 820),
      );
      final latin = tester
          .renderObject<RenderParagraph>(find.text('Airbag'))
          .size
          .height;
      final withLatin = sleeveOf(tester);

      await controller.next();
      await tester.pumpAndSettle();

      final title = tester.renderObject<RenderParagraph>(find.text(elsewhere));
      expect(title.size.height, latin);
      expect(sleeveOf(tester), withLatin);
      // What holds it whatever font draws the glyphs: every line of the
      // words is its style's line, the fallback's own taller line ignored.
      // (The words under the sleeve, centred; the bar names the record too.)
      for (final text in [elsewhere, 'Radiohead', 'OK Computer']) {
        final words = find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.data == text &&
              widget.textAlign == TextAlign.center,
        );
        expect(
          tester.renderObject<RenderParagraph>(words).strutStyle?.forceStrutHeight,
          isTrue,
          reason: text,
        );
      }
    },
  );

  testWidgets(
    'GivenThePlayer_WhenTheLyricsAreToggled_ThenNothingBelowMoves',
    (tester) async {
      await playingIn(tester, const Size(1280, 820));
      final next = find.byTooltip('Next track');
      final before = tester.getRect(next);

      await tester.tap(find.byTooltip('Show the lyrics'));
      await tester.pumpAndSettle();
      expect(find.byType(RaisedAlbumArt), findsNothing);
      expect(tester.getRect(next), before);

      await tester.tap(find.byTooltip('Hide the lyrics'));
      await tester.pumpAndSettle();
      expect(tester.getRect(next), before);
    },
  );
}

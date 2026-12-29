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
import 'package:orpheus/core/theme/breakpoints.dart';
import 'package:orpheus/features/autofill/application/batch_autofill_controller.dart';
import 'package:orpheus/features/autofill/domain/autofill_field.dart';
import 'package:orpheus/features/autofill/domain/batch_plan.dart';
import 'package:orpheus/features/autofill/presentation/batch_autofill_indicator.dart';
import 'package:orpheus/features/library/domain/library_scan.dart';
import 'package:orpheus/features/library/presentation/library_folders_view.dart';
import 'package:orpheus/features/library/presentation/scan_strip.dart';
import 'package:orpheus/features/playback/presentation/album_art.dart';
import 'package:orpheus/features/playback/presentation/genres_view.dart';
import 'package:orpheus/features/playback/presentation/music_library_view.dart';
import 'package:orpheus/features/playback/presentation/music_rows.dart';
import 'package:orpheus/features/playback/presentation/now_playing_screen.dart';
import 'package:orpheus/features/playback/presentation/queue_view.dart';
import 'package:orpheus/features/playback/presentation/search_results_view.dart';
import 'package:orpheus/features/playlists/domain/playlist.dart';
import 'package:orpheus/features/playlists/presentation/playlists_view.dart';
import 'package:orpheus/features/shell/domain/shell_destination.dart';
import 'package:orpheus/features/shell/presentation/brand.dart';
import 'package:orpheus/features/shell/presentation/playback_bar.dart';
import 'package:orpheus/features/shell/presentation/shell_screen.dart';

import '../../../support/batch_autofill_fixtures.dart';
import '../../../support/entries.dart';
import '../../../support/fakes.dart';
import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The frame everything else is shown inside.
void main() {
  final library = [
    entry(id: '1', title: 'Airbag', artist: 'Radiohead', album: 'OK Computer'),
    entry(id: '2', title: 'So What', artist: 'Miles Davis', album: 'Kind of Blue'),
  ];

  testWidgets(
    'GivenADesktopSizedWindow_WhenTheShellIsShown_ThenTheDestinationsAreARailNotABar',
    (tester) async {
      final harness = Harness(library: library);

      await tester.pumpHarness(harness, const ShellScreen());

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    },
  );

  testWidgets(
    'GivenAPhoneSizedWindow_WhenTheShellIsShown_ThenTheDestinationsAreABarAcrossTheBottom',
    (tester) async {
      // A rail down the side of a 411-pixel screen takes a fifth of its width,
      // and puts the entries where a thumb cannot reach them.
      final harness = Harness(library: library);

      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: phoneWindow,
      );

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
    },
  );

  testWidgets(
    'GivenTheShellIsShown_WhenNothingIsPlaying_ThenThePlaybackBarIsStillThere',
    (tester) async {
      // Persistent means present, not present-only-while-playing: the content
      // area above it must never change height when a track starts.
      final harness = Harness(library: library);

      await tester.pumpHarness(harness, const ShellScreen());

      expect(find.byType(PlaybackBar), findsOneWidget);
      expect(find.text('Nothing is playing'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenTheOwnerPicksTheFoldersDestination_WhenItIsSelected_ThenTheFoldersAreShown',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, const ShellScreen());

      harness
          .read(shellControllerProvider.notifier)
          .go(ShellDestination.folders);
      await tester.pumpAndSettle();

      expect(find.byType(LibraryFoldersView), findsOneWidget);
      expect(find.byType(MusicLibraryView), findsNothing);
    },
  );

  testWidgets(
    'GivenTheOwnerPicksTheQueueDestination_WhenNothingIsQueued_ThenItSaysSo',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, const ShellScreen());

      harness.read(shellControllerProvider.notifier).go(ShellDestination.queue);
      await tester.pumpAndSettle();

      expect(find.byType(QueueView), findsOneWidget);
      expect(find.text('Nothing is queued.'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenATermIsTyped_WhenItIsLongEnoughToMeanSomething_ThenTheResultsReplaceTheListing',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, const ShellScreen());

      await tester.enterText(find.byType(TextField), 'airbag');
      await tester.pumpAndSettle();

      expect(find.byType(SearchResultsView), findsOneWidget);
      expect(find.byType(MusicLibraryView), findsNothing);
    },
  );

  testWidgets(
    'GivenASingleCharacterIsTyped_WhenItIsTooShortToMeanAnything_ThenTheListingStays',
    (tester) async {
      // One character matches most of a library, which is a screenful of
      // results that says nothing.
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, const ShellScreen());

      await tester.enterText(find.byType(TextField), 'a');
      await tester.pumpAndSettle();

      expect(find.byType(SearchResultsView), findsNothing);
      expect(find.byType(MusicLibraryView), findsOneWidget);
    },
  );

  testWidgets(
    'GivenATermIsActive_WhenTheOwnerOpensTheFolders_ThenTheFoldersAreNotReplacedByResults',
    (tester) async {
      // The folders area lists folders, not tracks: a term left over from the
      // music area must not replace it.
      final harness = Harness(
        library: library,
        settings: InMemorySettingsStore(libraryFolders: const ['/music']),
      );
      await tester.pumpHarness(harness, const ShellScreen());
      await tester.enterText(find.byType(TextField), 'airbag');
      await tester.pumpAndSettle();

      harness
          .read(shellControllerProvider.notifier)
          .go(ShellDestination.folders);
      await tester.pumpAndSettle();

      expect(find.byType(LibraryFoldersView), findsOneWidget);
      expect(find.byType(SearchResultsView), findsNothing);
    },
  );

  testWidgets(
    'GivenTheShell_WhenItIsDrawn_ThenGenresIsInTheRailAndInThePhoneBar',
    (tester) async {
      final harness = Harness(library: library);

      await tester.pumpHarness(harness, const ShellScreen());
      final inRail = find.descendant(
        of: find.byType(NavigationRail),
        matching: find.byIcon(Icons.category_outlined),
      );
      expect(inRail, findsOneWidget);
      // Between Music and Queue: the library's second way in, beside the
      // first.
      expect(ShellDestination.values.indexOf(ShellDestination.genres), 1);

      await tester.tap(inRail);
      await tester.pumpAndSettle();
      expect(find.byType(GenresView), findsOneWidget);

      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: phoneWindow,
      );
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Genres'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenTheShell_WhenItIsDrawn_ThenThereAreFiveDestinationsWithPlaylistsAfterGenres',
    (tester) async {
      final harness = Harness(library: library);

      await tester.pumpHarness(harness, const ShellScreen());
      expect(
        tester.widget<NavigationRail>(find.byType(NavigationRail)).destinations,
        hasLength(5),
      );
      expect(ShellDestination.values, [
        ShellDestination.music,
        ShellDestination.genres,
        ShellDestination.playlists,
        ShellDestination.queue,
        ShellDestination.folders,
      ]);
      final inRail = find.descendant(
        of: find.byType(NavigationRail),
        matching: find.byIcon(Icons.playlist_play_outlined),
      );

      await tester.tap(inRail);
      await tester.pumpAndSettle();
      expect(find.byType(PlaylistsView), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Playlists'),
        ),
        findsOneWidget,
      );

      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: phoneWindow,
      );
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
        hasLength(5),
      );
    },
  );

  testWidgets(
    'GivenAnOpenPlaylist_WhenTheSystemBackIsUsed_ThenTheListOfPlaylistsIsShown',
    (tester) async {
      final made = DateTime.utc(2026);
      final harness = Harness(
        library: library,
        playlists: [
          Playlist(
            id: 'p1',
            name: 'Road trip',
            createdAt: made,
            modifiedAt: made,
          ),
        ],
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
      harness
          .read(shellControllerProvider.notifier)
          .go(ShellDestination.playlists);
      harness.read(playlistBrowseProvider.notifier).open('p1');
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(harness.read(playlistBrowseProvider), isNull);
      expect(find.widgetWithText(ListTile, 'Road trip'), findsOneWidget);
      // The Music tab was never moved, and back did not try to move it.
      expect(harness.read(musicBrowseControllerProvider).inArtist, isFalse);
    },
  );

  testWidgets(
    'GivenTheOpenPlaylistWasDeleted_WhenTheShellIsShown_ThenBackHasNoLevelToClimb',
    (tester) async {
      final harness = Harness(library: library);
      tester.view.physicalSize = desktopWindow;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const OrpheusApp(),
        ),
      );
      harness
          .read(shellControllerProvider.notifier)
          .go(ShellDestination.playlists);
      harness.read(playlistBrowseProvider.notifier).open('gone');
      await tester.pumpAndSettle();

      final scope = tester.widget<PopScope>(
        find
            .ancestor(
              of: find.byType(ShellScreen),
              matching: find.byWidgetPredicate((widget) => widget is PopScope),
            )
            .first,
      );
      // The tab shows the list, so a back press is the platform's to use.
      expect(scope.canPop, isTrue);
    },
  );

  testWidgets(
    'GivenARecordInsideAGenre_WhenTheSystemBackIsUsed_ThenItStepsOutOneLevel',
    (tester) async {
      final harness = Harness(
        library: [
          entry(
            id: '1',
            title: 'Airbag',
            artist: 'Radiohead',
            album: 'OK Computer',
            genres: const ['Rock'],
          ),
        ],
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
      harness
          .read(shellControllerProvider.notifier)
          .go(ShellDestination.genres);
      harness.read(genreBrowseControllerProvider.notifier)
        ..openGenre('rock')
        ..openArtist('Radiohead')
        ..openAlbum('OK Computer', 'Radiohead');
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      final genre = harness.read(genreBrowseControllerProvider);
      expect(genre.inGenre, isTrue);
      expect(genre.music.inAlbum, isFalse);
      expect(genre.music.inArtist, isTrue);
      // The Music tab was never moved, and back did not try to move it.
      expect(harness.read(musicBrowseControllerProvider).inArtist, isFalse);
    },
  );

  /// The whole application, so that its back handler is the one under test.
  Future<Harness> app(WidgetTester tester) async {
    final harness = Harness(library: library);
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

    return harness;
  }

  testWidgets(
    'GivenASelectionInsideAnAlbum_WhenBackIsPressed_ThenTheSelectionEndsAndTheAlbumStaysOpen',
    (tester) async {
      final harness = await app(tester);
      harness
          .read(musicBrowseControllerProvider.notifier)
          .openAlbum('OK Computer', 'Radiohead');
      await tester.pumpAndSettle();
      await tester.longPress(find.widgetWithText(ListTile, 'Airbag'));
      await tester.pumpAndSettle();
      expect(harness.read(songSelectionProvider).isActive, isTrue);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(harness.read(songSelectionProvider).isActive, isFalse);
      expect(harness.read(musicBrowseControllerProvider).inAlbum, isTrue);

      // With nothing selected, the same press goes up a level again.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(harness.read(musicBrowseControllerProvider).inAlbum, isFalse);
    },
  );

  testWidgets(
    'GivenASelectionInSearchResults_WhenBackIsPressed_ThenTheSelectionEndsAndTheSearchStays',
    (tester) async {
      final harness = await app(tester);
      await tester.enterText(find.byType(TextField), 'airbag');
      await tester.pumpAndSettle();
      await tester.longPress(find.widgetWithText(ListTile, 'Airbag'));
      await tester.pumpAndSettle();
      expect(harness.read(songSelectionProvider).isActive, isTrue);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(harness.read(songSelectionProvider).isActive, isFalse);
      expect(harness.read(searchTermProvider), 'airbag');
      expect(find.byType(SearchResultsView), findsOneWidget);

      // With nothing selected, the same press clears the search.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(harness.read(searchTermProvider), isEmpty);
    },
  );

  /// The window a first desktop launch opens at.
  const defaultWindow = Breakpoint.defaultWindowSize;

  /// The floating panel [child] is drawn on.
  Finder panelOf(Finder child) =>
      find.ancestor(of: child, matching: find.byType(BifrostPanel)).first;

  /// The outermost scaffold, whose colour is the ground under the panels.
  Scaffold groundOf(WidgetTester tester) => tester.widget<Scaffold>(
    find
        .ancestor(
          of: find.byType(NavigationRail),
          matching: find.byType(Scaffold),
        )
        .last,
  );

  /// A harness with [library] loaded and its first record playing.
  Future<Harness> playing() async {
    final harness = Harness(library: library);
    await harness.library();
    await harness
        .read(audioPlaybackControllerProvider.notifier)
        .playAlbum(library.first.file);

    return harness;
  }

  testWidgets(
    'GivenADesktopWindow_WhenTheShellIsDrawn_ThenTheRailContentAndPlaybackBarAreThreePanelsOnTheGround',
    (tester) async {
      final harness = Harness(library: library);

      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: defaultWindow,
      );

      expect(find.byType(BifrostPanel), findsNWidgets(3));
      final rail = tester.getRect(panelOf(find.byType(NavigationRail)));
      final content = tester.getRect(panelOf(find.byType(MusicLibraryView)));
      final footer = tester.getRect(panelOf(find.byType(PlaybackBar)));
      expect(footer, isNot(rail));
      expect(footer, isNot(content));
      // Under the other two, and as wide as both together.
      expect(footer.top, greaterThan(rail.bottom));
      expect(footer.top, greaterThan(content.bottom));
      expect(footer.left, rail.left);
      expect(footer.right, content.right);
      expect(
        groundOf(tester).backgroundColor,
        BifrostColors.of(tester.element(find.byType(ShellScreen))).ground,
      );
    },
  );

  testWidgets(
    'GivenAPhone_WhenTheShellIsDrawn_ThenThePlaybackBarSitsAboveTheNavigationBar',
    (tester) async {
      final harness = Harness(
        library: library,
        settings: InMemorySettingsStore(libraryFolders: const ['/music']),
        scanner: ScriptedScanner([
          const ScanAdvanced(
            ScanProgress(filesFound: 12, filesRead: 6, walking: false),
          ),
        ]),
      );
      await harness.read(scanControllerProvider.notifier).scan();

      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: phoneWindow,
      );

      final strip = tester.getRect(find.byType(ScanStrip));
      final bar = tester.getRect(find.byType(PlaybackBar));
      final navigation = tester.getRect(find.byType(NavigationBar));
      expect(strip.height, greaterThan(0));
      expect(strip.bottom, lessThanOrEqualTo(bar.top));
      expect(bar.bottom, lessThanOrEqualTo(navigation.top));
      expect(bar.width, phoneWindow.width);
    },
  );

  testWidgets(
    'GivenATabletWidth_WhenTheShellIsDrawn_ThenTheRailShowsItsLabels',
    (tester) async {
      final harness = Harness(library: library);

      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: const Size(800, 900),
      );

      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.extended, isFalse);
      expect(rail.labelType, NavigationRailLabelType.all);
      for (final label in [
        'Music',
        'Genres',
        'Playlists',
        'Queue',
        'Folders',
      ]) {
        expect(
          find.descendant(
            of: find.byType(NavigationRail),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
      // The brand is the sidebar's, and there is no sidebar at this width.
      expect(find.byType(OrpheusBrand), findsNothing);
    },
  );

  testWidgets(
    'GivenTheDefaultWindow_WhenTheShellIsDrawn_ThenTheSidebarShowsTheBrand',
    (tester) async {
      final harness = Harness(library: library);

      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: defaultWindow,
      );

      expect(find.byType(OrpheusBrand), findsOneWidget);
      expect(
        tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
        isTrue,
      );
      for (final (label, icon) in [
        ('Music', Icons.library_music),
        ('Genres', Icons.category_outlined),
        ('Playlists', Icons.playlist_play_outlined),
        ('Queue', Icons.queue_music_outlined),
        ('Folders', Icons.folder_outlined),
      ]) {
        final text = tester.getRect(
          find.descendant(
            of: find.byType(NavigationRail),
            matching: find.text(label),
          ),
        );
        final glyph = tester.getRect(
          find.descendant(
            of: find.byType(NavigationRail),
            matching: find.byIcon(icon),
          ),
        );
        // Beside the icon, on its line.
        expect(text.left, greaterThan(glyph.right), reason: label);
        expect(text.center.dy, closeTo(glyph.center.dy, 1), reason: label);
      }
    },
  );

  testWidgets(
    'GivenASearchASelectionAndASongPlaying_WhenTheWindowCrossesABoundary_ThenAllThreeAreKept',
    (tester) async {
      final harness = await playing();
      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: defaultWindow,
      );
      await tester.enterText(find.byType(TextField), 'airbag');
      await tester.pumpAndSettle();
      await tester.longPress(find.widgetWithText(ListTile, 'Airbag'));
      await tester.pumpAndSettle();

      void expectAllThreeKept() {
        expect(tester.takeException(), isNull);
        expect(harness.read(searchTermProvider), 'airbag');
        expect(find.byType(SearchResultsView), findsOneWidget);
        expect(harness.read(songSelectionProvider).isActive, isTrue);
        expect(find.byType(SongSelectionBar), findsOneWidget);
        expect(
          harness.read(audioPlaybackControllerProvider).current?.path,
          library.first.file.path,
        );
        expect(
          find.descendant(
            of: find.byType(PlaybackBar),
            matching: find.text('Airbag'),
          ),
          findsOneWidget,
        );
      }

      Future<void> resize(Size window) async {
        tester.view.physicalSize = window;
        await tester.pumpAndSettle();
      }

      expectAllThreeKept();

      await resize(Size(500, defaultWindow.height));
      expectAllThreeKept();
      // The phone's search button says a term is active.
      expect(find.byIcon(Icons.search_off), findsOneWidget);

      await resize(defaultWindow);
      expectAllThreeKept();
      expect(find.widgetWithText(TextField, 'airbag'), findsOneWidget);

      await resize(Size(800, defaultWindow.height));
      expectAllThreeKept();
      expect(find.widgetWithText(TextField, 'airbag'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAPhone_WhenTheSearchButtonIsTapped'
    '_ThenASheetOpensWithTheFieldFocusedAndTypingSearches',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: phoneWindow,
      );
      // A phone's bar has a button, not a field.
      expect(find.byType(TextField), findsNothing);

      await tester.tap(find.byTooltip('Search the library'));
      await tester.pumpAndSettle();

      final sheet = find.byType(BottomSheet);
      expect(sheet, findsOneWidget);
      final field = find.descendant(
        of: sheet,
        matching: find.byType(EditableText),
      );
      expect(field, findsOneWidget);
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);

      // Typed into the focused field, without a tap to put the caret there.
      tester.testTextInput.enterText('airbag');
      await tester.pumpAndSettle();

      expect(harness.read(searchTermProvider), 'airbag');
      expect(find.byType(SearchResultsView), findsOneWidget);

      // Back closes the sheet and keeps the term: the results stay, and the
      // bar's button says a search is active.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(harness.read(searchTermProvider), 'airbag');
      expect(find.byType(SearchResultsView), findsOneWidget);
      expect(find.byIcon(Icons.search_off), findsOneWidget);
    },
  );

  for (final window in [phoneWindow, defaultWindow]) {
    testWidgets(
      'GivenTheShell_WhenThePlayerOpensOverIt_ThenNoKeyIsUsedTwice${window.width.round()}',
      (tester) async {
        final harness = await playing();
        await tester.pumpHarness(harness, const ShellScreen(), window: window);

        unawaited(
          NowPlayingScreen.show(tester.element(find.byType(PlaybackBar))),
        );
        // Mid-way, while the route comes in over the shell.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(NowPlayingScreen), findsOneWidget);
      },
    );
  }

  for (final window in [phoneWindow, defaultWindow]) {
    testWidgets(
      'GivenTheBottomStack_WhenASnackBarIsShown_ThenItFloatsAboveIt${window.width.round()}',
      (tester) async {
        final harness = Harness(library: library);
        await tester.pumpHarness(harness, const ShellScreen(), window: window);

        ScaffoldMessenger.of(tester.element(find.byType(MusicLibraryView)))
            .showSnackBar(const SnackBar(content: Text('Added to Road trip')));
        await tester.pumpAndSettle();

        final snack = tester.getRect(find.byType(SnackBar));
        final footer = window == phoneWindow
            ? tester.getRect(find.byType(PlaybackBar))
            : tester.getRect(panelOf(find.byType(PlaybackBar)));
        expect(snack.bottom, lessThanOrEqualTo(footer.top));
      },
    );
  }

  testWidgets(
    'GivenDarkChosenOnALightSystem_WhenTheShellIsDrawn_ThenGroundPanelsAndFooterAreDark',
    (tester) async {
      final harness = Harness(
        library: library,
        settings: InMemorySettingsStore(themeMode: ThemeMode.dark),
      );
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.view.physicalSize = defaultWindow;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: harness.container,
          child: const OrpheusApp(),
        ),
      );
      await tester.pumpAndSettle();

      final dark = AppTheme.dark.extension<BifrostColors>()!;
      expect(groundOf(tester).backgroundColor, dark.ground);
      for (final panel in [
        panelOf(find.byType(NavigationRail)),
        panelOf(find.byType(MusicLibraryView)),
        panelOf(find.byType(PlaybackBar)),
      ]) {
        expect(
          tester
              .widget<Material>(
                find
                    .descendant(of: panel, matching: find.byType(Material))
                    .first,
              )
              .color,
          dark.background,
        );
      }
      // The bar paints nothing of its own: its text is on the panel.
      expect(
        tester
            .widget<Material>(
              find
                  .ancestor(
                    of: find.text('Nothing is playing'),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .color,
        dark.background,
      );
    },
  );

  /// A batch of two records held on MusicBrainz, so it is running, and its
  /// indicator is in the bar.
  Future<Harness> aRunningBatch() async {
    final records = [...albumOf('Alpha'), ...albumOf('Beta')];
    final harness = batchHarness(records);
    final gate = Completer<void>();
    harness.metadata.hold = gate.future;
    addTearDown(() => gate.isCompleted ? null : gate.complete());
    await harness.read(batchAutofillControllerProvider.notifier).start(
      planBatch(records, records),
      const {AutofillField.artist},
    );

    return harness;
  }

  /// The bar's title, [text].
  Finder barTitle(String text) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(text));

  for (final (locale, title) in [
    (const Locale('en'), 'Music'),
    (const Locale('pt', 'BR'), 'Músicas'),
  ]) {
    for (final width in [
      600.0,
      640.0,
      700.0,
      800.0,
      1023.0,
      1024.0,
      1100.0,
      1200.0,
      1300.0,
      1439.0,
      1440.0,
      1920.0,
    ]) {
      testWidgets('GivenARunningBatchAtEveryWidth_WhenTheShellIsShown_ThenTheTitleKeepsItsRoomAndNothingOverflows'
          '${locale.languageCode}${width.round()}', (tester) async {
        final harness = await aRunningBatch();
        final window = Size(width, 900);

        await tester.pumpHarness(
          harness,
          const ShellScreen(),
          window: window,
          locale: locale,
        );

        expect(tester.takeException(), isNull);
        final name = tester.getRect(barTitle(title));
        // 144 px, or the whole title where it is shorter: "Music" at the
        // headline size is narrower than that.
        final headline = TextPainter(
          text: TextSpan(
            text: title,
            style: Theme.of(
              tester.element(find.byType(ShellScreen)),
            ).textTheme.titleLarge,
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        addTearDown(headline.dispose);
        expect(name.width, greaterThanOrEqualTo(min(144, headline.width)));
        // Whole: not cut with an ellipsis, by however little.
        expect(
          tester
              .renderObject<RenderParagraph>(barTitle(title))
              .didExceedMaxLines,
          isFalse,
          reason: '"$title" is cut at $width px',
        );
        expect(
          name.right,
          lessThanOrEqualTo(tester.getRect(find.byType(TextField)).left),
        );
        expect(
          tester.getRect(find.byIcon(Icons.settings_outlined)).right,
          lessThanOrEqualTo(window.width),
        );
      });
    }
  }

  // 768, where the bar has room after the badge for its label, and 600 in
  // Portuguese, where the field gives way for it.
  for (final (width, locale) in const [
    (768.0, Locale('en')),
    (768.0, Locale('pt', 'BR')),
    (600.0, Locale('pt', 'BR')),
  ]) {
    testWidgets('GivenARunningBatchAt${width.round()}Wide_WhenTheShellIsShown_ThenTheBadgeIsNotDrawnOverTheNextAction'
        '${locale.languageCode}', (tester) async {
      final harness = await aRunningBatch();

      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: Size(width, 900),
        locale: locale,
      );

      expect(tester.takeException(), isNull);
      // The stadium the label is drawn on.
      final label = tester.getRect(
        find
            .ancestor(
              of: find.descendant(
                of: find.byType(Badge),
                matching: find.text('0/2'),
              ),
              matching: find.byType(Container),
            )
            .first,
      );
      final indicator = find.ancestor(
        of: find.byType(Badge),
        matching: find.byType(BatchAutofillIndicator),
      );
      final next = tester.getRect(
        find.widgetWithIcon(IconButton, Icons.insights_outlined),
      );
      expect(label.overlaps(next), isFalse, reason: '$label over $next');
      expect(label.right, lessThanOrEqualTo(tester.getRect(indicator).right));
      // Still a whole target.
      final button = tester.getSize(
        find.ancestor(
          of: find.byType(Badge),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.width, greaterThanOrEqualTo(BifrostSizes.minTarget));
      expect(button.height, greaterThanOrEqualTo(BifrostSizes.minTarget));
    });
  }

  // A text scale that is not a whole number gives the label a width that is
  // not a whole number of pixels: the room after the button must still hold
  // all of it, to the pixel.
  for (final width in const [768.0, 600.0]) {
    for (final scale in const [1.07, 1.13, 1.31]) {
      for (final locale in const [Locale('en'), Locale('pt', 'BR')]) {
        testWidgets(
          'GivenAFractionalTextScale_WhenTheShellIsShownWithABatch_ThenTheBadgeIsNotDrawnOverTheNextAction'
          ' (${width.round()}, $scale, ${locale.languageCode})',
          (tester) async {
            final harness = await aRunningBatch();
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );

            await tester.pumpHarness(
              harness,
              const ShellScreen(),
              window: Size(width, 900),
              locale: locale,
            );

            expect(tester.takeException(), isNull);
            final next = tester.getRect(
              find.widgetWithIcon(IconButton, Icons.insights_outlined),
            );
            final badge = find.byType(Badge);
            // Where the indicator says its sentence there is no badge: the
            // sentence is then what must end before the next action.
            final drawn = badge.evaluate().isEmpty
                ? tester.getRect(find.byType(BatchAutofillIndicator))
                : tester.getRect(
                    find
                        .ancestor(
                          of: find.descendant(
                            of: badge,
                            matching: find.text('0/2'),
                          ),
                          matching: find.byType(Container),
                        )
                        .first,
                  );
            expect(
              drawn.right,
              lessThanOrEqualTo(next.left),
              reason: '$drawn before $next',
            );
          },
        );
      }
    }
  }

  // A thousand records, "0/1000" on the badge and "1000/1000" at its widest:
  // where the bar has a field (600) and where it has none (a phone, also at
  // larger text).
  for (final (width, scale) in const [(600.0, 1.0), (360.0, 1.0), (360.0, 1.5)]) {
    testWidgets(
      'GivenABatchOfAThousandAt${width.round()}WideInPortuguese_WhenTheShellIsShown_ThenTheBadgeCoversNeitherNeighbour'
      ' (text scale $scale)',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final records = [
          for (var n = 0; n < 1000; n++) ...albumOf('Record $n', count: 1),
        ];
        final plan = planBatch(records, records);
        expect(plan.units, hasLength(1000));
        final batch = _ShownBatch(
          BatchAutofillState(stage: BatchStage.running, plan: plan),
        );
        final harness = Harness(
          library: records,
          overrides: [batchAutofillControllerProvider.overrideWith(() => batch)],
        );

        await tester.pumpHarness(
          harness,
          const ShellScreen(),
          window: Size(width, 900),
          locale: const Locale('pt', 'BR'),
        );

        expect(tester.takeException(), isNull);
        final label = tester.getRect(
          find
              .ancestor(
                of: find.descendant(
                  of: find.byType(Badge),
                  matching: find.text('0/1000'),
                ),
                matching: find.byType(Container),
              )
              .first,
        );
        final indicator = tester.getRect(
          find.ancestor(
            of: find.byType(Badge),
            matching: find.byType(BatchAutofillIndicator),
          ),
        );
        // Inside the indicator's own box, on both sides.
        expect(label.left, greaterThanOrEqualTo(indicator.left));
        expect(label.right, lessThanOrEqualTo(indicator.right));
        // Over neither neighbour: the field (or a phone's search button)
        // before it, statistics after it.
        final before = width < 600
            ? find.widgetWithIcon(IconButton, Icons.search)
            : find.byType(TextField);
        expect(label.overlaps(tester.getRect(before)), isFalse);
        expect(
          label.overlaps(
            tester.getRect(
              find.widgetWithIcon(IconButton, Icons.insights_outlined),
            ),
          ),
          isFalse,
        );
        // And, where the bar has a field to give way, the title whole. A
        // phone's bar has none: there the app bar's title gives way, as it
        // does for any action.
        if (width >= 600) {
          expect(
            tester
                .renderObject<RenderParagraph>(barTitle('Músicas'))
                .didExceedMaxLines,
            isFalse,
          );
        }
      },
    );
  }

  testWidgets(
    'GivenNoBatchAt600Wide_WhenTheShellIsShownInPortuguese_ThenTheTitleIsWhole',
    (tester) async {
      final harness = Harness(library: library);

      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: const Size(600, 900),
        locale: const Locale('pt', 'BR'),
      );

      // Its width at the headline size, the smallest the bar steps it down
      // to, with nothing cut off.
      final headline = Theme.of(tester.element(find.byType(ShellScreen)))
          .textTheme
          .titleLarge;
      final natural = TextPainter(
        text: TextSpan(text: 'Músicas', style: headline),
        textDirection: TextDirection.ltr,
      )..layout();
      addTearDown(natural.dispose);
      expect(tester.getSize(barTitle('Músicas')).width, natural.width);
    },
  );

  testWidgets(
    'GivenARunningBatchAt1024Wide_WhenTheShellIsShown_ThenTheIndicatorIsItsBadge',
    (tester) async {
      final harness = await aRunningBatch();

      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: const Size(1024, 900),
      );

      expect(
        find.descendant(
          of: find.byType(BatchAutofillIndicator),
          matching: find.byType(Badge),
        ),
        findsOneWidget,
      );
      expect(find.text('Autofilling 0/2'), findsNothing);
      expect(find.byTooltip('Autofilling 0/2'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenARunningBatchAt1440Wide_WhenTheShellIsShown_ThenTheIndicatorIsItsSentence',
    (tester) async {
      final harness = await aRunningBatch();

      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: const Size(1440, 900),
      );

      expect(find.text('Autofilling 0/2'), findsOneWidget);
      expect(find.byType(Badge), findsNothing);
      // Measured before it is drawn, to know whether it fits: the
      // measure is the width it is drawn at.
      final indicator = find.byType(BatchAutofillIndicator);
      expect(
        BatchAutofillIndicator.sentenceWidth(
          tester.element(indicator),
          harness.read(batchAutofillControllerProvider),
        ),
        closeTo(tester.getSize(indicator).width, 0.5),
      );
    },
  );

  testWidgets(
    'GivenTheSearchFieldAt600Wide_WhenTyped_ThenWhatWasTypedIsStillReadAndCleared',
    (tester) async {
      // At its narrowest: a batch's badge beside it.
      final harness = await aRunningBatch();
      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: const Size(600, 900),
      );
      expect(
        tester.getSize(find.byType(TextField)).width,
        _floorBesideABadge(tester),
      );

      await tester.enterText(find.byType(TextField), 'alpha');
      await tester.pumpAndSettle();

      expect(harness.read(searchTermProvider), 'alpha');
      expect(find.byType(SearchResultsView), findsOneWidget);
      final field = tester.getRect(find.byType(TextField));
      final typed = tester.getRect(
        find.descendant(
          of: find.byType(TextField),
          matching: find.byType(EditableText),
        ),
      );
      expect(field.contains(typed.topLeft), isTrue);
      expect(field.contains(typed.bottomRight), isTrue);

      await tester.tap(find.byTooltip('Clear the search'));
      await tester.pumpAndSettle();

      expect(harness.read(searchTermProvider), isEmpty);
      expect(find.byType(SearchResultsView), findsNothing);
    },
  );

  testWidgets(
    'GivenABatchAtABoundaryWidth_WhenItsCountGrows_ThenTheIndicatorKeepsItsForm',
    (tester) async {
      // Ten records, so that the count runs from one digit to two: "0/10",
      // then "10/10".
      final records = [
        for (final name in 'ABCDEFGHIJ'.split('')) ...albumOf('Record $name'),
      ];
      final plan = planBatch(records, records);
      expect(plan.units, hasLength(10));
      final batch = _ShownBatch(
        BatchAutofillState(stage: BatchStage.running, plan: plan),
      );
      final harness = Harness(
        library: records,
        overrides: [batchAutofillControllerProvider.overrideWith(() => batch)],
      );
      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: const Size(1024, 900),
      );

      bool isSentence() => find
          .descendant(
            of: find.byType(BatchAutofillIndicator),
            matching: find.byType(Badge),
          )
          .evaluate()
          .isEmpty;

      // Every width where the sentence may be offered, two pixels apart:
      // a digit of the label is wider than that.
      for (var width = 1024.0; width <= 1440; width += 2) {
        batch.show(done: 0);
        tester.view.physicalSize = Size(width, 900);
        await tester.pump();
        final first = isSentence();

        batch.show(done: 10);
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(isSentence(), first, reason: 'the form changed at $width px');
      }
    },
  );

  testWidgets(
    'GivenTheSearchFieldIsFocusedWithText_WhenABatchStarts_ThenTheFieldKeepsItsFocusAndItsController',
    (tester) async {
      final records = [...albumOf('Alpha'), ...albumOf('Beta')];
      final harness = batchHarness(records);
      final gate = Completer<void>();
      harness.metadata.hold = gate.future;
      addTearDown(() => gate.isCompleted ? null : gate.complete());
      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: const Size(600, 900),
      );
      await tester.enterText(find.byType(TextField), 'alpha');
      await tester.pumpAndSettle();
      final controller = tester
          .widget<TextField>(find.byType(TextField))
          .controller;
      expect(tester.getSize(find.byType(TextField)).width, 208);
      expect(_focusIsIn(find.byType(TextField)), isTrue);

      await harness.read(batchAutofillControllerProvider.notifier).start(
        planBatch(records, records),
        const {AutofillField.artist},
      );
      await tester.pumpAndSettle();

      // Narrowed for the indicator's badge beside it, and still the field
      // the owner was typing in.
      expect(find.byTooltip('Autofilling 0/2'), findsOneWidget);
      expect(
        tester.getSize(find.byType(TextField)).width,
        _floorBesideABadge(tester),
      );
      expect(_focusIsIn(find.byType(TextField)), isTrue);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller,
        same(controller),
      );
      expect(find.widgetWithText(TextField, 'alpha'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAListLongerThanThePage_WhenTheShellIsShownAt1440_ThenItRunsToThePanelsBottom',
    (tester) async {
      final harness = Harness(
        library: [
          for (var n = 10; n < 50; n++)
            entry(
              id: '$n',
              title: 'Song $n',
              artist: 'Artist $n',
              album: 'Album $n',
            ),
        ],
      );
      await tester.pumpHarness(
        harness,
        const ShellScreen(),
        window: const Size(1440, 900),
      );

      final panel = tester.getRect(panelOf(find.byType(MusicLibraryView)));
      final list = find
          .descendant(
            of: find.byType(MusicLibraryView),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      expect(tester.getRect(list).bottom, closeTo(panel.bottom, 0.5));

      // Scrolled to its end, its last row clears that edge by the page's
      // inset.
      await tester.drag(list, const Offset(0, -6000));
      await tester.pumpAndSettle();
      final last = tester.getRect(
        find.ancestor(
          of: find.text('Artist 49'),
          matching: find.byType(ListTile),
        ),
      );
      expect(
        last.bottom,
        closeTo(panel.bottom - BifrostSizes.pageInsetExpanded, 0.5),
      );
    },
  );

  for (final width in [411.0, 768.0, 1440.0]) {
    testWidgets(
      'GivenTheMusicArea_WhenTheShellIsShownAt${width.round()}_ThenItsControlsStart16UnderTheBar',
      (tester) async {
        final harness = Harness(
          library: [entry(id: '1', title: 'One', artist: 'Ash', album: 'A')],
        );

        await tester.pumpHarness(
          harness,
          const ShellScreen(),
          window: Size(width, 900),
        );

        expect(
          tester.getRect(find.byType(MusicLibraryView)).top -
              tester.getRect(find.byType(AppBar)).bottom,
          BifrostSpace.s16,
        );
      },
    );
  }

  for (final window in [phoneWindow, defaultWindow]) {
    testWidgets(
      'GivenAScanAndASongPlaying_WhenTheFooterIsDrawn_ThenItsTwoRowsShareOneStartEdge${window.width.round()}',
      (tester) async {
        final harness = Harness(
          library: library,
          settings: InMemorySettingsStore(libraryFolders: const ['/music']),
          scanner: ScriptedScanner([
            const ScanAdvanced(
              ScanProgress(filesFound: 12, filesRead: 6, walking: false),
            ),
          ]),
        );
        await harness.library();
        await harness.read(scanControllerProvider.notifier).scan();
        await harness
            .read(audioPlaybackControllerProvider.notifier)
            .playAlbum(library.first.file);

        await tester.pumpHarness(harness, const ShellScreen(), window: window);

        final strip = tester.getRect(
          find
              .descendant(
                of: find.byType(ScanStrip),
                matching: find.byType(Text),
              )
              .first,
        );
        final sleeve = tester.getRect(
          find.descendant(
            of: find.byType(PlaybackBar),
            matching: find.byType(AlbumArt),
          ),
        );
        expect(strip.left, sleeve.left);
      },
    );
  }
}

/// A batch whose state the test sets, for the indicator's look alone.
class _ShownBatch extends BatchAutofillController {
  _ShownBatch(this._initial);

  final BatchAutofillState _initial;

  @override
  BatchAutofillState build() => _initial;

  /// Shows the batch with [done] of its units looked up.
  void show({required int done}) {
    state = BatchAutofillState(
      stage: state.stage,
      plan: state.plan,
      fields: state.fields,
      done: done,
    );
  }
}

/// The search field's floor beside a batch's badge: 160, less what the
/// badge's label reaches past its button, which the indicator keeps room
/// for after it.
double _floorBesideABadge(WidgetTester tester) =>
    160 -
    (tester.getSize(find.byType(BatchAutofillIndicator)).width -
        BifrostSizes.minTarget);

/// Whether the keyboard's focus is inside [field].
bool _focusIsIn(Finder field) {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  final element = field.evaluate().single;
  var inside = false;
  focused.visitAncestorElements((ancestor) {
    inside = ancestor == element;
    return !inside;
  });

  return inside;
}

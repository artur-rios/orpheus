import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/app.dart';
import 'package:orpheus/core/di/providers.dart';
import 'package:orpheus/core/settings/in_memory_settings_store.dart';
import 'package:orpheus/core/theme/app_theme.dart';
import 'package:orpheus/core/theme/breakpoints.dart';
import 'package:orpheus/features/library/domain/library_scan.dart';
import 'package:orpheus/features/library/presentation/library_folders_view.dart';
import 'package:orpheus/features/library/presentation/scan_strip.dart';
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
}

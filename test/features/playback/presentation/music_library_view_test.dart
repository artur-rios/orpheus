import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/core/di/providers.dart';
import 'package:orpheus/features/autofill/application/autofill_controller.dart';
import 'package:orpheus/features/autofill/presentation/autofill_screen.dart';
import 'package:orpheus/features/playback/domain/music_layout.dart';
import 'package:orpheus/features/playback/domain/playback_queue.dart';
import 'package:orpheus/features/playback/presentation/album_art.dart';
import 'package:orpheus/features/playback/presentation/letter_bar.dart';
import 'package:orpheus/features/playback/presentation/music_library_view.dart';
import 'package:orpheus/features/playback/presentation/music_rows.dart';
import 'package:orpheus/features/shell/domain/shell_destination.dart';
import 'package:orpheus/features/shell/presentation/async_state_view.dart';
import 'package:orpheus/features/shell/presentation/shell_screen.dart';
import 'package:orpheus/features/tag_editor/presentation/edit_many_tags_dialog.dart';
import 'package:orpheus/features/tag_editor/presentation/edit_tags_dialog.dart';

import '../../../support/entries.dart';
import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The music area: what it lists, and what happens when a row is used.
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
    entry(
      id: '3',
      title: 'Everything',
      artist: 'Radiohead',
      album: 'Kid A',
      track: 1,
    ),
    entry(
      id: '4',
      title: 'So What',
      artist: 'Miles Davis',
      album: 'Kind of Blue',
      track: 1,
    ),
  ];

  Widget area() => const Scaffold(body: MusicLibraryView());

  testWidgets(
    'GivenNothingHasBeenScanned_WhenTheMusicAreaIsOpened_ThenTheEmptyStateIsShownNotASpinner',
    (tester) async {
      final harness = Harness();

      await tester.pumpHarness(harness, area());

      expect(find.text('Your library is empty.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    },
  );

  testWidgets(
    'GivenAnEmptyLibrary_WhenTheOwnerAsksToAddAFolder_ThenTheyAreTakenToTheFoldersArea',
    (tester) async {
      // The empty state is where an owner actually is when they need the
      // folders screen.
      final harness = Harness();
      await tester.pumpHarness(harness, area());

      await tester.tap(find.text('Add a folder'));
      await tester.pumpAndSettle();

      expect(harness.read(shellControllerProvider), ShellDestination.folders);
    },
  );

  testWidgets(
    'GivenALibraryOfTwoArtists_WhenTheMusicAreaIsOpened_ThenBothAreListedByName',
    (tester) async {
      final harness = Harness(library: library);

      await tester.pumpHarness(harness, area());

      expect(find.text('Radiohead'), findsOneWidget);
      expect(find.text('Miles Davis'), findsOneWidget);
      // Never the name on disk, which the fixture makes deliberately unlike
      // anything the tags say.
      expect(find.textContaining('zzz-'), findsNothing);
    },
  );

  testWidgets(
    'GivenTheArtistsAreListed_WhenOneIsTapped_ThenTheirRecordsAreShown',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());

      await tester.tap(find.text('Radiohead'));
      await tester.pumpAndSettle();

      expect(find.text('OK Computer'), findsOneWidget);
      expect(find.text('Kid A'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenARecordIsOpen_WhenItsTracksAreShown_ThenTheyAreInTrackOrderWithTheirNumbers',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());
      await tester.tap(find.text('Radiohead'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('OK Computer'));
      await tester.pumpAndSettle();

      expect(find.text('Airbag'), findsOneWidget);
      expect(find.text('Karma Police'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenARecordIsOpen_WhenTheBreadcrumbArtistIsTapped_ThenTheirRecordsComeBack',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());
      await tester.tap(find.text('Radiohead'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK Computer'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(TextButton, 'Radiohead'));
      await tester.pumpAndSettle();

      expect(harness.read(musicBrowseControllerProvider).inAlbum, isFalse);
    },
  );

  testWidgets(
    'GivenTheOwnerSwitchesToSongs_WhenTheViewChanges_ThenEveryTrackIsListedWithItsPerformer',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());

      await tester.tap(find.text('Songs'));
      await tester.pumpAndSettle();

      expect(find.text('Airbag'), findsOneWidget);
      expect(find.text('So What'), findsOneWidget);
      expect(find.text('Radiohead'), findsWidgets);
    },
  );

  testWidgets(
    'GivenAnAlbumRow_WhenItsPlayButtonIsPressed_ThenTheWholeRecordIsQueued',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());
      await tester.tap(find.text('Albums'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.widgetWithText(ListTile, 'OK Computer'),
          matching: find.byIcon(Icons.play_arrow),
        ),
      );
      await tester.pumpAndSettle();

      final state = harness.read(audioPlaybackControllerProvider);
      expect(state.queue.tracks.length, 2);
      expect(state.queue.label, 'OK Computer');
    },
  );

  testWidgets(
    'GivenTheGridLayoutIsChosen_WhenTheAlbumsAreShown_ThenTheyAreTilesAndTheChoiceIsRemembered',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());
      await tester.tap(find.text('Albums'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.grid_view_outlined));
      await tester.pumpAndSettle();

      expect(find.byType(GridView), findsOneWidget);
      expect(harness.read(musicLayoutControllerProvider), MusicLayout.grid);
      expect(harness.settings.getString('musicLayout'), 'grid');
    },
  );

  testWidgets(
    'GivenASongRow_WhenItsMenuIsOpened_ThenTheOwnerCanPlayTheAlbumItBelongsTo',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());
      await tester.tap(find.text('Songs'));
      await tester.pumpAndSettle();

      await tester.tap(
        find
            .descendant(
              of: find.byType(MusicRowMenu),
              matching: find.byIcon(Icons.more_vert),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play the album'));
      await tester.pumpAndSettle();

      expect(
        harness.read(audioPlaybackControllerProvider).queue.tracks.length,
        greaterThan(0),
      );
    },
  );

  testWidgets(
    'GivenASongRow_WhenItsMenuIsOpenedByItsButton_ThenTheOwnerCanEditItsTags',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());
      await tester.tap(find.text('Songs'));
      await tester.pumpAndSettle();

      await tester.tap(
        find
            .descendant(
              of: find.byType(MusicRowMenu),
              matching: find.byIcon(Icons.more_vert),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit tags…'));
      await tester.pumpAndSettle();

      expect(find.byType(EditTagsDialog), findsOneWidget);
    },
  );

  testWidgets('GivenASongRow_WhenItIsRightClicked_ThenEditTagsIsOffered', (
    tester,
  ) async {
    final harness = Harness(library: library);
    await tester.pumpHarness(harness, area());
    await tester.tap(find.text('Songs'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byType(MusicRowMenu).first,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();

    expect(find.text('Edit tags…'), findsOneWidget);
  });

  Finder groupMore() => find
      .descendant(
        of: find.byType(MusicGroupMenu),
        matching: find.byIcon(Icons.more_vert),
      )
      .first;

  testWidgets(
    'GivenAnAlbumRow_WhenItsMoreButtonIsPressed_ThenEditTagsAndAutofillTagsAreOffered',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());
      await tester.tap(find.text('Albums'));
      await tester.pumpAndSettle();

      await tester.tap(groupMore());
      await tester.pumpAndSettle();

      expect(find.text('Edit tags…'), findsOneWidget);
      expect(find.text('Autofill tags…'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAnArtistRow_WhenMenuOpened_ThenEditTagsAndAutofillTagsAreOffered',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());

      await tester.tap(find.text('Radiohead'), buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();

      expect(find.text('Edit tags…'), findsOneWidget);
      expect(find.text('Autofill tags…'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAnArtistRow_WhenAutofillTagsIsTapped_ThenTheBatchIsConfirmedOverAllTheirSongs',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());
      await tester.tap(find.text('Radiohead'), buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Autofill tags…'));
      await tester.pumpAndSettle();
      expect(find.text('Fill which tags?'), findsOneWidget);
      await tester.tap(find.text('Find'));
      await tester.pumpAndSettle();

      // Three songs of the artist, not the four of the library.
      expect(find.text('Autofill 3 songs?'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAnAlbumRow_WhenAutofillTapped_ThenTheRecordReviewOpensAsBefore',
    (tester) async {
      final harness = Harness(library: library);
      await tester.pumpHarness(harness, area());
      await tester.tap(find.text('Albums'));
      await tester.pumpAndSettle();
      await tester.tap(groupMore());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Autofill tags…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find'));
      await tester.pumpAndSettle();

      final screen = tester.widget<AutofillScreen>(find.byType(AutofillScreen));
      expect(screen.kind, AutofillKind.record);
    },
  );

  group('the controls bar menu', () {
    // The ⋮ beside shuffle, not the ones on the rows below it.
    Finder controlsMore() => find.descendant(
      of: find
          .ancestor(
            of: find.byTooltip('Shuffle everything'),
            matching: find.byType(Row),
          )
          .first,
      matching: find.byIcon(Icons.more_vert),
    );

    testWidgets(
      'GivenTheMusicTab_WhenControlsMenuAutofillTapped_ThenTheWholeLibraryIsCounted',
      (tester) async {
        final harness = Harness(library: library);
        await tester.pumpHarness(harness, area());

        await tester.tap(controlsMore());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Autofill tags…'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Find'));
        await tester.pumpAndSettle();

        expect(find.text('Autofill 4 songs?'), findsOneWidget);
      },
    );

    testWidgets(
      'GivenAPhone_WhenTheControlsMenuIsOpened_ThenAutofillTagsIsOffered',
      (tester) async {
        final harness = Harness(library: library);
        await tester.pumpHarness(harness, area(), window: const Size(360, 800));

        await tester.tap(controlsMore());
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Autofill tags…'), findsOneWidget);
      },
    );
  });

  testWidgets(
    'GivenAnAlbumOfThreeTracks_WhenEditTagsIsPicked_ThenTheManyTrackFormOpensOverThree',
    (tester) async {
      final harness = Harness(
        library: [
          entry(id: 'a', title: 'One', artist: 'Band', album: 'Trio', track: 1),
          entry(id: 'b', title: 'Two', artist: 'Band', album: 'Trio', track: 2),
          entry(
            id: 'c',
            title: 'Three',
            artist: 'Band',
            album: 'Trio',
            track: 3,
          ),
        ],
      );
      await tester.pumpHarness(harness, area());
      await tester.tap(find.text('Albums'));
      await tester.pumpAndSettle();

      await tester.tap(groupMore());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit tags…'));
      await tester.pumpAndSettle();

      expect(find.byType(EditManyTagsDialog), findsOneWidget);
      expect(find.textContaining('3 songs'), findsOneWidget);
    },
  );

  testWidgets('GivenAnAlbumRow_WhenListed_ThenItHasNoSeparateAutofillButton', (
    tester,
  ) async {
    final harness = Harness(library: library);
    await tester.pumpHarness(harness, area());
    await tester.tap(find.text('Albums'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.auto_fix_high_outlined), findsNothing);
  });

  testWidgets(
    'GivenAFileWithNoTagsAtAll_WhenTheLibraryIsListed_ThenItIsCalledUnknownRatherThanItsFileName',
    (tester) async {
      final harness = Harness(library: [entry(id: 'bare')]);

      await tester.pumpHarness(harness, area());

      expect(find.text('Unknown artist'), findsOneWidget);
      expect(find.textContaining('zzz-bare'), findsNothing);
    },
  );

  group('a long library', () {
    // Four artists under every letter but Q and X, each with one record of
    // one track: long enough that every list scrolls well past a screen.
    final letters = 'ABCDEFGHIJKLMNOPRSTUVWYZ'.split('');
    final long = [
      for (final letter in letters)
        for (var n = 0; n < 4; n++)
          entry(
            id: '$letter$n',
            title: '$letter Song $n',
            artist: '$letter Artist $n',
            album: '$letter Album $n',
            track: 1,
          ),
    ];

    /// How far the list on screen is scrolled.
    double scrolled(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        )
        .position
        .pixels;

    Future<void> scrollDown(WidgetTester tester) async {
      await tester.drag(
        find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
        const Offset(0, -1500),
      );
      await tester.pumpAndSettle();
    }

    Finder letter(String letter) => find.descendant(
      of: find.byType(LetterBar),
      matching: find.text(letter),
    );

    testWidgets(
      'GivenTheArtistsAreScrolled_WhenTheOwnerOpensOneAndComesBackByTheBreadcrumb_ThenTheListIsWhereTheyLeftIt',
      (tester) async {
        final harness = Harness(library: long);
        await tester.pumpHarness(harness, area());
        await scrollDown(tester);
        final before = scrolled(tester);
        expect(before, greaterThan(0));

        await tester.tap(find.text('H Artist 1').hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'Library'));
        await tester.pumpAndSettle();

        expect(scrolled(tester), before);
      },
    );

    testWidgets(
      'GivenTheAlbumTilesAreScrolled_WhenTheOwnerOpensOneAndComesBackByTheBreadcrumb_ThenTheGridIsWhereTheyLeftIt',
      (tester) async {
        final harness = Harness(library: long);
        await tester.pumpHarness(harness, area());
        await tester.tap(find.text('Albums'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.grid_view_outlined));
        await tester.pumpAndSettle();
        await scrollDown(tester);
        final before = scrolled(tester);
        expect(before, greaterThan(0));

        await tester.tap(find.byType(Card).hitTestable().first);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, 'Library'));
        await tester.pumpAndSettle();

        expect(scrolled(tester), before);
      },
    );

    testWidgets(
      'GivenTheArtistsAreScrolled_WhenTheOwnerVisitsSongsAndReturns_ThenEachViewKeptItsOwnPlace',
      (tester) async {
        final harness = Harness(library: long);
        await tester.pumpHarness(harness, area());
        await scrollDown(tester);
        final artists = scrolled(tester);

        await tester.tap(find.text('Songs'));
        await tester.pumpAndSettle();
        expect(scrolled(tester), 0);
        await tester.tap(find.text('Artists'));
        await tester.pumpAndSettle();

        expect(scrolled(tester), artists);
      },
    );

    testWidgets(
      'GivenTheArtistsAreListed_WhenALetterIsTapped_ThenTheListJumpsToTheFirstArtistUnderIt',
      (tester) async {
        final harness = Harness(library: long);
        await tester.pumpHarness(harness, area());

        await tester.tap(letter('M'));
        await tester.pumpAndSettle();

        expect(find.text('M Artist 0').hitTestable(), findsOneWidget);
        expect(find.text('L Artist 3').hitTestable(), findsNothing);
      },
    );

    testWidgets(
      'GivenTheAlbumTiles_WhenALetterIsTapped_ThenTheGridJumpsToTheRowOfTheFirstAlbumUnderIt',
      (tester) async {
        final harness = Harness(library: long);
        await tester.pumpHarness(harness, area());
        await tester.tap(find.text('Albums'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.grid_view_outlined));
        await tester.pumpAndSettle();

        await tester.tap(letter('T'));
        await tester.pumpAndSettle();

        expect(find.text('T Album 0').hitTestable(), findsOneWidget);
      },
    );

    testWidgets(
      'GivenTheSongs_WhenALetterIsTapped_ThenTheListJumpsToTheFirstSongUnderIt',
      (tester) async {
        final harness = Harness(library: long);
        await tester.pumpHarness(harness, area());
        await tester.tap(find.text('Songs'));
        await tester.pumpAndSettle();

        await tester.tap(letter('W'));
        await tester.pumpAndSettle();

        expect(find.text('W Song 0').hitTestable(), findsOneWidget);
        expect(find.text('V Song 3').hitTestable(), findsNothing);
      },
    );

    for (final (taps, lands) in const [
      (['M'], 'M'),
      // Two letters in one frame: the second is where the list lands.
      (['C', 'T'], 'T'),
    ]) {
      testWidgets('GivenALongListOnAPhone_WhenALetterIsTappedFromTheTop_ThenTheListLandsOnThatLettersFirstRow'
          ' (${taps.join(', then ')})', (tester) async {
        // Seventeen artists under each letter, 408 in all, one-word names
        // (one line) and three-word ones (two) mixed: never scrolled
        // through, so the list's length is what it estimates from the
        // rows laid out at the top.
        final names = [
          for (final letter in letters)
            for (var n = 0; n < 17; n++)
              n.isEven
                  ? '${letter}a${n.toString().padLeft(2, '0')}'
                  : '${letter}a${n.toString().padLeft(2, '0')} has words',
        ];
        final harness = Harness(
          library: [
            for (final (i, name) in names.indexed)
              entry(id: '$i', title: 'Song $i', artist: name, album: 'R $i'),
          ],
        );
        await tester.pumpHarness(harness, area(), window: const Size(360, 800));

        for (final tap in taps) {
          await tester.tap(letter(tap));
        }
        await tester.pumpAndSettle();

        final viewport = tester.getRect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        );
        final first = find.ancestor(
          of: find.text('${lands}a00'),
          matching: find.byType(ListTile),
        );
        expect(tester.getRect(first).top, closeTo(viewport.top, 1));
      });
    }

    testWidgets(
      'GivenNoArtistUnderALetter_WhenThatLetterIsTapped_ThenTheListStaysWhereItIs',
      (tester) async {
        final harness = Harness(library: long);
        await tester.pumpHarness(harness, area());
        await scrollDown(tester);
        final before = scrolled(tester);

        await tester.tap(letter('Q'));
        await tester.pumpAndSettle();

        expect(scrolled(tester), before);
      },
    );

    testWidgets(
      'GivenAnArtistIsOpen_WhenTheirRecordsAreShown_ThenThereIsNoLetterBar',
      (tester) async {
        final harness = Harness(library: long);
        await tester.pumpHarness(harness, area());
        expect(find.byType(LetterBar), findsOneWidget);

        await tester.tap(find.text('A Artist 0'));
        await tester.pumpAndSettle();

        expect(find.byType(LetterBar), findsNothing);
      },
    );
  });

  group('the states and the look', () {
    testWidgets(
      'GivenTheLibraryIsLoading_WhenTheAreaIsDrawn_ThenBifrostsStateViewShows',
      (tester) async {
        final harness = Harness(library: library);
        await tester.pumpHarness(harness, area());

        // A reload, held: the list gives way to the loading state.
        final gate = harness.catalogs.readGate = Completer<void>();
        addTearDown(() => gate.isCompleted ? null : gate.complete());
        harness.container.invalidate(
          musicLibraryControllerProvider,
          asReload: true,
        );
        await tester.pump();

        expect(find.byType(BifrostLoadingState), findsOneWidget);
        // Announced as it was, and not written on screen.
        expect(find.bySemanticsLabel('Loading'), findsOneWidget);
        expect(find.text('Loading'), findsNothing);
        gate.complete();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'GivenTheLibraryFailed_WhenTheAreaIsDrawn_ThenTheAppsFailureViewShowsDrawnFromTokens',
      (tester) async {
        // A sentence and a retry, with no title: not what Bifrost's error
        // state carries, so the app's own view stays.
        final harness = Harness(library: library);
        harness.catalogs.failOnRead = true;

        await tester.pumpHarness(harness, area());

        expect(find.byType(ShellFailureView), findsOneWidget);
        expect(find.byType(BifrostErrorState), findsNothing);
        final colours = BifrostColors.of(
          tester.element(find.byType(ShellFailureView)),
        );
        expect(
          tester.widget<Icon>(find.byIcon(Icons.error_outline)).color,
          colours.error,
        );
        expect(
          find.descendant(
            of: find.byType(ShellFailureView),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is ConstrainedBox &&
                  widget.constraints.maxWidth == BifrostSizes.formMax,
            ),
          ),
          findsOneWidget,
        );
        // Spaced as Bifrost's own states are.
        final icon = tester.getRect(find.byIcon(Icons.error_outline));
        final message = tester.getRect(find.text('Something went wrong.'));
        final retry = tester.getRect(
          find.widgetWithText(FilledButton, 'Try again'),
        );
        expect(message.top - icon.bottom, BifrostSpace.s12);
        expect(retry.top - message.bottom, BifrostSpace.s16);
      },
    );

    testWidgets(
      'GivenTheLibraryIsEmpty_WhenTheAreaIsDrawn_ThenBifrostsStateViewShows',
      (tester) async {
        final harness = Harness();

        await tester.pumpHarness(harness, area());

        final state = tester.widget<BifrostEmptyState>(
          find.byType(BifrostEmptyState),
        );
        expect(state.title, 'Your library is empty.');
        expect(
          state.message,
          'Add the folder your music is in, and Orpheus will read it.',
        );
        expect(state.icon, Icons.library_music_outlined);
        expect(
          find.descendant(
            of: find.byType(BifrostEmptyState),
            matching: find.widgetWithText(FilledButton, 'Add a folder'),
          ),
          findsOneWidget,
        );
      },
    );

    for (final (locale, add) in const [
      (Locale('en'), 'Add a folder'),
      (Locale('pt', 'BR'), 'Adicionar uma pasta'),
    ]) {
      testWidgets(
        'GivenAnEmptyLibraryOnASmallPhoneWithLargeText_WhenTheAreaIsDrawn_ThenNothingOverflows ($locale)',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final harness = Harness();

          await tester.pumpHarness(
            harness,
            const ShellScreen(),
            window: const Size(360, 640),
            locale: locale,
          );

          expect(tester.takeException(), isNull);
          // What does not fit scrolls, its way to the folders included.
          await tester.ensureVisible(find.text(add));
          await tester.pumpAndSettle();
          await tester.tap(find.text(add));
          await tester.pumpAndSettle();
          expect(
            harness.read(shellControllerProvider),
            ShellDestination.folders,
          );
        },
      );
    }

    testWidgets(
      'GivenAGridOfRecords_WhenItIsDrawn_ThenEachCoverHasBifrostsCoverCorner',
      (tester) async {
        final harness = Harness(library: library);
        await tester.pumpHarness(harness, area());
        await tester.tap(find.text('Albums'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.grid_view_outlined));
        await tester.pumpAndSettle();

        final covers = find.descendant(
          of: find.byType(GridView),
          matching: find.byType(AlbumArt),
        );
        expect(covers, findsNWidgets(3));
        for (final cover in covers.evaluate()) {
          expect(
            tester
                .widget<ClipRRect>(
                  find.descendant(
                    of: find.byWidget(cover.widget),
                    matching: find.byType(ClipRRect),
                  ),
                )
                .borderRadius,
            BorderRadius.circular(BifrostRadius.cover),
          );
        }
      },
    );

    for (final scale in const [1.0, 2.0]) {
      testWidgets('GivenNamesOfOneAndTwoLinesOnAPhone_WhenTheRowsAreDrawn_ThenEveryRowIsOneHeight'
          ' (text scale $scale)', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final harness = Harness(
          library: [
            entry(id: '1', title: 'One', artist: 'Ash', album: 'Short'),
            entry(
              id: '2',
              title: 'Two',
              artist: 'Harbour Lights Orchestra',
              album: 'Long',
            ),
          ],
        );

        await tester.pumpHarness(harness, area(), window: const Size(360, 800));

        expect(tester.takeException(), isNull);
        RenderParagraph name(String text) =>
            tester.renderObject<RenderParagraph>(find.text(text));
        Finder row(String text) =>
            find.ancestor(of: find.text(text), matching: find.byType(ListTile));
        const long = 'Harbour Lights Orchestra';
        // The short name on one line, the long one on two and then cut.
        expect(name('Ash').didExceedMaxLines, isFalse);
        expect(
          name(long).size.height,
          closeTo(name('Ash').size.height * 2, 0.5),
        );
        expect(name(long).didExceedMaxLines, isTrue);
        // One height for both rows, which the letter bar's jump counts on.
        expect(
          tester.getSize(row('Ash')).height,
          tester.getSize(row(long)).height,
        );
        for (final text in ['Ash', long]) {
          final tile = tester.getRect(row(text));
          // The name and its line, a pair centred on the row.
          final top = tester.getRect(find.text(text)).top;
          final bottom = tester
              .getRect(
                find.descendant(of: row(text), matching: find.text('1 track')),
              )
              .bottom;
          expect((top + bottom) / 2, closeTo(tile.center.dy, 0.5));
          // The buttons stay centred on each row.
          for (final icon in [
            Icons.play_arrow,
            Icons.shuffle,
            Icons.more_vert,
          ]) {
            expect(
              tester
                  .getCenter(
                    find.descendant(of: row(text), matching: find.byIcon(icon)),
                  )
                  .dy,
              closeTo(tile.center.dy, 0.5),
              reason: '$icon on the row of $text',
            );
          }
        }
      });
    }

    testWidgets(
      'GivenALongArtistNameAt768_WhenTheRowsAreDrawn_ThenItIsOneLineAsBefore',
      (tester) async {
        final harness = Harness(
          library: [
            entry(
              id: '1',
              title: 'One',
              artist: 'Harbour Lights Orchestra and the Long Name Players',
              album: 'Long',
            ),
          ],
        );

        await tester.pumpHarness(harness, area(), window: const Size(768, 900));

        final title = tester.renderObject<RenderParagraph>(
          find.text('Harbour Lights Orchestra and the Long Name Players'),
        );
        expect(title.maxLines, 1);
        expect(find.text('1 track'), findsOneWidget);
      },
    );

    testWidgets(
      'GivenARecordIsOpen_WhenTheBreadcrumbIsDrawn_ThenItsFirstCrumbStartsOnThePagesEdge',
      (tester) async {
        final harness = Harness(library: library);
        await tester.pumpHarness(harness, area());
        await tester.tap(find.text('Radiohead'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK Computer'));
        await tester.pumpAndSettle();

        expect(
          tester.getTopLeft(find.text('Library')).dx,
          tester.getTopLeft(find.byType(MusicLibraryView)).dx,
        );
        // Still a button, and still a whole target.
        expect(find.widgetWithText(TextButton, 'Library'), findsOneWidget);
        expect(
          tester.getSize(find.widgetWithText(TextButton, 'Library')).height,
          greaterThanOrEqualTo(BifrostSizes.minTarget),
        );
      },
    );

    testWidgets(
      'GivenAnAndroidPhone_WhenTheRowsAreDrawn_ThenEveryButtonIsAWholeTarget',
      (tester) async {
        final harness = Harness(library: library);

        await tester.pumpHarness(harness, area(), window: const Size(360, 800));

        for (final button in find.byType(IconButton).evaluate()) {
          final size = tester.getSize(find.byWidget(button.widget));
          expect(size.width, greaterThanOrEqualTo(BifrostSizes.minTarget));
          expect(size.height, greaterThanOrEqualTo(BifrostSizes.minTarget));
        }
      },
    );
  });

  group('the toolbar shuffle', () {
    List<String> queuedTitles(Harness harness) => [
      for (final file in harness.read(audioPlaybackControllerProvider).queue.tracks)
        library.firstWhere((e) => e.file == file).title!,
    ];

    testWidgets(
      'GivenTheArtistsView_WhenShuffleIsPressed_ThenEverythingIsShuffled',
      (tester) async {
        final harness = Harness(library: library);
        await tester.pumpHarness(harness, area());

        await tester.tap(find.byTooltip('Shuffle everything'));
        await tester.pumpAndSettle();

        expect(queuedTitles(harness), hasLength(4));
      },
    );

    testWidgets(
      'GivenAnOpenArtist_WhenShuffleIsPressed_ThenOnlyTheirTracksAreQueued',
      (tester) async {
        final harness = Harness(library: library);
        await tester.pumpHarness(harness, area());
        await tester.tap(find.text('Radiohead'));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Shuffle the artist'));
        await tester.pumpAndSettle();

        final queue = harness.read(audioPlaybackControllerProvider).queue;
        expect(queue.kind, QueueKind.artist);
        expect(
          queuedTitles(harness),
          unorderedEquals(['Airbag', 'Karma Police', 'Everything']),
        );
        expect(find.byTooltip('Shuffle everything'), findsNothing);
      },
    );

    testWidgets(
      'GivenAnAlbumOpenedThroughAnArtist_WhenShuffleIsPressed_ThenOnlyTheAlbumIsQueued',
      (tester) async {
        final harness = Harness(library: library);
        await tester.pumpHarness(harness, area());
        await tester.tap(find.text('Radiohead'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK Computer'));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Shuffle the album'));
        await tester.pumpAndSettle();

        final queue = harness.read(audioPlaybackControllerProvider).queue;
        expect(queue.kind, QueueKind.album);
        expect(
          queuedTitles(harness),
          unorderedEquals(['Airbag', 'Karma Police']),
        );
      },
    );

    testWidgets(
      'GivenAnAlbumOpenedFromAlbums_WhenShuffleIsPressed_ThenOnlyTheAlbumIsQueued',
      (tester) async {
        final harness = Harness(library: library);
        await tester.pumpHarness(harness, area());
        await tester.tap(find.text('Albums'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kid A'));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Shuffle the album'));
        await tester.pumpAndSettle();

        expect(queuedTitles(harness), ['Everything']);
      },
    );

    testWidgets(
      'GivenTheSongsView_WhenShuffleIsPressed_ThenEverythingIsShuffled',
      (tester) async {
        final harness = Harness(library: library);
        await tester.pumpHarness(harness, area());
        await tester.tap(find.text('Songs'));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Shuffle everything'));
        await tester.pumpAndSettle();

        expect(queuedTitles(harness), hasLength(4));
      },
    );
  });
}

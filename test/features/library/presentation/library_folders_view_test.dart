import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/core/di/providers.dart';
import 'package:orpheus/core/l10n/generated/app_localizations.dart';
import 'package:orpheus/core/settings/in_memory_settings_store.dart';
import 'package:orpheus/core/theme/app_theme.dart';
import 'package:orpheus/features/library/domain/library_access.dart';
import 'package:orpheus/features/library/domain/library_scan.dart';
import 'package:orpheus/features/library/domain/music_catalog.dart';
import 'package:orpheus/features/library/presentation/library_folders_view.dart';

import '../../../support/fakes.dart';
import '../../../support/dialogs.dart';
import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The folders screen: what it promises, and what it reports.
void main() {
  Widget view() => const Scaffold(body: LibraryFoldersView());

  /// The WCAG contrast ratio between two colours.
  double contrast(Color a, Color b) {
    final first = a.computeLuminance();
    final second = b.computeLuminance();
    final lighter = first > second ? first : second;
    final darker = first > second ? second : first;

    return (lighter + 0.05) / (darker + 0.05);
  }

  testWidgets(
    'GivenNoFolderIsRegistered_WhenTheScreenIsShown_ThenItSaysSoAndOffersToAddOne',
    (tester) async {
      final harness = Harness();

      await tester.pumpHarness(harness, view());

      expect(find.text('No folders yet.'), findsOneWidget);
      expect(find.text('Add a folder'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenTheScreenIsShown_WhenTheOwnerReadsIt_ThenItPromisesNotToTouchTheirFiles',
    (tester) async {
      // The reason anyone points a program at their music collection at all.
      final harness = Harness();

      await tester.pumpHarness(harness, view());

      expect(
        find.textContaining('never moves, changes or deletes'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenAFolderIsRegistered_WhenTheScreenIsShown_ThenItIsListedByItsPath',
    (tester) async {
      final harness = Harness(
        settings: InMemorySettingsStore(
          libraryFolders: const ['/home/me/Music'],
        ),
      );

      await tester.pumpHarness(harness, view());

      expect(find.text('/home/me/Music'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAFolderIsRegistered_WhenTheOwnerRemovesIt_ThenTheyAreAskedFirst',
    (tester) async {
      final harness = Harness(
        settings: InMemorySettingsStore(libraryFolders: const ['/music']),
      );
      await tester.pumpHarness(harness, view());

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(find.text('Remove this folder?'), findsOneWidget);
      expect(harness.read(libraryFoldersControllerProvider), ['/music']);
    },
  );

  testWidgets(
    'GivenTheOwnerIsAskedAboutRemovingAFolder_WhenTheyCancel_ThenItStays',
    (tester) async {
      final harness = Harness(
        settings: InMemorySettingsStore(libraryFolders: const ['/music']),
      );
      await tester.pumpHarness(harness, view());
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(harness.read(libraryFoldersControllerProvider), ['/music']);
    },
  );

  testWidgets(
    'GivenTheOwnerConfirmsRemovingAFolder_WhenTheyAccept_ThenItLeavesTheLibrary',
    (tester) async {
      final harness = Harness(
        scanner: ScriptedScanner([
          ScanCompleted(
            catalog: MusicCatalog.empty,
            report: const ScanReport(
              tracks: 0,
              added: 0,
              removed: 1,
              reused: 0,
            ),
          ),
        ]),
        settings: InMemorySettingsStore(libraryFolders: const ['/music']),
      );
      await tester.pumpHarness(harness, view());
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(confirmsDestructively(tester, 'Remove'), isTrue);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();

      expect(harness.read(libraryFoldersControllerProvider), isEmpty);
    },
  );

  testWidgets(
    'GivenNoScanHasEverRun_WhenTheScreenIsShown_ThenItSaysSoRatherThanShowingAnEmptyReport',
    (tester) async {
      final harness = Harness();

      await tester.pumpHarness(harness, view());

      expect(find.text('This library has never been scanned.'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenTheOwnerRefusedAccessPermanently_WhenAScanIsAttempted_ThenTheSettingsScreenIsOffered',
    (tester) async {
      // The only way out of a permission the system will no longer ask about.
      final harness = Harness(
        scanner: ScriptedScanner([]),
        access: FakeLibraryAccess(LibraryAccessDecision.deniedPermanently),
        settings: InMemorySettingsStore(libraryFolders: const ['/music']),
      );
      await tester.pumpHarness(harness, view());

      await tester.tap(find.text('Scan now'));
      await tester.pumpAndSettle();

      expect(find.text('Open settings'), findsOneWidget);

      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();

      expect(harness.access.openedSettings, isTrue);
    },
  );

  testWidgets(
    'GivenAScanReportedUnreadableFiles_WhenTheScreenIsShown_ThenTheyAreNamedBehindADisclosure',
    (tester) async {
      // They are still in the library and still play, so this is a list to
      // look at rather than a problem to deal with first.
      final harness = Harness(
        scanner: ScriptedScanner([
          ScanCompleted(
            catalog: MusicCatalog.empty,
            report: const ScanReport(
              tracks: 3,
              added: 3,
              removed: 0,
              reused: 0,
              unreadable: ['/music/broken.mp3'],
            ),
          ),
        ]),
        settings: InMemorySettingsStore(libraryFolders: const ['/music']),
      );
      await tester.pumpHarness(harness, view());

      await tester.tap(find.text('Scan now'));
      await tester.pumpAndSettle();

      expect(
        find.text('1 file had tags that could not be read.'),
        findsOneWidget,
      );
      expect(find.text('/music/broken.mp3'), findsNothing);

      await tester.tap(find.text('1 file had tags that could not be read.'));
      await tester.pumpAndSettle();

      expect(find.text('/music/broken.mp3'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAFolderAndroidWillNotHandOver_WhenTheScanReportsIt_ThenTheWayThroughIsOffered',
    (tester) async {
      // A pen drive: mounted where an audio permission does not reach, so the
      // walk finds nothing and reports the folder as one that is not there.
      // True, and not what the owner needs to know.
      final access = FakeLibraryAccess()
        ..readsEverything = false
        ..grantsEverything = true;
      final harnessScanner = ScriptedScanner([
        ScanCompleted(
          catalog: MusicCatalog.empty,
          report: const ScanReport(
            tracks: 0,
            added: 0,
            removed: 0,
            reused: 0,
            unreachableFolders: ['/storage/1A2B-3C4D/Music'],
          ),
        ),
      ]);
      final harness = Harness(
        access: access,
        scanner: harnessScanner,
        settings: InMemorySettingsStore(
          libraryFolders: const ['/storage/1A2B-3C4D/Music'],
        ),
      );
      await harness.read(scanControllerProvider.notifier).scan();

      await tester.pumpHarness(harness, view());

      expect(
        find.text('Android will not hand this folder over'),
        findsOneWidget,
      );

      await tester.tap(find.text('Allow all files'));
      await tester.pumpAndSettle();

      expect(access.everyFolderRequests, 1);
      // And the offer is gone, because there is nothing left to offer: the
      // scan that follows is the folders controller's own flow, exercised
      // where scans are exercised.
      expect(find.text('Allow all files'), findsNothing);
    },
  );

  testWidgets(
    'GivenAllFilesAccessIsGranted_WhenAFolderIsStillUnreachable_ThenTheNextLaunchIsWhatIsAskedFor',
    (tester) async {
      // What the owner reaches by doing what the offer above asked. The
      // permission is granted and the pen drive still reads as a folder that
      // is not there, because Android settled what this run may reach when it
      // started — so the screen says so rather than repeating that the folder
      // was not there.
      final harness = Harness(
        access: FakeLibraryAccess()..readsEverything = true,
        platform: const FakeHostPlatform(isAndroid: true, isLinux: false),
        scanner: ScriptedScanner([
          ScanCompleted(
            catalog: MusicCatalog.empty,
            report: const ScanReport(
              tracks: 0,
              added: 0,
              removed: 0,
              reused: 0,
              unreachableFolders: ['/storage/3F52-7E62/Audioteca'],
            ),
          ),
        ]),
        settings: InMemorySettingsStore(
          libraryFolders: const ['/storage/3F52-7E62/Audioteca'],
        ),
      );
      await harness.read(scanControllerProvider.notifier).scan();

      await tester.pumpHarness(harness, view());

      expect(find.text('Orpheus already reads every folder'), findsOneWidget);
      expect(
        find.textContaining('close Orpheus, open it again, and scan'),
        findsOneWidget,
      );
      // And not the offer, which has nothing left to offer.
      expect(find.text('Allow all files'), findsNothing);
    },
  );

  /// Asserts that [words] carry the error icon beside them, before them on
  /// their line and unread by a screen reader, which reads the words.
  void expectIconBeside(WidgetTester tester, Finder words) {
    final line = find.ancestor(of: words, matching: find.byType(Row)).first;
    final icon = find.descendant(
      of: line,
      matching: find.byIcon(Icons.error_outline),
    );
    expect(icon, findsOneWidget);

    final iconBox = tester.getRect(icon);
    final wordsBox = tester.getRect(words);
    expect(iconBox.right, lessThanOrEqualTo(wordsBox.left));
    // On the words' first line, not floating beside a paragraph.
    expect(iconBox.top, lessThan(wordsBox.top + iconBox.height));
    expect(
      tester
          .widget<ExcludeSemantics>(
            find
                .ancestor(of: icon, matching: find.byType(ExcludeSemantics))
                .first,
          )
          .excluding,
      isTrue,
    );
  }

  testWidgets(
    'GivenAFolderThatCouldNotBeRead_WhenTheReportIsDrawn_ThenItCarriesAnIconBesideItsWords',
    (tester) async {
      // A failure is never told by colour alone.
      final harness = Harness(
        scanner: ScriptedScanner([
          ScanCompleted(
            catalog: MusicCatalog.empty,
            report: const ScanReport(
              tracks: 0,
              added: 0,
              removed: 0,
              reused: 0,
              unreachableFolders: ['/music'],
            ),
          ),
        ]),
        settings: InMemorySettingsStore(libraryFolders: const ['/music']),
      );
      await harness.read(scanControllerProvider.notifier).scan();

      await tester.pumpHarness(harness, view());

      expectIconBeside(tester, find.text('This folder was not there: /music'));
    },
  );

  testWidgets(
    'GivenAScanThatCouldNotRun_WhenTheScreenIsDrawn_ThenItsCardCarriesAnIconBesideItsWords',
    (tester) async {
      final harness = Harness(
        access: FakeLibraryAccess(LibraryAccessDecision.denied),
        settings: InMemorySettingsStore(libraryFolders: const ['/music']),
      );
      await harness.read(scanControllerProvider.notifier).scan();

      await tester.pumpHarness(harness, view());

      final words = find.descendant(
        of: find.byType(Card),
        matching: find.text(
          lookupAppLocalizations(const Locale('en')).failurePermissionDenied,
        ),
      );
      expect(words, findsOneWidget);
      expectIconBeside(tester, words);
    },
  );

  testWidgets(
    'GivenTheScanFailureCard_WhenItIsDrawnInEitherTheme_ThenItsIconIsToldFromTheCard',
    (tester) async {
      final harness = Harness(
        access: FakeLibraryAccess(LibraryAccessDecision.denied),
        settings: InMemorySettingsStore(libraryFolders: const ['/music']),
      );
      await harness.read(scanControllerProvider.notifier).scan();

      for (final (name, theme) in [
        ('light', AppTheme.light),
        ('dark', AppTheme.dark),
      ]) {
        await tester.pumpHarness(harness, Theme(data: theme, child: view()));

        final card = find.byType(Card);
        // The tone the card is drawn in: its Material's.
        final drawn = tester
            .widget<Material>(
              find.descendant(of: card, matching: find.byType(Material)).first,
            )
            .color!;
        expect(drawn.a, 1, reason: '$name: an opaque tone, the one that shows');
        final icon = tester.widget<Icon>(
          find.descendant(of: card, matching: find.byIcon(Icons.error_outline)),
        );
        final words = tester.widget<Text>(
          find.descendant(
            of: card,
            matching: find.text(
              lookupAppLocalizations(const Locale('en'))
                  .failurePermissionDenied,
            ),
          ),
        );

        expect(
          contrast(icon.color!, drawn),
          greaterThanOrEqualTo(3),
          reason: '$name: the icon on the card',
        );
        expect(
          contrast(words.style!.color!, drawn),
          greaterThanOrEqualTo(4.5),
          reason: '$name: the words on the card',
        );
      }
    },
  );

  testWidgets(
    'GivenTheAndroidPermissionCard_WhenItIsDrawn_ThenItsButtonIsAtLeast48High',
    (tester) async {
      final harness = Harness(
        access: FakeLibraryAccess()
          ..readsEverything = false
          ..grantsEverything = true,
        platform: const FakeHostPlatform(isAndroid: true, isLinux: false),
        scanner: ScriptedScanner([
          ScanCompleted(
            catalog: MusicCatalog.empty,
            report: const ScanReport(
              tracks: 0,
              added: 0,
              removed: 0,
              reused: 0,
              unreachableFolders: ['/storage/1A2B-3C4D/Music'],
            ),
          ),
        ]),
        settings: InMemorySettingsStore(
          libraryFolders: const ['/storage/1A2B-3C4D/Music'],
        ),
      );
      await harness.read(scanControllerProvider.notifier).scan();

      await tester.pumpHarness(harness, view(), window: phoneWindow);

      final button = tester.getSize(
        find.widgetWithText(FilledButton, 'Allow all files'),
      );
      expect(button.height, greaterThanOrEqualTo(BifrostSizes.minTarget));
      expect(button.width, greaterThanOrEqualTo(BifrostSizes.minTarget));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'GivenEveryFolderIsAlreadyReadable_WhenAFolderIsUnreachable_ThenNoPermissionIsOffered',
    (tester) async {
      // A desktop: the folder is simply not there, a button to grant what
      // needs no granting would be a button that reports nothing happened,
      // and nothing here is about how Android mounts anything.
      final harness = Harness(
        scanner: ScriptedScanner([
          ScanCompleted(
            catalog: MusicCatalog.empty,
            report: const ScanReport(
              tracks: 0,
              added: 0,
              removed: 0,
              reused: 0,
              unreachableFolders: ['/music'],
            ),
          ),
        ]),
        settings: InMemorySettingsStore(libraryFolders: const ['/music']),
      );
      await harness.read(scanControllerProvider.notifier).scan();

      await tester.pumpHarness(harness, view());

      expect(find.textContaining('/music'), findsWidgets);
      expect(find.text('Allow all files'), findsNothing);
      expect(find.text('Orpheus already reads every folder'), findsNothing);
    },
  );

  // A question left without an answer is a no, however it was left: by the
  // window around it, by back, or on a phone by its sheet dragged away.
  for (final how in Leaving.values) {
    testWidgets(
      'GivenTheRemoveQuestionOnAPhone_WhenItIsLeftBy${how.name[0].toUpperCase()}${how.name.substring(1)}_ThenTheFolderStays',
      (tester) async {
        final harness = Harness(
          settings: InMemorySettingsStore(libraryFolders: const ['/music']),
        );
        await tester.pumpHarness(harness, view(), window: questionPhoneWindow);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        await leaveQuestion(tester, how, title: 'Remove this folder?');

        expect(harness.read(libraryFoldersControllerProvider), ['/music']);
        expect(find.text('/music'), findsOneWidget);
      },
    );
  }
}

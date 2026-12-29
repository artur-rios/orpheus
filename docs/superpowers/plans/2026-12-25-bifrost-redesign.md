# Orpheus on Bifrost Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild Orpheus' look, logo and icons on Bifrost without changing a flow, a text or a Key, and end with a pull request that shows before and after.

**Architecture:** Orpheus takes `bifrost_ui` as a git dependency. `AppTheme.light` and `AppTheme.dark` become Bifrost's themes with Orpheus' rose accent, and `AppSpacing` / `AppRadius` give way to Bifrost's tokens. `ShellScreen` moves onto `BifrostScaffold`: the five destinations in its bar, rail or sidebar, the page in its floating panel, and the scan strip with the playback bar in its `footer` (new in Bifrost 0.3.0). The pushed pages (the player, statistics, the story, the two autofill pages) keep their own `Scaffold` and are restyled through the theme; the dialogs open through Bifrost, so they become sheets and full-screen forms on a phone. The icons are copied from Bifrost's rendered set, which replaces `packaging/icon/make_icon.py`. A screenshot harness outside `test/` captures every state before and after.

**Tech Stack:** Flutter 3.50.1 (Linux, Windows, Android), `material_ui`, Riverpod, `bifrost_ui` 0.3.0 (pinned by commit until it is tagged).

**Spec:** `docs/superpowers/specs/2026-12-24-bifrost-design.md` in the bifrost repository (`/home/dev/repositories/bifrost`): "Breakpoints and how layouts adapt", "Components", "Theme switch", "Logo family", "Icon pipeline", "Rollout after the pilot" (Orpheus' row). How an app adopts Bifrost: `docs/adopting.md`, `docs/components.md`, `docs/layout.md`, `docs/tokens.md`, `docs/logos.md` there, read at the commit this plan pins (`git -C /home/dev/repositories/bifrost show <commit>:docs/adopting.md`): the checkout may be on another branch. **The survey of this app** (rules, every screen and state, every typed value, every finder the tests use, the icon files), with `path:line` references: `/home/dev/repositories/.superpowers/pilot/orpheus/survey.md`. Read the sections your task names before you open the code. Worked examples: `/home/dev/repositories/fortuna-ui` on `feature/bifrost-redesign` (an app with a shell: `lib/app/shell/`, `tool/screenshots/`, `test/platform/shells_test.dart`, `test/support/icon_fingerprints.dart`) and `/home/dev/repositories/cerberus-ui` on the branch of the same name (`tool/screenshots/`, `lib/shared/widgets/brand.dart`).

Work happens in `/home/dev/repositories/orpheus` on branch `feature/bifrost-redesign` from `develop`.

## Decisions this plan makes

1. **The shell is `BifrostScaffold` with Bifrost's own window classes**: bottom bar under 600 px, rail with labels under the icons from 600, sidebar with labels and the brand from 1024. Today's rail is icons only from 600 and gets its labels at 1024 and its extended form at 1440; `Breakpoint.showsNavigationLabels` and `usesExtendedNavigation` are removed with their two tests, and `Breakpoint` stays for the app's own content decisions. Reason: the brand is the only place the logo shows in the app, and with today's mapping it would never show in the default 1280 px window.
2. **The scan strip, the playback notices and the playback bar are the shell's `footer`**: above the navigation bar on a phone, a floating panel across the window from 600 px. The bar keeps its 72 px, its controls and their order.
3. **Pushed pages are plain pages**: their own `Scaffold` on `BifrostColors.background`, their own `AppBar`, their present column widths. No panel, no second shell.
4. **The sleeve on the player goes flat** (Bifrost: flat by tone, only floating things cast a shadow); its corner is a token.
5. **The sound bars are drawn in the accent alone.** Today they run from `primary` to `tertiary`; in Bifrost's scheme `tertiary` is the informational blue, which is a meaning, not a decoration.
6. **The story cards keep their rule** (the accent's hue turned 47° per card, lightness pinned): they are Orpheus' own artwork and an exported image. Their colours now start from rose, and their text is set in Geist.
7. **The theme choice stays the dropdown it is**, with its three texts.
8. **Dialogs**: a confirmation is a bottom sheet on a phone; preferences, the tag editors, restore, the about-exports table, the field chooser, the playlist name, add-to-playlist and the update prompt are full-screen forms on a phone and centred dialogs from 600 px. Leaving one without choosing means what it means today.
9. **Icons**: Bifrost's Orpheus mark (the lyre arc with sound bars on the near-black tile) replaces the blue lyre everywhere the app ships an icon, the notification icon included; `make_icon.py` and its 1024 px master are removed. Not in this pull request: the docs site's favicon and navbar logo (`docs/site/`), and Android's launch-screen colours.
10. **Orpheus' own artwork measures stay named constants where they are**: cover sides, the 72 px bar, the sound bars' geometry, the transport's icon sizes, the grid's extent, the letter bar. Spacing and radii come from Bifrost's tokens.

## Global Constraints

- Look only: no data, flow or behaviour change. No new screen, setting, destination or shortcut. `lib/features/*/{domain,data,application}`, `lib/core/di/`, `lib/core/settings/`, `lib/core/l10n/`, `lib/main.dart` are not touched, apart from an import a removed file forces.
- Both ARB catalogs stay byte-identical; no key is added (`test/core/l10n/catalog_parity_test.dart`). The brand's word is the existing `appTitle`. The only new strings allowed are the ones Bifrost's or Material's own widgets carry, listed in the pull request.
- Every widget Key stays (survey §6 lists the 12 sites), on the same kind of widget where a test reads the widget. Tests find many widgets by type, icon and tooltip (survey §6: the lists): those types, icons and tooltips stay. An existing test changes only where it asserted the look or the structure a decision above replaces; each change is named in the task's report with its reason, and no assertion is weakened.
- The one rule (`docs/adopting.md`): no `Color(0x`, `Colors.`, `ButtonStyle(`, `Theme(data:` or `ThemeData` override in `lib/`, and no `styleFrom` except the destructive button `adopting.md` allows and the story's button in `StoryPalette`'s colours. Colours from `Theme.of(context)` / `BifrostColors.of(context)`; spacing, radii and sizes from `BifrostSpace`, `BifrostRadius`, `BifrostSizes`; monospace text is `BifrostTextStyles.mono`. `test/core/theme/no_colour_literal_test.dart` keeps passing with its pattern unchanged. A look problem every app would have is reported for Bifrost, not patched here.
- The repository's rules hold (survey §1): feature layers, nothing outward built outside `lib/core/di/providers.dart`, `public_member_api_docs` on every new public member, `require_trailing_commas`, Given-When-Then test names, tests mirror the source tree and put back what they change (they share an isolate in the bundles).
- Not touched: `yggdrasil.yml`, `ci/`, `tools/`, `Dockerfile`, `.github/`, `renovate.json`, `docs/site/`, `packaging/linux/`, `packaging/windows/` (one comment line about the icon's source excepted), the Android manifest and Gradle files (`ci/permissions.sh` pins the APK's exact permission set), the Linux and Windows runners' code, `pubspec.yaml`'s `version` and `environment`. `pubspec.lock` is committed with the new dependency.
- The application id `io.github.artur_rios.orpheus`, the binary name `orpheus`, the notification channel id and the resource name `drawable/ic_notification` do not change.
- The dependency is Bifrost's GitHub mirror, `https://github.com/artur-rios/bifrost.git`, path `packages/bifrost_ui`, `ref:` the full commit the ledger names as the head of Bifrost's `feature/shell-footer`, with the comment `# 0.3.0 once it is tagged`.
- Tests first. `flutter test` cannot run on this machine itself (its build needs GTK): every test command runs through `/home/dev/repositories/.superpowers/pilot/orpheus/in-container.sh`, for example `in-container.sh flutter test test/features/shell`. **The gate** is `in-container.sh sh tools/verify.sh --no-build` (pub get, the analyzer, the whole suite in bundles: about a minute and a half; 2,300 tests pass and 9 are skipped on `develop`). `flutter analyze` and `dart format` also run on the machine itself (`~/sdk/flutter/bin`). Never two runs at once (6 CPUs and 8 GB for everything). The `linux` check with its release builds is run once by the controller at the end.
- Commits: lowercase Conventional Commits, subject at most 50 characters, body wrapped at 72 saying why, authored as the owner, no trailer. No release, no merge, no push by a task.

## Review Focus

1. A window that crosses 600 px or 1024 px while a search term is typed, songs are selected and a song plays: the term, the selection, the list's scroll position and the playback bar's state are kept, and opening the player over the shell raises no "Multiple widgets used the same GlobalKey". Test in Task 3.
2. A snack bar after a playlist action, with the scan strip, the playback bar and (on a phone) the navigation bar all showing: it floats above the whole bottom stack and never covers the transport. Test in Task 3.
3. A 360 × 640 phone with text at twice its size: the playback bar, the selection bar, the player page and every sheet show no overflow, and what does not fit is reached by scrolling. Tests in Tasks 3, 4, 6 and 8.
4. Dark chosen in the app on a light system, and the reverse: the ground, the panels, the footer, the pushed pages, every dialog and sheet, the update prompt (a `DialogRoute` pushed with captured themes) and the search sheet all follow the app's choice. Tests in Tasks 3 and 8.
5. A dialog left without choosing on a phone, by the barrier, the back button or a drag on the sheet: removing a folder, deleting a playlist and stopping a batch still mean *no*; restore stays impossible to dismiss while it works; unsaved tag edits are treated as today. Test in Task 8.

---

### Task 1: Screenshot harness and the "before" set

**Files:**
- Create: `tool/screenshots/capture_test.dart`, `tool/screenshots/screens.dart`, `tool/screenshots/screenshot_support.dart`
- Read first: survey §10 and §5; cerberus-ui's three files of the same names; `test/support/test_container.dart`, `pump.dart`, `entries.dart`, `fakes.dart`, `batch_autofill_fixtures.dart` here

**Interfaces:**
- Produces: `in-container.sh flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=<name>` writes `build/screenshots/<name>/<screen>_<theme>_<width>.png`, plus `overflows.txt` and `exceptions.txt` there only when a capture reported one. Later tasks run it with `SHOTS=after` and add no screen without saying so.

- [ ] **Step 1: The fixture.** One realistic library built in code from `entry(...)`: about 8 artists, 14 albums and 120 songs across 6 genres, with long and short names and one name long enough to be cut; covers painted in code (a flat colour with a simple shape per album, encoded as PNG and put in `harness.covers`), two albums without a cover; two playlists of the owner's and the auto playlists on; a play history that fills the statistics and a story of at least four cards; lyrics (synced) for the playing song; a scripted energy for the sound bars.
- [ ] **Step 2: The screen list.** Each pumped through the real `OrpheusApp` in an `UncontrolledProviderScope` over a `Harness` (as `test/features/shell/presentation/shell_screen_test.dart:257` does), in English, with reduced motion on, at 360 × 760, 768 × 1024 and 1440 × 900, light and dark through the stored theme mode (`InMemorySettingsStore(themeMode:)`), the platform brightness set to the opposite. With a song playing unless the name says otherwise: `music-artists`, `music-albums-grid`, `music-album` (inside a record), `music-songs-selected` (three songs selected), `music-empty` (no library, nothing playing), `music-menu` (a row's menu open), `search` (a term with results), `search-none`, `genres`, `playlists`, `playlists-grid`, `playlist` (the owner's, with drag handles), `queue`, `queue-empty` (nothing playing), `folders` (two folders and a scan report), `folders-none`, `scanning` (music with the scan strip reading), `resume` (the bar's resume prompt), `skipped` (the bar's skipped notice), `player`, `player-lyrics`, `statistics`, `statistics-empty`, `story`, `autofill` (reviewing a match), `batch-autofill` (running), `preferences`, `restore` (the choices), `edit-tags`, `edit-many-tags`, `about-exports`, `confirm` (removing a folder), `playlist-name`, `add-to-playlist`, `update` (available), `update-command` (the failure that shows a command). 36 states. One the fakes cannot reach is reported, not dropped silently. `NowPlayingScreen` keeps a static "open" flag: each capture tears its tree down.
- [ ] **Step 3: The support**, as cerberus-ui's: the Material icon font loaded so no icon is a box (and, from Task 2, Bifrost's fonts); device pixel ratio 1; images decoded inside `runAsync`; overflow and exception reports collected per capture; a stale PNG deleted before its capture; every binding override restored. The harness changes nothing under `lib/`; `tools/test_bundles.dart` reads `test/` only, so the bundles skip it.
- [ ] **Step 4: Run it on the untouched app** with `SHOTS=before`. Expected: 36 × 2 × 3 = 216 PNGs. An overflow the old app already has is recorded, not fixed. Copy the set to `/home/dev/repositories/.superpowers/pilot/orpheus/before/`. Open six of them (a phone, a tablet and a desktop one in each theme) and say what they show.
- [ ] **Step 5: Gate.** Expected: exit 0 (the analyzer covers `tool/`).
- [ ] **Step 6: Commit** `test: add a screenshot harness`.

### Task 2: Depend on Bifrost, swap the theme and the tokens

**Files:**
- Modify: `pubspec.yaml`, `pubspec.lock`, `lib/core/theme/app_theme.dart`, every file that uses `AppSpacing` or `AppRadius` (survey §3: 265 and 6 uses), `tool/screenshots/screenshot_support.dart` (Bifrost's fonts through `package:bifrost_ui/testing.dart`)
- Delete: `lib/core/theme/app_spacing.dart` and its test if it has one
- Test: `test/core/theme/app_theme_test.dart` (create or extend)

**Interfaces:**
- Produces: `AppTheme.light` and `AppTheme.dark` keep their names and type (46 test files and `test/support/pump.dart` use them), built by Bifrost with `BifrostAccents.orpheus` as `docs/adopting.md` §2 shows. The seed and every component theme of the app's own are removed.

- [ ] **Step 1: Failing tests:** `GivenTheLightTheme_WhenItsSchemeIsRead_ThenThePrimaryIsOrpheusRose` (`AppTheme.light.colorScheme.primary == BifrostAccents.orpheus.light`), the dark twin, `GivenEitherTheme_WhenItsTextIsRead_ThenTheFamilyIsGeist`.
- [ ] **Step 2: Run them.** Expected: FAIL (no `bifrost_ui`).
- [ ] **Step 3: The dependency** as Global Constraints pin it, then `flutter pub get`. **The theme:** the two themes from Bifrost and nothing else in the file.
- [ ] **Step 4: The tokens**, as a commit of its own that changes no pixel by itself beyond the values below: `AppSpacing.xs/sm/md/lg/xl` become `BifrostSpace.s4/s8/s16/s24/s32`; `AppSpacing.xxl` (48, five uses) becomes the token that fits each use (`BifrostSizes.minTarget` where it sizes a target or a button's height, `BifrostSpace.s40` or `s56` where it is space or an empty state's icon: say which and why); `AppRadius` becomes `BifrostRadius.field`, `.card`, `.cover` or `.dialog` by what the shape is. The file is deleted.
- [ ] **Step 5: Run the tests, then the gate.** Tests that compare against `AppTheme.light.colorScheme` (survey §6, "assert the old look") follow the new scheme by themselves; one that pinned a hue or a number of the old seed is updated and named. Run the capture with `SHOTS=after`: no overflow or exception that "before" did not have; say what differs.
- [ ] **Step 6: Commits** `build: depend on bifrost`, `feat: take bifrost's theme`, `refactor: take spacing from bifrost's tokens`.

### Task 3: The shell, the footer and the page bar

**Files:**
- Modify: `lib/features/shell/presentation/shell_screen.dart`, `shell_navigation.dart`, `playback_bar.dart`, `lib/features/library/presentation/scan_strip.dart`, `lib/features/playback/presentation/music_library_view.dart` (`musicAreaPadding`), `lib/core/theme/breakpoints.dart`
- Create: `lib/features/shell/presentation/brand.dart`
- Test: `test/features/shell/presentation/shell_screen_test.dart`, `playback_bar_test.dart`, `test/core/theme/breakpoints_test.dart`, `test/features/autofill/presentation/batch_autofill_indicator_test.dart` (only what its width cases need), `test/features/shell/presentation/brand_test.dart` (create)
- Read first: survey §4, §9 (first six rows) and §6 (finders); `docs/components.md` "BifrostScaffold" and "When a screen owns its bar"; `docs/layout.md`

**Interfaces:**
- Produces: `ShellScreen` builds one `BifrostScaffold`: `destinations` from `ShellDestination.values` with today's icons and labels, `selectedIndex` and `onDestinationSelected` on `shellControllerProvider`, `appBar` an `AppBar` with today's title and actions, `brand: const OrpheusBrand()`, `footer` the scan strip, the notices and the playback bar, `body` the content. `OrpheusBrand` (`lib/features/shell/presentation/brand.dart`) shows `appTitle`; Task 9 adds the mark before it.

- [ ] **Step 1: Failing tests** (new ones; the existing ones are met in Step 3):
  - `GivenADesktopWindow_WhenTheShellIsDrawn_ThenTheRailContentAndPlaybackBarAreThreePanelsOnTheGround`: at 1280 × 820 there are three `BifrostPanel`s; the playback bar's is under the other two and as wide as both; the scaffold's ground is `BifrostColors.ground`.
  - `GivenAPhone_WhenTheShellIsDrawn_ThenThePlaybackBarSitsAboveTheNavigationBar` (411 × 820), with the scan strip above it while a scan runs.
  - `GivenATabletWidth_WhenTheShellIsDrawn_ThenTheRailShowsItsLabels` (800 px), and `GivenTheDefaultWindow_WhenTheShellIsDrawn_ThenTheSidebarShowsTheBrand` (1280 px: `OrpheusBrand` is found once, and the five labels beside their icons).
  - Review Focus 1: `GivenASearchASelectionAndASongPlaying_WhenTheWindowCrossesABoundary_ThenAllThreeAreKept` (1280 → 500 → 1280 and 1280 → 800), and `GivenTheShell_WhenThePlayerOpensOverIt_ThenNoKeyIsUsedTwice`.
  - Review Focus 2: `GivenTheBottomStack_WhenASnackBarIsShown_ThenItFloatsAboveIt` at 411 and at 1280.
  - Review Focus 3: `GivenASmallPhoneWithLargeText_WhenASongPlays_ThenThePlaybackBarDoesNotOverflow` (360 × 640, text scale 2).
  - Review Focus 4 for the shell: `GivenDarkChosenOnALightSystem_WhenTheShellIsDrawn_ThenGroundPanelsAndFooterAreDark`, pumped through `OrpheusApp`.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** `ShellNavigationRail` and `ShellNavigationBar` go (the shell draws Material's own); the icon and label of each destination stay in `shell_navigation.dart`. The seven finders by those two types in `shell_screen_test.dart` become `NavigationRail` / `NavigationBar`, each with the same assertion as before. `Breakpoint.showsNavigationLabels` and `usesExtendedNavigation` are removed with their two tests in `breakpoints_test.dart` (Decision 1); every other tier test stays. The app bar's title, the search field (its widths stay), the phone's search button and sheet, the batch-autofill indicator, statistics and preferences keep their order, icons and tooltips; the bar takes the shell's page-bar look. The two dividers the old shell drew go: the shell separates its parts. The playback bar and the scan strip paint no background of their own (the footer's surface is behind them); the notices keep their error tone. The content is padded by `context.bifrostPageInset` in place of `musicAreaPadding`'s 16 / 24, in every destination and in search. `_ShellWithBack`, `MediaSessionNamesScope`, the listener that opens the player and `UpdatePromptScope` are not touched.
- [ ] **Step 4: Run the shell's, the playback bar's, the breakpoints' and the indicator's tests, then the gate.** `batch_autofill_indicator_test.dart:208-265` pins that the title keeps 144 px and is not overlapped at given widths: it must still hold in the new bar; if the display title's size makes a case impossible, say so with the numbers and do not edit the test.
- [ ] **Step 5: Capture** `SHOTS=after`; open `music-artists`, `scanning` and `skipped` at the three widths in both themes and say how they read.
- [ ] **Step 6: Commits** `feat: move the shell onto bifrost`, `feat: put the playback bar in the shell's footer`.

### Task 4: The music area, genres, search and the queue

**Files:**
- Modify: under `lib/features/playback/presentation/`: `music_library_view.dart`, `music_browser.dart`, `music_rows.dart`, `letter_bar.dart`, `genres_view.dart`, `search_results_view.dart`, `queue_view.dart`, `album_art.dart` (the list and grid covers only); `lib/features/shell/presentation/async_state_view.dart`
- Test: the files that mirror them under `test/`
- Read first: survey §5 (Music, Genres, Search, Queue), §3 (rows 18 to 23, 29), §9 (grid, selection, letter bar); `docs/components.md` ("What the theme covers": lists and selection, cards; the state views)

- [ ] **Step 1: Failing tests:** `GivenTheLibraryIsLoading/Failed/Empty_WhenTheAreaIsDrawn_ThenBifrostsStateViewShows` where the app's state has a title and a message a Bifrost state view can carry unchanged (else the app's widget stays, drawn from tokens: say which); `GivenSongsAreSelected_WhenTheRowsAreDrawn_ThenASelectedRowIsToldByMoreThanColour` (the checkbox is checked and the row's tone is `BifrostColors.container`); `GivenAGridOfRecords_WhenItIsDrawn_ThenEachCoverHasBifrostsCoverCorner` (`BifrostRadius.cover`); Review Focus 3 for the selection bar (360 × 640, text scale 2: no overflow).
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement**, screen by screen, through the theme: rows, cards, the layout and view switches, the breadcrumb, menus (`MenuAnchor` stays), the letter bar and its bubble (a floating thing: it keeps an elevation, from the theme), the selection bar, empty and failure states, the queue's playing and skipped rows (struck through stays; colours from tokens). Typed `TextStyle`s take their size and weight from the text theme; `colorScheme.*` reads that have a `BifrostColors` name (`muted`, `border`, `container`, `error`) use it. Every touch target is at least 48 px on Android (rows' trailing buttons, the letter bar's reach is its own gesture and stays).
- [ ] **Step 4: Run the area's tests, then the gate.** The layout tests of `music_library_controls_test.dart` (one row on a desktop, two on a phone) must still hold.
- [ ] **Step 5: Capture and look** at `music-albums-grid`, `music-songs-selected`, `music-menu`, `search`, `genres`, `queue` in both themes at three widths.
- [ ] **Step 6: Commits** by area: `feat: restyle the music area`, `feat: restyle genres, search and the queue`.

### Task 5: Playlists, folders and the scan strip

**Files:**
- Modify: `lib/features/playlists/presentation/*.dart` (not the dialogs: `playlist_name_dialog.dart`, `add_to_playlist.dart` are Task 8), `lib/features/library/presentation/library_folders_view.dart`, `scan_strip.dart`
- Test: the files that mirror them
- Read first: survey §5 (Playlists, Playlist, Folders, Scan strip), §9 (drag-to-reorder)

- [ ] **Step 1: Failing tests:** `GivenNoPlaylists_WhenTheViewIsDrawn_ThenBifrostsEmptyStateShows` (or the app's own from tokens, as Task 4 decided for its kind); `GivenAFolderThatCouldNotBeRead_WhenTheReportIsDrawn_ThenItCarriesAnIconBesideItsWords` (a failure is never told by colour alone); `GivenAPlaylist_WhenATrackIsDragged_ThenItMovesAsBefore` stays green untouched (it is the existing drag test: name it in the report); `GivenTheAndroidPermissionCard_WhenItIsDrawn_ThenItsButtonIsAtLeast48High`.
- [ ] **Step 2: Run them.** Expected: FAIL for the new ones.
- [ ] **Step 3: Implement** through the theme: the playlists' rows and tiles, the auto section, covers (`PlaylistCover`'s mosaic keeps its sizes: `playlist_cover_test.dart:74,88`), the playlist's header and rows with their drag handles, folder rows, the last-scan line, the scan report, the permission card, the scan strip (its idle size stays zero: `scan_strip_test.dart:34,69`). Snack bars shown by the playlist actions become `BifrostToast` where that is the same thing (a message, at most one action); the tests that find `SnackBar` must still find one.
- [ ] **Step 4: Run the tests, then the gate.**
- [ ] **Step 5: Capture and look** at `playlists`, `playlists-grid`, `playlist`, `folders`, `folders-none`, `scanning`.
- [ ] **Step 6: Commits** `feat: restyle playlists`, `feat: restyle folders and the scan strip`.

### Task 6: The player, the lyrics and the sound bars

**Files:**
- Modify: `lib/features/playback/presentation/now_playing_screen.dart`, `sound_bars.dart`, `album_art.dart` (`RaisedAlbumArt`), `sliding_text.dart` if it types a style, `lib/features/lyrics/presentation/lyrics_view.dart`
- Test: the files that mirror them
- Read first: survey §4 ("Now playing"), §3 (rows 9 to 17, 22), §9 (player, sound bars, sleeve, lyrics)

- [ ] **Step 1: Failing tests:** `GivenThePlayer_WhenItIsDrawn_ThenItsSlidersTakeTheThemesLook` (no `SliderTheme` of the page's own above the two `Slider`s); `GivenTheSleeve_WhenItIsDrawn_ThenItCastsNoShadowAndHasATokenCorner` (`RaisedAlbumArt` stays a type: three tests find it); `GivenTheSoundBars_WhenTheyArePainted_ThenEveryBarIsTheAccent` (the painter's two colours are both `colorScheme.primary`); `GivenThePlayerInDark_WhenOpenedOverALightSystem_ThenItsPageIsDark` (Review Focus 4, through `OrpheusApp`); Review Focus 3: `GivenASmallPhoneWithLargeText_WhenThePlayerIsOpen_ThenNothingOverflowsAndTheTransportIsReachedByScrolling`.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement** Decisions 3, 4 and 5: the page on `BifrostColors.background` with its own `AppBar`; the local `SliderTheme` removed; the sleeve flat with `BifrostRadius.card`; the bars in the accent, their alpha by level as today; the repeat and lyrics toggles told by more than colour (the filled icon they already swap to stays; check it does); the lyrics' active line in the accent at weight 600 as today (`lyrics_view_test.dart:129-150` pins `colorScheme.primary`), the others in `muted`; the "no lyrics" note from tokens. Transport sizes, the cover's sizing rule and the column widths stay.
- [ ] **Step 4: Run the tests, then the gate.**
- [ ] **Step 5: Capture and look** at `player` and `player-lyrics` in both themes at three widths; check the seek slider's thumb and filled part are told from the track in both.
- [ ] **Step 6: Commits** `feat: restyle the player`, `feat: restyle the lyrics`.

### Task 7: Statistics, the story and the autofill pages

**Files:**
- Modify: `lib/features/stats/presentation/*.dart`, `lib/core/theme/story_palette.dart` (only if it types a colour the scheme now gives), `lib/features/autofill/presentation/autofill_screen.dart`, `batch_autofill_screen.dart`, `batch_autofill_indicator.dart`
- Test: the files that mirror them; `test/core/theme/story_palette_test.dart`
- Read first: survey §5 (Statistics, Story, Autofill, Batch autofill), §3 (rows 4, 24, 25), §9 (story cards)

- [ ] **Step 1: Failing tests:** `GivenAnyCardInEitherTheme_WhenItsTextIsDrawn_ThenItIsReadableOnBothEndsOfTheGradient` already exists for the light theme: add the dark scheme's twin and, for both, the story's button (its label against its fill at 4.5:1); `GivenTheStatistics_WhenNothingIsCounted_ThenBifrostsEmptyStateShows` (or the app's own from tokens); `GivenAMatchUnderReview_WhenTheAutofillPageIsDrawn_ThenAFieldThatWillChangeIsToldByMoreThanColour`; `GivenABatchThatNeedsTheOwner_WhenThePageIsDrawn_ThenThatRowCarriesAnIconAndWords`.
- [ ] **Step 2: Run them.** Expected: FAIL for the new ones. `story_palette_test.dart`'s hue test follows `AppTheme.light.colorScheme.primary` by itself; if a contrast bound fails with the rose accent, adjust the pinned lightness inside `StoryPalette` (not the bound) and say so.
- [ ] **Step 3: Implement** Decisions 3 and 6: statistics' cards and rankings through the theme; the story's page keeps the card's colour as its ground and its `styleFrom` in story colours; the exported card (`RepaintBoundary`) keeps its layout; the two autofill pages as plain pages, their states, menus and lists through the theme; the indicator's badge from tokens.
- [ ] **Step 4: Run the tests, then the gate.**
- [ ] **Step 5: Capture and look** at `statistics`, `statistics-empty`, `story`, `autofill`, `batch-autofill`.
- [ ] **Step 6: Commits** `feat: restyle statistics and the story`, `feat: restyle the autofill pages`.

### Task 8: Dialogs and sheets

**Files:**
- Modify: `lib/features/shell/presentation/confirmation_dialog.dart`, `preferences_dialog.dart`, `lib/features/tag_editor/presentation/edit_tags_dialog.dart`, `edit_many_tags_dialog.dart`, `edit_tags_launcher.dart`, `tag_edit_messages.dart`, `lib/features/data_export/presentation/restore_screen.dart`, `about_exports_dialog.dart` and the "Your data" tiles, `lib/features/autofill/presentation/autofill_fields_dialog.dart`, `lib/features/playlists/presentation/playlist_name_dialog.dart`, `add_to_playlist.dart`, `lib/features/updates/presentation/update_prompt.dart`, the search sheet in `shell_screen.dart`
- Test: the files that mirror them
- Read first: survey §5 (overlay counts and sites), §9 (dialogs, confirmation, snackbars, update prompt, theme choice); `docs/components.md` "showBifrostDialog, showBifrostDialogRoute and BifrostDialogLayout" and "BifrostToast"

- [ ] **Step 1: Failing tests:**
  - Review Focus 5: for `ConfirmationDialog.ask` at 360 × 760, left by the barrier, by the back button and by a drag: the answer is *no* (the folder is still there); the same three for deleting a playlist and stopping a batch through their real call sites.
  - `GivenAPhone_WhenPreferencesOpen_ThenItIsAFullScreenFormWithItsCloseAction`, and the same for the two tag editors, restore (which still cannot be dismissed while it reads or restores), about-exports, the field chooser, the playlist name and add-to-playlist; `GivenADesktop_WhenEachOpens_ThenItIsACentredDialogNoWiderThanBifrostsDialogMax`.
  - `GivenTheUpdatePrompt_WhenItIsPushedInDarkOverALightSystem_ThenItIsDark` (Review Focus 4), and `GivenTheFailureThatShowsACommand_WhenItIsDrawn_ThenTheCommandIsSetInBifrostsMono`.
  - `GivenAnErrorInADialog_WhenItIsDrawn_ThenItCarriesAnIconBesideItsWords` for the tag editors' and restore's failure lines (survey §3 row 28).
  - Review Focus 3: restore's choices and the tag editor at 360 × 640 with text at twice its size.
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement** Decision 8 with `showBifrostDialog` (confirmations; the destructive button styled as `adopting.md` allows) and `showBifrostDialogRoute` + `BifrostDialogLayout` (the rest). The three hand-built `Dialog.fullscreen` forms give way to Bifrost's. The typed dialog widths (360 to 520) go: Bifrost sizes a dialog. Titles, fields, their order, the actions' texts and order, `barrierDismissible` and what each result means stay. From 600 px a dialog is still Material's `AlertDialog` (14 finders rely on it); a test that found `Dialog` or `Scaffold` for a phone's full-screen form is moved to what Bifrost builds there, with the same assertion, and named. The theme dropdown and its three items are not touched (Decision 7). The search sheet stays a bottom sheet with its field.
- [ ] **Step 4: Run the tests, then the gate.**
- [ ] **Step 5: Capture and look** at the ten dialog states at 360 and at 1440 in both themes.
- [ ] **Step 6: Commits** `feat: open questions as sheets on a phone`, `feat: open forms full screen on a phone`, `feat: restyle the update prompt`.

### Task 9: Logo, icons and the platform shells

**Files (bifrost, branch `feature/orpheus` cut from `feature/cerberus`):**
- Modify: `logos/logos.json` (Orpheus `render: true`, and a notification icon for it), `tools/icons.mjs` and its tests under `tools/test/`, `docs/logos.md`, `docs/adopting.md` (§6: the notification icon's row), `CHANGELOG.md`
- Create: `logos/orpheus/dist/**` by `npm run icons --prefix tools`

**Files (orpheus):**
- Replace: `android/app/src/main/res/mipmap-*/ic_launcher*.png` (a monochrome layer of its own now), `mipmap-anydpi-v26/ic_launcher.xml`, `values/ic_launcher_background.xml`, the notification icon under the name `ic_notification` (`res/raw/keep.xml` keeps naming it), `windows/runner/resources/app_icon.ico`, `linux/runner/resources/app_icon.png` (256 px)
- Create: `assets/brand/mark.png` with `2.0x/` and `3.0x/`, declared in `pubspec.yaml`; `test/platform/shells_test.dart`, `test/support/icon_fingerprints.dart`
- Delete: `packaging/icon/make_icon.py`, `packaging/icon/orpheus.png`
- Modify: `lib/features/shell/presentation/brand.dart`, `CONTRIBUTING.md` ("The icon" and the layout block's `packaging/icon/` line), the one comment in `packaging/windows/installer.iss`, the comment in `ic_launcher.xml`
- Read first: survey §7 and §8; `docs/logos.md`; fortuna-ui's and cerberus-ui's `test/platform/shells_test.dart`

- [ ] **Step 1 (bifrost): the notification icon in the renderer.** Failing tool tests first: an app marked for one gets `android/res/drawable-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_notification.png` at 24, 36, 48, 72 and 96 px, white on a transparent ground with nothing else (every pixel is white at some alpha), the artwork inside Android's 2 dp margin, drawn from the small artwork (`symbol-small.svg`'s shapes, all white) because it is seen at 24 dp; an app not marked gets none; the contact sheet shows it on a dark and a light strip. Then implement, document (`docs/logos.md`, `adopting.md` §6) and add the changelog line.
- [ ] **Step 2 (bifrost): render Orpheus** (`render: true`), run `FLUTTER_SDK_DIR=~/sdk/flutter bash ci/tools.sh` (exit 0, "generated files are up to date"), look at `logos/orpheus/dist/contact-sheet.png` and say how the mark reads at 16, 24 and 48 px and as the notification icon. Commits `feat: render a notification icon`, `feat: render orpheus's icon set`.
- [ ] **Step 3 (orpheus): failing tests** in `test/platform/shells_test.dart`, as the two sibling apps': each icon file the app carries equals Bifrost's by length and FNV-1a fingerprint (pinned in `test/support/icon_fingerprints.dart`, naming the Bifrost commit; compared byte for byte when a Bifrost checkout sits beside this one, and reported with `markTestSkipped` when not); the adaptive icon names a background, a foreground and a monochrome layer of its own; the manifest still names `@mipmap/ic_launcher` and the media session `drawable/ic_notification`; no file of `make_icon.py`'s remains; the pubspec declares the mark; `OrpheusBrand` draws the mark at 32 px before the name and only the name is read out.
- [ ] **Step 4 (orpheus): copy the files** to the paths above (`adopting.md` §6), remove the generator and its master, show the mark in the brand, rewrite CONTRIBUTING's "The icon" (where the icons come from now, how to refresh them, that the two smallest sizes still have artwork of their own, why the Linux icon sits beside the bundle: that paragraph stays true).
- [ ] **Step 5: Run the tests, then the gate.** The Linux installer still finds `linux/runner/resources/app_icon.png` and the Windows installer `app_icon.ico` (read `tools/build-linux-installer.sh:105-108` and `installer.iss:65`: the names did not change).
- [ ] **Step 6: Commits** `feat: replace the icons with bifrost's set`, `feat: show orpheus's mark in the brand`, `docs: say where the icons come from`.

### Task 10: Documents, changelog and the "after" set

**Files:**
- Modify: `CHANGELOG.md`, `CONTRIBUTING.md` (the guard test's wording, the layout block if a path changed), `docs/requirements/System Requirements Document.md` (FR-UX-08), `docs/initial/Business Rules.md` (BR-26), `docs/requirements/Testing Specification Document.md` (the guard's description), `docs/requirements/Technology Stack Document.md` (`bifrost_ui`), the doc comments of `app_theme.dart` and `no_colour_literal_test.dart`, `README.md` and `docs/images/artists.png`, `docs/images/album.png`
- Read first: survey §1 ("Documentation that describes the look or stack")

- [ ] **Step 1: The documents.** Every sentence that says the colours come from one seed says what is true now (they come from the theme, which is Bifrost's in Orpheus' accent; the guard test still enforces it). Every sentence about the rail and the bar (README, FR-UX-01 to 04) is checked against the new shell and corrected only where it is now false. `docs/site/` is not touched.
- [ ] **Step 2: The README's two pictures** retaken from the harness at their present size (945 × 820, light): two extra captures behind a `--dart-define=README=true` switch, written to `docs/images/`. They are test renders with the real fonts and the fixture library; the README's caption says nothing that this makes false (read it).
- [ ] **Step 3: The changelog**, under `[Unreleased]`, in the file's style (owner-facing prose, wrapped at about 118 columns, Changed before Fixed): the look, the shell's three forms, the playback bar's place, dialogs on a phone, the icons and the notification icon, the story cards' new colours, and each thing the old app did wrong that is now right (only what a test or a capture shows).
- [ ] **Step 4: The final capture** `SHOTS=after` replaces `/home/dev/repositories/.superpowers/pilot/orpheus/after/`: 216 PNGs, no `overflows.txt` or `exceptions.txt` beyond what "before" had. Two facts are checked with the real fonts inside the harness: at 360 × 760 the playback bar's title and its three buttons share the 72 px row without overflow, and at 1280 × 820 the app bar's title, search field and actions share their row.
- [ ] **Step 5: Gate.** Expected: exit 0. The report lists, for the pull request: every existing test changed and why; every new string a Bifrost or Material widget brought; the APK-relevant changes (assets and fonts added); what was not run.
- [ ] **Step 6: Commits** `docs: say the colours come from the theme`, `docs: retake the readme's pictures`, `docs: record the redesign in the changelog`.

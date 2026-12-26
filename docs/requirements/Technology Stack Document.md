# Technology Stack Document — Orpheus

The single source of truth for every technology this project depends on. The
reasoning behind these choices is in
[Technology Stack](../initial/Technology%20Stack.md); this document is the list.

A dependency added without a row here is a Definition of Done failure.

## 1. Toolchain

| | Version | Notes |
| --- | --- | --- |
| **Flutter** | 3.50.1, stable channel | The version the project is built and tested against. |
| **Dart SDK** | `^3.14.0` | Declared in `pubspec.yaml`. |
| **Java** | 17 | `sourceCompatibility`, `targetCompatibility` and the Kotlin JVM target for the Android build. |

## 2. Platform targets

| Target | Floor | Notes |
| --- | --- | --- |
| **Android** | API 24 (Android 7) | Written out in `build.gradle.kts` rather than left to `flutter.minSdkVersion`, because the floor is the plugins' and not Flutter's. The engine needs 23; `permission_handler_android`, `shared_preferences_android` and `audio_session` need 24, and the highest floor is the floor. Verified by reading the built package, not by reading the source — the Flutter tool silently rewrites this line on every Android build. |
| **Android compile SDK** | 37 | Required by `permission_handler_android`, which refuses to be consumed by anything compiled against less. Compiling against a newer platform is not the same as targeting one. |
| **Linux** | GTK, x64 | Requires `libmpv` present at runtime — `libmpv-dev` and `mpv` on Debian and Ubuntu. |
| **Windows** | x64 | The engine's DLLs are bundled by `media_kit_libs_audio`; no extra dependency. |

## 3. Runtime dependencies

| Package | Version | What it is for |
| --- | --- | --- |
| `material_ui` | `^1.11.0` | The Material widgets, theme and localizations, which Flutter 3.50 moved out of the SDK (`package:flutter/material.dart` is deprecated there). Every Material import comes from here: a theme or localizations from one copy are not found by widgets from the other. |
| `bifrost_ui` | git, pinned by commit until its 0.3.0 tag | The design system Orpheus shares with its sibling applications: the light and dark themes in Orpheus' accent, the shell (a bar across the bottom, a rail or a sidebar by width), the dialogs, sheets, notices and toasts, the spacing, radius and size tokens, and Orpheus' mark. A git dependency on the owner's own repository, `artur-rios/bifrost`, taken from its GitHub mirror (path `packages/bifrost_ui`). It bundles the Geist and JetBrains Mono typefaces (SIL Open Font License 1.1). |
| `flutter_riverpod` | `^3.4.3` | State management and the single composition root. The queue outlives the screen that started it, so it cannot live in a widget. |
| `media_kit` | `^1.2.6` | The playback engine. libmpv-backed, and the one engine in its class covering all three targets with one API and no transcoding. |
| `media_kit_libs_audio` | `^1.0.7` | The engine's bundled native libraries for Windows and Android. |
| `audio_metadata_reader` | `^1.8.0` | Tag reading — ID3, Vorbis comments, iTunes atoms, RIFF, APE — **in pure Dart**, which is what makes it testable and what avoids a native build per target. It surfaces the unsynchronised lyrics frame and not the synchronised one, which is why `features/lyrics/data/id3_synced_lyrics.dart` reads `SYLT` out of the tag itself rather than a dependency being added for it. |
| `audio_service` | `^0.18.19` | The Android foreground service, its notification, the lock screen, and media buttons. Android-only in effect; behind the `MediaSession` seam. |
| `audio_session` | `^0.2.4` | Audio focus — the phone call that should pause the music, and the headphones pulled out of the socket. Reaches the player through the same seam. |
| `path_provider` | `^2.1.6` | Where this application may write, per platform. |
| `path` | `^1.9.1` | Path manipulation, including inside the scan isolate. |
| `shared_preferences` | `^2.5.5` | Preferences, library folders, resume points, repeat mode, volume. |
| `file_picker` | `^13.1.0` | The folder picker, and the open dialog a restore picks its backup with. Chosen over `file_selector` because `getDirectoryPath` answers on Android as well as on both desktops, and this project has a mobile target. |
| `archive` | `^4.2.0` | The backup ZIP (`FR-BK-02`), written and read in pure Dart, so the format is exercised by tests on every target and needs no native build. Already in the tree as another package's transitive dependency; named here because the backup format depends on it directly. |
| `permission_handler` | `^13.0.2` | Android's `READ_MEDIA_AUDIO`, its pre-13 predecessor, and the notification permission; and, for an autofill, all-files access (`MANAGE_EXTERNAL_STORAGE`, Android 11 and later) or `WRITE_EXTERNAL_STORAGE` (capped at API 29, granted with read access on Android 7 to 10). Asked for on Android and nowhere else. |
| `window_manager` | `^0.7.0` | The desktop window's minimum size and restored geometry. Desktop-only by nature and guarded as such at every call. |
| `http` | `^1.6.0` | The lyrics lookup (`FR-LY-13`), the desktop release check (`BR-03`), and the autofill's MusicBrainz and Cover Art Archive lookups (`FR-AF-02`), and nothing else. Chosen over `dart:io`'s `HttpClient` because its `Client` is an interface: the three things this application does over a network sit behind seams the suite stands a scripted client in front of, so no test opens a socket (`NFR-08`). |
| `crypto` | `^3.0.6` | The SHA-256 a downloaded installer is checked against before it is run, from the release's `SHA256SUMS.txt`. |
| `package_info_plus` | `^10.2.2` | The running application's own version, which the release check compares against the latest release. |
| `share_plus` | `^13.3.1` | The platform's share sheet, or a save dialog, for a card of the listening statistics told as a story. |
| `logging` | `^1.3.0` | Structured logging, one logger per feature area. |
| `intl` | `^0.20.2` | Localization support for the generated catalogs. |
| `flutter_localizations` | SDK | English and Brazilian Portuguese. |

## 4. Development dependencies

| Package | Version | What it is for |
| --- | --- | --- |
| `flutter_test` | SDK | Unit and widget tests. |
| `flutter_lints` | `^6.0.0` | The base lint set, with the strict language modes and this project's own rules layered on top in `analysis_options.yaml`. |

## 5. Analyzer configuration

Beyond `flutter_lints`, the project enables:

| Setting | Effect |
| --- | --- |
| `strict-casts`, `strict-inference`, `strict-raw-types` | The strict language modes, all three. |
| `public_member_api_docs` | Every public member is documented. |
| `only_throw_errors`, `unawaited_futures` | Every failure is surfaced; no future is dropped by accident. |
| `avoid_dynamic_calls`, `cast_nullable_to_non_nullable` | No dynamic dispatch, no unchecked nullable casts. |
| `prefer_const_*`, `prefer_final_locals`, `require_trailing_commas`, `prefer_single_quotes` | Consistency, mechanically enforced. |
| `missing_required_param`, `missing_return` promoted to **error** | A missing translation is a build failure, not a string that renders as its key. |

There is **no known-warnings list**, and adding one is not an option. The moment
there is one, warnings stop being read.

## 6. What is deliberately absent

| Not used | Why |
| --- | --- |
| Any HTTP client beyond `http` | `http` serves the three network calls this application makes, the lyrics lookup (`FR-LY-13`), the autofill lookup (`FR-AF-02`) and the desktop release check (`BR-03`). It was chosen over `dart:io`'s `HttpClient` because its `Client` is an interface, which is what lets those calls sit behind a seam a test can stand in front of (`NFR-08`). Nothing else may use it (`NFR-02`). |
| Any database | The whole library is read at once and never queried piecemeal; JSON documents answer everything a database would. |
| Any code generator beyond `gen_l10n` | Generated state classes and models would add a build step for no behaviour this project needs. |
| Any crash or analytics reporter | Nothing leaves the machine but a lyrics query, to find a track's words, an autofill's lookup of the release the owner asked for, and the desktop release check (`BR-03`, `BR-29a`, `FR-AF-02`). |
| A Rust core over FFI | This is the dependency Orpheus exists to shed; it has no Android build, which is what kept Alexandria's music on the desk. |

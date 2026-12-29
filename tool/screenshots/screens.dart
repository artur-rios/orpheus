// The screens the screenshot harness draws, and the library they are drawn
// over.
//
// Every screen is the real `OrpheusApp` in an `UncontrolledProviderScope`
// over the suite's own `Harness` (`test/support/`), as the shell's tests pump
// it: every store in memory, the engine and the platform faked, so no capture
// reads a disk, opens libmpv or reaches a network, and a capture changes only
// when the app does. Each screen is brought to its state the way the suite's
// tests bring it there: through the controllers and the fakes, and the taps
// an owner makes.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/app.dart';
import 'package:orpheus/core/di/providers.dart';
import 'package:orpheus/core/settings/in_memory_settings_store.dart';
import 'package:orpheus/features/autofill/domain/autofill_field.dart';
import 'package:orpheus/features/autofill/domain/batch_plan.dart';
import 'package:orpheus/features/autofill/domain/release.dart';
import 'package:orpheus/features/autofill/domain/tag_writer.dart';
import 'package:orpheus/features/autofill/presentation/batch_autofill_indicator.dart';
import 'package:orpheus/features/data_export/domain/data_export.dart';
import 'package:orpheus/features/library/domain/cover_store.dart';
import 'package:orpheus/features/library/domain/library_scan.dart';
import 'package:orpheus/features/library/domain/music_catalog.dart';
import 'package:orpheus/features/library/domain/music_entry.dart';
import 'package:orpheus/features/library/domain/music_grouping.dart';
import 'package:orpheus/features/lyrics/domain/lyrics.dart';
import 'package:orpheus/features/playback/application/music_browse_controller.dart';
import 'package:orpheus/features/playback/domain/media_player.dart';
import 'package:orpheus/features/playback/domain/music_layout.dart';
import 'package:orpheus/features/playback/domain/playback_position_store.dart';
import 'package:orpheus/features/playback/domain/track_energy.dart';
import 'package:orpheus/features/playback/presentation/sliding_text.dart';
import 'package:orpheus/features/playlists/domain/playlist.dart';
import 'package:orpheus/features/shell/domain/shell_destination.dart';
import 'package:orpheus/features/shell/presentation/playback_bar.dart';
import 'package:orpheus/features/stats/domain/play_history.dart';
import 'package:orpheus/features/stats/presentation/stats_story_screen.dart';
import 'package:orpheus/features/stats/presentation/story_card_view.dart';
import 'package:orpheus/features/updates/domain/update_installer.dart';

import '../../test/support/entries.dart';
import '../../test/support/fake_updates.dart';
import '../../test/support/fakes.dart';
import '../../test/support/test_container.dart';
import 'screenshot_support.dart';

/// Pumps the app into a screen's state, its stored theme [mode], and returns
/// the harness it runs over.
typedef OpenScreen = Future<Harness> Function(
  WidgetTester tester,
  ThemeMode mode,
);

/// One screen of the set: how it is reached, and what it must show.
class Screen {
  /// Creates a screen.
  const Screen(
    this.name, {
    required this.open,
    required this.expects,
    this.platform,
    this.checks,
  });

  /// The capture's name, as the file names it.
  final String name;

  /// Pumps the app and brings it to this screen.
  final OpenScreen open;

  /// Texts that together tell the screen's state from its neighbours': each
  /// must be drawn in the window when the shot is taken (a text further down
  /// a list is not), and a capture without one fails and leaves no picture,
  /// so a wrong state is never drawn as if it were the screen.
  final List<String> expects;

  /// The platform the screen is drawn as, `null` for the suite's default
  /// (Android). The "before" set drew one screen as Linux, whose typography
  /// gave Roboto a fallback for a glyph it lacks; that screen stays Linux in
  /// every set, so two sets differ only by what the application changed.
  final TargetPlatform? platform;

  /// What else must hold in the window before the shot, beyond [expects]:
  /// each fault it returns fails the capture and leaves no picture, as a
  /// missing text does. For what only the application's own fonts can show,
  /// since the suite draws in the test font. `null` for nothing more. Not run
  /// for the `before` set: the old app is drawn as it was, not judged.
  final List<String> Function(WidgetTester tester)? checks;
}

// --- The library ------------------------------------------------------------
//
// One library for every screen: eight artists, fourteen records and 120
// songs across six genres, with short and long names and one record whose
// title no window shows whole. Twelve records carry a sleeve painted here;
// two have none.

/// The moment the fixture is set at: the plays' dates, the auto playlists'
/// thirty days and the last scan are measured against it.
final DateTime _now = DateTime.utc(2026, 12, 20, 18);

/// The owner's music folder.
const String _musicFolder = '/home/test/Music';

/// A second folder, on a disk that is not always there.
const String _archiveFolder = '/media/archive/Music';

/// The shapes a sleeve is painted with.
enum _Shape { circle, ring, stripes, square, sun, diamond, bars }

/// A sleeve: a flat ground and one shape on it.
class _Sleeve {
  const _Sleeve(this.ground, this.ink, this.shape);

  /// The ground's colour, as `0xRRGGBB`.
  final int ground;

  /// The shape's colour, as `0xRRGGBB`.
  final int ink;

  final _Shape shape;
}

/// A record of the fixture.
class _Record {
  const _Record(
    this.artist,
    this.title,
    this.year,
    this.genres,
    this.tracks, [
    this.sleeve,
  ]);

  final String artist;
  final String title;
  final int year;
  final List<String> genres;
  final int tracks;

  /// The sleeve, or `null` for a record without one.
  final _Sleeve? sleeve;
}

const List<_Record> _records = [
  _Record(
    'Ana Lua',
    'Maré Alta',
    2019,
    ['MPB'],
    10,
    _Sleeve(0x1F6F8B, 0xF2C14E, _Shape.sun),
  ),
  _Record(
    'Ana Lua',
    'Cartas ao Vento',
    2022,
    ['MPB'],
    9,
    _Sleeve(0xE8D5B7, 0xB33F40, _Shape.circle),
  ),
  _Record(
    'Northern Static',
    'Signal Fires',
    2016,
    ['Rock'],
    8,
    _Sleeve(0x23262B, 0xE4572E, _Shape.stripes),
  ),
  _Record(
    'Northern Static',
    'Low Orbit',
    2020,
    ['Electronic', 'Rock'],
    11,
    _Sleeve(0x0B132B, 0x5BC0BE, _Shape.ring),
  ),
  _Record(
    'Harbour Lights Orchestra',
    'Nocturnes for a Sleeping City',
    2014,
    ['Classical'],
    7,
    _Sleeve(0x2D3047, 0xE0A458, _Shape.diamond),
  ),
  _Record(
    'Mono Lake',
    'Glass',
    2021,
    ['Electronic'],
    9,
    _Sleeve(0xA8DADC, 0x1D3557, _Shape.square),
  ),
  _Record(
    'Mono Lake',
    'Tidelines',
    2023,
    ['Electronic'],
    8,
    _Sleeve(0x457B9D, 0xF1FAEE, _Shape.bars),
  ),
  _Record(
    'Juniper & the Owls',
    'Kitchen Table Songs',
    2018,
    ['Folk'],
    10,
    _Sleeve(0x8A9A5B, 0xF4E8C1, _Shape.circle),
  ),
  _Record('Juniper & the Owls', 'Woodsmoke', 2024, ['Folk'], 6),
  _Record(
    'Tiago Serra',
    'Quiet Hours',
    2017,
    ['Jazz'],
    9,
    _Sleeve(0x3D2C2E, 0xD4A373, _Shape.ring),
  ),
  _Record(
    'Velvet Arcade',
    'The Unbearably Long Title of a Record That Will Not Fit on Any Screen You Own',
    2015,
    ['Rock'],
    8,
    _Sleeve(0x6A0572, 0xF7B801, _Shape.diamond),
  ),
  _Record(
    'Velvet Arcade',
    'Neon Saints',
    2019,
    ['Rock'],
    10,
    _Sleeve(0x111111, 0xFF4F79, _Shape.stripes),
  ),
  _Record(
    'Quiet Engines',
    'Blue Hour Sessions',
    2020,
    ['Jazz'],
    7,
    _Sleeve(0x264653, 0xE9C46A, _Shape.sun),
  ),
  _Record('Quiet Engines', 'Afterglow', 2025, ['Jazz'], 8),
];

/// The words a song's title starts with.
final List<String> _firstWords =
    'Silver Paper Northern Quiet Golden Hollow Electric Slow Burning '
            'Distant Velvet Broken Midnight Summer Winter'
        .split(' ');

/// The words it ends with.
final List<String> _secondWords =
    'Morning Boats Lights Rooms Hours Rivers Letters Engines Gardens '
            'Bridges Signals Tides Windows Houses Roads'
        .split(' ');

/// The title of the library's [index]th song: two words, unique, with a few
/// short and long ones among them.
String _titleOf(int index) => switch (index) {
  4 => 'Rain',
  17 => 'Everything I Meant to Say on the Last Night of the Summer',
  33 => 'Ok',
  61 => 'A Very Long Way Home by the Coast Road',
  _ => '${_firstWords[index % 15]} ${_secondWords[(index ~/ 15 + index) % 15]}',
};

/// Each record's sleeve, painted and encoded as a PNG, by record title.
final Map<String, Uint8List> _sleeves = {
  for (final record in _records)
    if (record.sleeve case final sleeve?) record.title: _paint(sleeve),
};

/// The 120 songs, record by record.
final List<MusicEntry> _library = [
  for (final (r, record) in _records.indexed)
    for (var n = 1; n <= record.tracks; n++)
      _song(record, n, _records.take(r).fold(n - 1, (at, x) => at + x.tracks)),
];

/// Track [track] of [record], the library's [index]th song.
MusicEntry _song(_Record record, int track, int index) => entry(
  id: '${'$track'.padLeft(2, '0')} ${_titleOf(index)}',
  title: _titleOf(index),
  artist: record.artist,
  albumArtist: record.artist,
  album: record.title,
  genres: record.genres,
  track: track,
  year: record.year,
  coverId: switch (_sleeves[record.title]) {
    final bytes? => coverIdOf(bytes),
    null => null,
  },
  duration: record.title == _playingRecord && track == _playingTrack
      ? _playingLength
      : Duration(seconds: 150 + (index * 37) % 220),
  directory: '$_musicFolder/${record.artist}/${record.title}',
);

/// The record the song that plays is on: Mono Lake's *Glass*.
const String _playingRecord = 'Glass';

/// Which of its tracks plays.
const int _playingTrack = 3;

/// How long the song that plays is.
const Duration _playingLength = Duration(minutes: 4, seconds: 44);

/// How far into it the engine reports it has got.
const Duration _playingAt = Duration(minutes: 1, seconds: 12);

/// The song that plays.
final MusicEntry _playing = _library.singleWhere(
  (song) =>
      song.album == _playingRecord && song.metadata.track == _playingTrack,
);

/// The sound bars' spectrum for the song that plays: sixteen bands, the low
/// ones louder, swelling and falling at their own pace.
final MeasuredEnergy _energy = () {
  const bands = TrackEnergy.defaultBands;
  const frame = Duration(milliseconds: 50);
  final frames = _playingLength.inMilliseconds ~/ frame.inMilliseconds + 1;
  final levels = Uint8List(frames * bands);
  for (var f = 0; f < frames; f++) {
    for (var b = 0; b < bands; b++) {
      final base = 235 - b * 9;
      final swell = 0.5 + 0.5 * math.sin(f * 0.21 + b * 0.9);
      levels[f * bands + b] = (base * (0.35 + 0.65 * swell)).round();
    }
  }
  return MeasuredEnergy(levels: levels, bands: bands, frame: frame);
}();

/// The words of the song that plays, synced, a line every six seconds.
final Lyrics _lyrics = Lyrics.synced([
  for (final (n, line) in const [
    'Morning finds the window open',
    'Paper boats along the sill',
    'Every light across the water',
    'Holding on and holding still',
    'I have counted all the rivers',
    'Running down to where you are',
    'Glass between us, glass between us',
    'Close enough to see how far',
    'Turn the radio down slowly',
    'Let the static say the rest',
    'All the hours we were given',
    'Folded neatly in a chest',
    'Morning finds the window open',
    'Glass between us, glass between us',
  ].indexed)
    LyricLine(
      text: line,
      at: Duration(seconds: 24 + n * 6),
    ),
]);

/// The plays: forty songs, each played a different number of times, the
/// latest in the thirty days before [_now].
PlayHistory _history() {
  final tracks = <String, TrackPlays>{};
  for (var i = 0; i < _library.length; i += 3) {
    final song = _library[i];
    final plays = 1 + (i * 7) % 23;
    final recent = [
      for (var p = 0; p < math.min(plays, 6); p++)
        _now.subtract(Duration(days: (i + p * 4) % 28, hours: p * 3)),
    ]..sort();
    tracks[song.file.path] = TrackPlays(
      path: song.file.path,
      plays: plays,
      lastPlayedAt: recent.last,
      recent: recent,
    );
  }
  return PlayHistory(tracks: tracks);
}

/// The owner's two playlists.
List<Playlist> _playlists() => [
  _playlist('pl-road', 'Road trip', [
    3,
    12,
    25,
    31,
    40,
    47,
    58,
    66,
    79,
    88,
    95,
    101,
    110,
    117,
  ]),
  _playlist('pl-late', 'Late night', [6, 19, 44, 64, 71, 83, 99, 112, 119]),
];

Playlist _playlist(String id, String name, List<int> songs) => Playlist(
  id: id,
  name: name,
  entries: [
    for (final (n, index) in songs.indexed)
      PlaylistEntry(
        id: '$id-$n',
        path: _library[index].file.path,
        title: _library[index].title,
        artist: _library[index].artist,
        album: _library[index].album,
        duration: _library[index].metadata.duration,
      ),
  ],
  createdAt: DateTime.utc(2026, 3, 14),
  modifiedAt: DateTime.utc(2026, 11, 2),
);

// --- Sleeves ----------------------------------------------------------------

/// [sleeve], painted at 240 pixels a side and encoded as a PNG.
Uint8List _paint(_Sleeve sleeve) {
  const side = 240;
  const middle = side / 2;
  return _png(side, side, (x, y) {
    final dx = x - middle;
    final dy = y - middle;
    final inked = switch (sleeve.shape) {
      _Shape.circle => dx * dx + dy * dy < 70 * 70,
      _Shape.ring => dx * dx + dy * dy < 82 * 82 && dx * dx + dy * dy > 56 * 56,
      _Shape.stripes => ((x + y) ~/ 30).isEven,
      _Shape.square => dx.abs() < 62 && dy.abs() < 62,
      _Shape.sun => dx * dx + (y - side) * (y - side) < 112 * 112,
      _Shape.diamond => dx.abs() + dy.abs() < 86,
      _Shape.bars => x % 30 < 18 && y > side - 40 - (((x ~/ 30) * 53) % 150),
    };
    return inked ? sleeve.ink : sleeve.ground;
  });
}

/// An RGB PNG of [width] by [height], each pixel `0xRRGGBB` as [rgb] says.
Uint8List _png(int width, int height, int Function(int x, int y) rgb) {
  final raw = BytesBuilder(copy: false);
  for (var y = 0; y < height; y++) {
    raw.addByte(0);
    for (var x = 0; x < width; x++) {
      final colour = rgb(x, y);
      raw
        ..addByte(colour >> 16 & 0xFF)
        ..addByte(colour >> 8 & 0xFF)
        ..addByte(colour & 0xFF);
    }
  }
  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, 2);
  return (BytesBuilder(copy: false)
        ..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        ..add(_chunk('IHDR', header.buffer.asUint8List()))
        ..add(_chunk('IDAT', ZLibEncoder().convert(raw.takeBytes())))
        ..add(_chunk('IEND', const [])))
      .takeBytes();
}

List<int> _chunk(String type, List<int> data) {
  final body = [...type.codeUnits, ...data];
  final length = ByteData(4)..setUint32(0, data.length);
  final crc = ByteData(4)..setUint32(0, _crc32(body));
  return [...length.buffer.asUint8List(), ...body, ...crc.buffer.asUint8List()];
}

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = crc & 1 == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

// --- The harness ------------------------------------------------------------

/// A harness over the library, its preferences stored with the theme [mode]
/// and the [folders].
///
/// [library] false is a first launch: no songs, no plays, no playlists.
/// Every tag of the library can be read and written, and MusicBrainz knows
/// every record, as autofill's tests script it; a write rescans, and the
/// rescan finds the same library rather than walking a disk.
Harness _harness(
  ThemeMode mode, {
  bool library = true,
  bool plays = true,
  List<String> folders = const [_musicFolder],
  LibraryScanner? scanner,
  Set<String> missing = const {},
  ScriptedReleaseSource? releases,
  ScriptedUpdateInstaller? updates,
}) {
  final songs = library ? _library : const <MusicEntry>[];
  final harness = Harness(
    library: songs,
    missingTracks: missing,
    settings: InMemorySettingsStore(themeMode: mode, libraryFolders: folders),
    scanner:
        scanner ??
        ScriptedScanner([
          ScanCompleted(
            catalog: MusicCatalog(
              entries: albumArtistsAcross(songs),
              scannedAt: _now,
            ),
            report: ScanReport(
              tracks: songs.length,
              added: 0,
              removed: 0,
              reused: songs.length,
            ),
          ),
        ]),
    analysis: ScriptedTrackAnalysis({_playing.file.path: _energy}),
    lyrics: ScriptedLyricsSource({_playing.file.path: _lyrics}),
    playlists: library ? _playlists() : const [],
    existingFolders: {_musicFolder},
    now: _now,
    releases: releases,
    updates: updates,
  );
  if (library && plays) harness.plays.history = _history();

  for (final song in songs) {
    harness.tagWriter.files[song.file.path] = FileTags(
      writable: AutofillField.values.toSet(),
      values: {
        AutofillField.title: song.title,
        AutofillField.artist: song.artist,
        AutofillField.albumArtist: song.albumArtist,
        AutofillField.album: song.album,
        AutofillField.trackNumber: song.metadata.track,
        AutofillField.genre: song.metadata.genres.join('; '),
      },
      cover: _sleeves[song.album],
    );
  }

  final candidates = <String, ReleaseCandidate>{};
  final details = <String, ReleaseDetail>{};
  for (final (r, record) in _records.indexed) {
    final credit = [ArtistCredit(name: record.artist)];
    final candidate = ReleaseCandidate(
      id: 'rel-${r + 1}',
      title: record.title,
      artistCredit: credit,
      trackCount: record.tracks,
      date: '${record.year}',
      country: 'XW',
      status: 'Official',
      primaryType: 'Album',
      format: 'Digital Media',
      score: 100,
    );
    candidates[record.title] = candidate;
    details[candidate.id] = ReleaseDetail(
      release: candidate,
      tracks: [
        for (final song in _library.where((s) => s.album == record.title))
          ReleaseTrack(
            disc: 1,
            position: song.metadata.track!,
            title: song.title!,
            artistCredit: credit,
            length: song.metadata.duration,
          ),
      ],
    );
  }
  harness.metadata
    ..candidatesFor = ((query) => [?candidates[query.album]])
    ..releases = details;

  return harness;
}

/// Starts the song that plays, as the owner starts a record, and reports it
/// [_playingAt] in.
Future<void> _play(Harness harness) async {
  await harness
      .read(audioPlaybackControllerProvider.notifier)
      .playAlbum(_playing.file);
  harness.player.report(
    const PlaybackStatus(
      isPlaying: true,
      position: _playingAt,
      duration: _playingLength,
    ),
  );
}

/// The whole application over [harness], after [before] has run against its
/// loaded library: with the song playing when [playing], started before the
/// first frame so the shell does not open the player for it.
Future<Harness> _app(
  WidgetTester tester,
  Harness harness, {
  bool playing = true,
  Future<void> Function(Harness harness)? before,
}) async {
  for (final bytes in _sleeves.values) {
    await harness.covers.put(bytes);
  }
  await harness.library();
  if (playing) await _play(harness);
  await before?.call(harness);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: harness.container,
      child: const OrpheusApp(),
    ),
  );
  await _settle(tester);
  return harness;
}

/// What the batch autofill states look up: every song but the playing
/// artist's.
final BatchPlan _batch = planBatch(
  _library.where((song) => song.artist != _playing.artist).toList(),
  _library,
);

/// A batch of two records, none of them done: its badge says "0/2", where
/// the digit drawn is narrower than the one its total puts in the done
/// count's place in Geist ("2" against "0"). The two records are the first
/// two of [_batch]'s.
final BatchPlan _shortBatch = planBatch(
  [for (final unit in _batch.units.take(2)) ...unit.songs],
  _library,
);

/// [_app] with [_batch] running, its first lookup held for as long as the
/// capture lasts.
Future<Harness> _batchRunning(WidgetTester tester, ThemeMode mode) =>
    _running(tester, mode, _batch);

/// [_app] with [plan] running, its first lookup held for as long as the
/// capture lasts.
Future<Harness> _running(WidgetTester tester, ThemeMode mode, BatchPlan plan) {
  final harness = _harness(mode);
  final lookup = Completer<void>();
  harness.metadata.hold = lookup.future;
  addTearDown(() async {
    if (!lookup.isCompleted) lookup.complete();
    await pumpEventQueue();
  });

  return _app(
    tester,
    harness,
    before: (harness) => harness
        .read(batchAutofillControllerProvider.notifier)
        .start(plan, AutofillField.defaults),
  );
}

/// [_app] over a library harness at the [destination].
Future<Harness> _at(
  WidgetTester tester,
  ThemeMode mode,
  ShellDestination destination, {
  Future<void> Function(Harness harness)? before,
}) => _app(
  tester,
  _harness(mode),
  before: (harness) async {
    harness.read(shellControllerProvider.notifier).go(destination);
    await before?.call(harness);
  },
);

/// Waits for the screen to come to rest, for ten seconds of frames at most:
/// a screen that never does is a fault, not a wait.
Future<void> _settle(WidgetTester tester) => tester.pumpAndSettle(
  const Duration(milliseconds: 100),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 10),
);

/// Taps [target], scrolled into view first only where it is not in view:
/// scrolling a row that is already there would move the list under it.
Future<void> _tap(WidgetTester tester, Finder target) async {
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(target);
    await _settle(tester);
  }
  await tester.tap(target);
  await _settle(tester);
}

/// Taps the first of [targets] the screen shows: the same action is an icon
/// in a narrow window and a labelled button in a wide one.
Future<void> _tapEither(WidgetTester tester, List<Finder> targets) async {
  for (final target in targets) {
    if (target.evaluate().isNotEmpty) return _tap(tester, target.first);
  }
  throw StateError('None of $targets is on the screen.');
}

/// The rows of the list the Music area shows.
Finder get _rows => find.descendant(
  of: find.byKey(const ValueKey('rows')),
  matching: find.byType(ListTile),
);

/// The Music area inside the record that plays.
Future<Harness> _inRecord(WidgetTester tester, ThemeMode mode) => _app(
  tester,
  _harness(mode),
  before: (harness) async => harness
      .read(musicBrowseControllerProvider.notifier)
      .openAlbum(_playing.album, _playing.albumArtist),
);

/// The Music area on Songs, three of them picked: one held, two tapped.
Future<Harness> _threePicked(WidgetTester tester, ThemeMode mode) async {
  final harness = await _app(
    tester,
    _harness(mode),
    before: (harness) async => harness
        .read(musicBrowseControllerProvider.notifier)
        .show(MusicView.songs),
  );
  await tester.longPress(_rows.at(0));
  await _settle(tester);
  await _tap(tester, _rows.at(1));
  await _tap(tester, _rows.at(2));
  return harness;
}

/// The preferences, opened from the app bar.
Future<Harness> _preferences(
  WidgetTester tester,
  ThemeMode mode, {
  Uint8List? restoring,
}) async {
  final harness = await _app(tester, _harness(mode));
  harness.fileOpener.next = restoring;
  await _tap(tester, find.byTooltip('Preferences'));
  return harness;
}

/// The statistics, opened from the app bar.
Future<Harness> _statistics(
  WidgetTester tester,
  ThemeMode mode, {
  bool plays = true,
}) async {
  final harness = await _app(tester, _harness(mode, plays: plays));
  await _tap(tester, find.byTooltip('Statistics'));
  return harness;
}

/// The statistics' story, opened from its button: on its first card.
Future<Harness> _story(WidgetTester tester, ThemeMode mode) async {
  final harness = await _statistics(tester, mode);
  await _tap(tester, find.byTooltip('See it as a story'));
  return harness;
}

/// A JSON export of the library, its playlists and plays, made forty days
/// before [_now] with one more playlist than the owner has now: what a
/// restore reads straight into its choices.
Uint8List _backup() => encodeDataExport(
  buildDataExport(
    ExportSources(
      songs: _library,
      playlists: [
        ..._playlists(),
        _playlist('pl-sunday', 'Sunday morning', [0, 9, 27, 50, 73]),
      ],
      history: _history(),
      now: _now.subtract(const Duration(days: 40)),
    ),
  ),
);

/// The update the release check finds.
ScriptedReleaseSource _newRelease() => ScriptedReleaseSource(
  release(
    notes:
        'Folders on a memory card are scanned again after the card comes '
        'back.\nThe player remembers the volume between sessions.\n'
        'Fixes a crash when a playlist was renamed while it played.',
  ),
);

/// The app with the update offered, as the check at startup offers it.
Future<Harness> _updateOffered(
  WidgetTester tester,
  ThemeMode mode, {
  ScriptedUpdateInstaller? installer,
}) async {
  final harness = await _app(
    tester,
    _harness(mode, releases: _newRelease(), updates: installer),
  );
  await harness.read(updateControllerProvider.notifier).checkAtStartup();
  await _settle(tester);
  return harness;
}

// --- The screens ------------------------------------------------------------

/// The screens, each at three widths and in both themes.
final List<Screen> screens = <Screen>[
  Screen(
    'music-artists',
    open: (tester, mode) => _app(tester, _harness(mode)),
    expects: const ['Harbour Lights Orchestra', 'Mono Lake'],
    checks: _barsShareTheirRows,
  ),
  Screen(
    'music-albums-grid',
    open: (tester, mode) => _app(
      tester,
      _harness(mode),
      before: (harness) async {
        harness
            .read(musicBrowseControllerProvider.notifier)
            .show(MusicView.albums);
        await harness
            .read(musicLayoutControllerProvider.notifier)
            .choose(MusicLayout.grid);
      },
    ),
    expects: const ['Blue Hour Sessions'],
  ),
  Screen(
    'music-album',
    open: _inRecord,
    expects: [_playingRecord, _playing.title!],
  ),
  const Screen(
    'music-songs-selected',
    open: _threePicked,
    expects: ['3 selected'],
  ),
  Screen(
    'music-empty',
    open: (tester, mode) => _app(
      tester,
      _harness(mode, library: false, folders: const []),
      playing: false,
    ),
    expects: const ['Your library is empty.', 'Nothing is playing'],
  ),
  Screen(
    'music-menu',
    open: (tester, mode) async {
      final harness = await _inRecord(tester, mode);
      await _tap(tester, find.byTooltip('Actions for this track').first);
      return harness;
    },
    expects: const ['Edit tags…', 'Add to playlist…'],
  ),
  Screen(
    'search',
    open: (tester, mode) => _app(
      tester,
      _harness(mode),
      before: (harness) async =>
          harness.read(searchTermProvider.notifier).type('night'),
    ),
    expects: const ['Midnight'],
  ),
  Screen(
    'search-none',
    open: (tester, mode) => _app(
      tester,
      _harness(mode),
      before: (harness) async =>
          harness.read(searchTermProvider.notifier).type('xylophone'),
    ),
    expects: const ['Nothing in the library matches “xylophone”.'],
  ),
  Screen(
    'search-sheet',
    // A phone opens the search in a sheet from the bar's button, its field
    // focused; a wider window has the field in the bar, where the same tap
    // focuses it.
    open: (tester, mode) async {
      final harness = await _app(tester, _harness(mode));
      await _tapEither(tester, [
        find.byTooltip('Search the library'),
        find.widgetWithIcon(TextField, Icons.search),
      ]);
      return harness;
    },
    expects: const ['Search the library'],
    checks: _searchFieldFocused,
  ),
  Screen(
    'genres',
    open: (tester, mode) => _at(tester, mode, ShellDestination.genres),
    expects: const ['Electronic', 'Classical'],
  ),
  Screen(
    'playlists',
    open: (tester, mode) => _at(tester, mode, ShellDestination.playlists),
    expects: const ['Road trip', 'Late night', 'Favourites lately'],
  ),
  Screen(
    'playlists-grid',
    open: (tester, mode) => _at(
      tester,
      mode,
      ShellDestination.playlists,
      before: (harness) => harness
          .read(musicLayoutControllerProvider.notifier)
          .choose(MusicLayout.grid),
    ),
    expects: const ['Road trip', 'Late night'],
  ),
  Screen(
    'playlist',
    open: (tester, mode) => _at(
      tester,
      mode,
      ShellDestination.playlists,
      before: (harness) async =>
          harness.read(playlistBrowseProvider.notifier).open('pl-road'),
    ),
    expects: ['Road trip', _library[3].title!],
  ),
  Screen(
    'queue',
    open: (tester, mode) => _at(tester, mode, ShellDestination.queue),
    // The title alone is also the playback bar's.
    expects: [_playing.title!, '3 of 9'],
  ),
  Screen(
    'queue-empty',
    open: (tester, mode) => _app(
      tester,
      _harness(mode),
      playing: false,
      before: (harness) async => harness
          .read(shellControllerProvider.notifier)
          .go(ShellDestination.queue),
    ),
    expects: const ['Nothing is queued.'],
  ),
  Screen(
    'folders',
    open: (tester, mode) => _app(
      tester,
      _harness(
        mode,
        folders: const [_musicFolder, _archiveFolder],
        scanner: ScriptedScanner([
          ScanCompleted(
            catalog: MusicCatalog(
              entries: albumArtistsAcross(_library),
              scannedAt: _now,
            ),
            report: const ScanReport(
              tracks: 120,
              added: 3,
              updated: 2,
              removed: 1,
              reused: 115,
              unreadable: [
                '$_musicFolder/Velvet Arcade/Demos/untitled 4.mp3',
                '$_musicFolder/Ana Lua/Maré Alta/bonus track.flac',
              ],
              unreachableFolders: [_archiveFolder],
            ),
          ),
        ]),
      ),
      before: (harness) async {
        await harness.read(scanControllerProvider.notifier).scan();
        harness
            .read(shellControllerProvider.notifier)
            .go(ShellDestination.folders);
      },
    ),
    expects: const [_musicFolder, _archiveFolder, '2 files had tags'],
  ),
  Screen(
    'folders-none',
    open: (tester, mode) => _app(
      tester,
      _harness(mode, folders: const []),
      before: (harness) async => harness
          .read(shellControllerProvider.notifier)
          .go(ShellDestination.folders),
    ),
    expects: const ['No folders yet.'],
  ),
  Screen(
    'scanning',
    open: (tester, mode) => _app(
      tester,
      _harness(
        mode,
        scanner: ScriptedScanner([
          const ScanAdvanced(
            ScanProgress(
              filesFound: 120,
              filesRead: 48,
              walking: false,
              folder: _musicFolder,
            ),
          ),
        ]),
      ),
      before: (harness) => harness.read(scanControllerProvider.notifier).scan(),
    ),
    expects: const ['Reading 48 of 120'],
  ),
  Screen(
    'resume',
    open: (tester, mode) => _app(
      tester,
      _harness(mode),
      playing: false,
      before: (harness) async {
        await harness
            .read(playbackPositionsProvider)
            .record(
              PlaybackPosition(
                path: _playing.file.path,
                position: const Duration(minutes: 2, seconds: 5),
                updatedAt: _now.subtract(const Duration(days: 1)),
              ),
            );
        await harness
            .read(audioPlaybackControllerProvider.notifier)
            .playTrack(_playing.file);
      },
    ),
    expects: const ['Continue from 02:05?', 'Start over'],
  ),
  Screen(
    'skipped',
    open: (tester, mode) =>
        _app(tester, _harness(mode, missing: {_playing.file.path})),
    expects: ['Skipped “${_playing.title}”'],
  ),
  Screen(
    'player',
    open: (tester, mode) async {
      final harness = await _app(tester, _harness(mode), playing: false);
      // Started with the app on screen: the shell opens the player itself.
      await _play(harness);
      await _settle(tester);
      return harness;
    },
    expects: [_playing.title!, _playing.artist!],
  ),
  Screen(
    'player-lyrics',
    open: (tester, mode) async {
      final harness = await _app(tester, _harness(mode), playing: false);
      await _play(harness);
      await _settle(tester);
      await _tap(tester, find.byIcon(Icons.lyrics_outlined));
      return harness;
    },
    expects: const ['Glass between us, glass between us'],
  ),
  const Screen(
    'statistics',
    open: _statistics,
    expects: ['What you listen to', 'Most played artists'],
  ),
  Screen(
    'statistics-empty',
    open: (tester, mode) => _statistics(tester, mode, plays: false),
    expects: const ['Nothing counted yet'],
  ),
  const Screen(
    'story',
    open: _story,
    expects: ['Your listening, so far', '504 plays'],
  ),
  Screen(
    'story-later',
    open: (tester, mode) async {
      final harness = await _story(tester, mode);
      final cards = tester
          .widget<StatsStoryScreen>(find.byType(StatsStoryScreen))
          .cards
          .length;
      // Forward to the third card, or the last if there are fewer, as the
      // owner steps through it: a tap on the card's right side.
      for (var step = 0; step < math.min(2, cards - 1); step++) {
        final card = tester.getRect(find.byType(StoryCardView));
        await tester.tapAt(Offset(card.right - 20, card.center.dy));
        await _settle(tester);
      }
      return harness;
    },
    // The third card: the ranking of the artists, after their headline.
    expects: const ['Your artists'],
  ),
  Screen(
    'autofill',
    open: (tester, mode) async {
      final harness = await _app(
        tester,
        _harness(mode),
        before: (harness) async => harness
            .read(musicBrowseControllerProvider.notifier)
            .show(MusicView.albums),
      );
      // A record's own menu, not the one beside the views, which offers a
      // batch over everything the area lists.
      await _tap(
        tester,
        find
            .descendant(
              of: find.byType(ListTile),
              matching: find.byTooltip('More actions'),
            )
            .first,
      );
      await _tap(tester, find.widgetWithText(MenuItemButton, 'Autofill tags…'));
      await _tap(tester, find.widgetWithText(FilledButton, 'Find'));
      return harness;
    },
    expects: const ['Search again', 'Write 32 changes to 8 files'],
  ),
  Screen(
    'batch-autofill',
    open: (tester, mode) async {
      final harness = await _batchRunning(tester, mode);
      await _tap(
        tester,
        find.descendant(
          of: find.byType(BatchAutofillIndicator),
          matching: find.byIcon(Icons.auto_fix_high_outlined),
        ),
      );
      return harness;
    },
    expects: const ['Looking up'],
  ),
  Screen(
    'shell-batch',
    // The same batch, its screen left: the music area behind it and the
    // indicator in the bar, its badge where the bar is narrow and its
    // sentence where the bar has the room.
    open: _batchRunning,
    expects: ['Harbour Lights Orchestra', '0/${_batch.units.length}'],
    checks: _badgeClearOfTheNextAction(_batch),
  ),
  Screen(
    'shell-batch-short',
    // The same, for a batch of two: the case where the badge's room was
    // once measured too short (see `_badgeClearOfTheNextAction`).
    open: (tester, mode) => _running(tester, mode, _shortBatch),
    expects: ['Harbour Lights Orchestra', '0/${_shortBatch.units.length}'],
    checks: _badgeClearOfTheNextAction(_shortBatch),
  ),
  const Screen(
    'preferences',
    open: _preferences,
    expects: ['Preferences', 'Theme', 'When the queue ends'],
  ),
  Screen(
    'restore',
    open: (tester, mode) async {
      final harness = await _preferences(tester, mode, restoring: _backup());
      await _tap(tester, find.text('Restore from a backup…'));
      return harness;
    },
    expects: const ['What to restore'],
  ),
  Screen(
    'edit-tags',
    open: (tester, mode) async {
      final harness = await _inRecord(tester, mode);
      await _tap(tester, find.byTooltip('Actions for this track').first);
      await _tap(tester, find.widgetWithText(MenuItemButton, 'Edit tags…'));
      return harness;
    },
    expects: const ['Choose image…', 'Album artist', 'Disc number'],
  ),
  Screen(
    'edit-many-tags',
    open: (tester, mode) async {
      final harness = await _threePicked(tester, mode);
      await _tapEither(tester, [
        find.byTooltip('Edit tags…'),
        find.widgetWithText(FilledButton, 'Edit tags…'),
      ]);
      return harness;
    },
    expects: const ['Selected songs · 3 songs', 'Different covers'],
  ),
  Screen(
    'about-exports',
    open: (tester, mode) async {
      final harness = await _preferences(tester, mode);
      await _tap(tester, find.text('About these exports'));
      return harness;
    },
    expects: const ['About these exports'],
    // As the "before" set drew it, where the table's ✓, which Roboto lacks,
    // took Linux's fallback font.
    platform: TargetPlatform.linux,
  ),
  Screen(
    'confirm',
    open: (tester, mode) async {
      final harness = await _at(tester, mode, ShellDestination.folders);
      await _tap(tester, find.byTooltip('Remove this folder').first);
      return harness;
    },
    expects: const ['Remove this folder?'],
  ),
  Screen(
    'playlist-name',
    open: (tester, mode) async {
      final harness = await _at(tester, mode, ShellDestination.playlists);
      await _tap(tester, find.text('New playlist').first);
      return harness;
    },
    expects: const ['New playlist', 'Name', 'Create'],
  ),
  Screen(
    'add-to-playlist',
    open: (tester, mode) async {
      final harness = await _threePicked(tester, mode);
      await _tap(tester, find.byTooltip('Add to playlist…').first);
      return harness;
    },
    expects: const ['Add to playlist', 'Road trip'],
  ),
  const Screen(
    'update',
    open: _updateOffered,
    expects: ['Orpheus 9.9.9 is available'],
  ),
  Screen(
    'update-command',
    open: (tester, mode) async {
      final harness = await _updateOffered(
        tester,
        mode,
        installer: ScriptedUpdateInstaller(
          outcome: const UpdateNeedsCommand(
            'sh ~/Downloads/orpheus-installer-9.9.9.sh',
          ),
        ),
      );
      await _tap(tester, find.text('Update now'));
      return harness;
    },
    expects: const ['Almost there', 'orpheus-installer-9.9.9.sh'],
  ),
];

/// A check that each bar's row holds what it shares: the app bar's title, its
/// search (the field, or on a phone the button that opens it) and its two
/// actions; and the playback bar's title and its three transport buttons, in
/// its 72 px row. Each is inside its bar's row and the window, in order, and
/// none reaches over the next; the app bar's title is not cut.
///
/// The suite lays the bars out in the test font, where every glyph is a
/// square em; Geist's are narrower or wider glyph by glyph, so the rows are
/// checked here, in the application's own fonts, too: at 360 x 760, where the
/// playback bar is at its narrowest, and at 1280 x 820, the desktop's first
/// window, where the rail beside the app bar leaves it least.
List<String> _barsShareTheirRows(WidgetTester tester) {
  final appBar = find.byType(AppBar);
  Finder inBar(Finder finder) => find.descendant(of: appBar, matching: finder);
  final searchButton = inBar(find.byTooltip('Search the library'));
  final title = inBar(find.text('Music'));

  final playback = find.byType(PlaybackBar);
  Finder inPlayback(Finder finder) =>
      find.descendant(of: playback, matching: finder);
  final transportRow = inPlayback(
    find.byWidgetPredicate(
      (widget) => widget is SizedBox && widget.height == PlaybackBar.height,
    ),
  );

  return [
    ..._sharedRow(tester, 'the app bar', appBar, [
      ('its title', title),
      (
        'the search',
        searchButton.evaluate().isNotEmpty
            ? searchButton
            : inBar(find.widgetWithIcon(TextField, Icons.search)),
      ),
      ('Statistics', inBar(find.byTooltip('Statistics'))),
      ('Preferences', inBar(find.byTooltip('Preferences'))),
    ]),
    if (title.evaluate().length == 1 &&
        tester.renderObject<RenderParagraph>(title).didExceedMaxLines)
      "Expected the app bar's title to be drawn whole.",
    if (transportRow.evaluate().length == 1 &&
        tester.getSize(transportRow).height != 72)
      "Expected the playback bar's row to be 72 px high.",
    ..._sharedRow(tester, 'the playback bar', transportRow, [
      ('its title', inPlayback(find.byType(SlidingText))),
      ('Previous track', inPlayback(find.byTooltip('Previous track'))),
      ('Pause', inPlayback(find.byTooltip('Pause'))),
      ('Next track', inPlayback(find.byTooltip('Next track'))),
    ]),
  ];
}

/// The faults of a row: each of [parts], named, is found once, inside [row]'s
/// height and the window's width, and ends before the next one begins.
List<String> _sharedRow(
  WidgetTester tester,
  String name,
  Finder row,
  List<(String, Finder)> parts,
) {
  if (row.evaluate().length != 1) return ['Expected one row for $name.'];
  final bounds = tester.getRect(row);
  final window = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  final faults = <String>[];
  Rect? previous;
  String? previousName;
  for (final (part, finder) in parts) {
    if (finder.evaluate().length != 1) {
      faults.add('Expected $name to show $part once.');
      continue;
    }
    final box = tester.getRect(finder);
    if (box.top < bounds.top || box.bottom > bounds.bottom) {
      faults.add('Expected $part ($box) inside the height of $name ($bounds).');
    }
    if (box.left < 0 || box.right > window) {
      faults.add('Expected $part ($box) inside the window.');
    }
    if (previous != null && previous.right > box.left) {
      faults.add(
        'Expected $previousName ($previous) to end before $part ($box) in '
        '$name.',
      );
    }
    previous = box;
    previousName = part;
  }
  return faults;
}

/// A check that a field has the focus, as the tap that opened the search
/// leaves it.
List<String> _searchFieldFocused(WidgetTester tester) => [
  if (!find
      .byType(EditableText)
      .evaluate()
      .any((element) => (element.widget as EditableText).focusNode.hasFocus))
    'Expected the search field to have the focus.',
];

/// A check that [plan]'s badge, wherever the bar draws one, ends before the
/// bar's next action begins.
///
/// The suite checks this in the test font, where every digit is as wide as
/// every other; Geist's digits are not, so it is checked here, in the
/// application's own fonts, too. The badge's room is measured at the widest
/// the label can get, so what can go wrong is a measure that is not the
/// widest:
///
/// - `shell-batch` (twelve records, "0/12" drawn) protects against the room
///   being lost altogether. It cannot see a measure taken on the wrong
///   digits: "12/12", the figure such a measure takes, is a whole glyph wider
///   than the "0/12" drawn.
/// - `shell-batch-short` (two records, "0/2" drawn) protects against that
///   measure: there "2/2" is narrower than "0/2" in Geist, and a badge
///   measured on it ran half a pixel over the statistics button at 768.
///
/// At 768 the bar must draw the badge, so the check cannot pass by finding
/// none.
List<String> Function(WidgetTester tester) _badgeClearOfTheNextAction(
  BatchPlan plan,
) => (tester) {
  final label = find.ancestor(
    of: find.descendant(
      of: find.byType(Badge),
      matching: find.text('0/${plan.units.length}'),
    ),
    matching: find.byType(Container),
  );
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  if (label.evaluate().isEmpty) {
    return [
      if (width == 768) 'Expected the bar to draw the batch as a badge at 768.',
    ];
  }
  final next = find.widgetWithIcon(IconButton, Icons.insights_outlined);
  if (next.evaluate().isEmpty) {
    return ['Expected the statistics button after the badge.'];
  }
  final drawn = tester.getRect(label.first);
  final after = tester.getRect(next);

  return [
    if (drawn.right > after.left)
      "Expected the badge's label ($drawn) to end before the next action "
          '($after).',
  ];
};

/// Pumps [screen] in the theme [mode], stored in the preferences as the
/// owner stores it.
Future<void> openScreen(
  WidgetTester tester,
  Screen screen,
  ThemeMode mode,
) async {
  final harness = await screen.open(tester, mode);
  if (harness.read(themeModeProvider) != mode) {
    throw StateError('The theme preference $mode did not apply.');
  }
  await _settle(tester);
}

/// The texts of [screen]'s `expects` the window does not show as it stands:
/// none of the texts containing one is drawn inside the window (see
/// `isInWindow`). Call it just before the shot; it moves nothing, so what it
/// checked is what the picture shows.
List<String> missingFromWindow(WidgetTester tester, Screen screen) => <String>[
  for (final text in screen.expects)
    if (!find
        .textContaining(text, findRichText: true)
        .evaluate()
        .any((element) => isInWindow(tester, element)))
      text,
];

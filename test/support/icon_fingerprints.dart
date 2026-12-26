/// Orpheus' icon set, pinned by length and fingerprint, so a test that needs
/// nothing outside this repository can tell Bifrost's mark from the blue lyre
/// `packaging/icon/make_icon.py` drew (or from any other file put in its
/// place). The fingerprint is 64-bit FNV-1a, written out below: it tells files
/// apart, it is no security check, and it needs no package.
///
/// The files come from the design system: Bifrost renders them into
/// `logos/orpheus/dist/` and this repository keeps a byte-for-byte copy of
/// each ([iconSources] says which file goes where; the app does not fetch them
/// at build time). One copy carries more than Bifrost's bytes: the adaptive
/// icon's XML keeps a comment of this repository's above Bifrost's elements,
/// and [iconBytes] reads it without that comment. The table below was
/// generated from that `dist/`, not from the copies, at the Bifrost commit
/// [iconSetCommit] names, so the tests show each copy is still Bifrost's file.
///
/// When Bifrost renders the set again: copy the files of its
/// `logos/orpheus/dist/` here as [iconSources] maps them (keeping the
/// adaptive icon's comment), then refresh the table (between the markers
/// below) with, from this repository's root and with Bifrost's checkout
/// beside it:
///
///     dart test/support/icon_fingerprints.dart --write [<dist>]
///     dart format test/support/icon_fingerprints.dart
///
/// (`dart`, not `dart run`, which would first run the build hooks of the
/// application's native dependencies.)
/// `<dist>` defaults to `../bifrost/logos/orpheus/dist`. Without `--write` it
/// prints the table instead of rewriting this file.
library;

import 'dart:convert';
import 'dart:io';

void main(List<String> arguments) {
  final paths = arguments.where((a) => !a.startsWith('--')).toList();
  final dist = paths.isEmpty ? '../bifrost/logos/orpheus/dist' : paths.first;
  final commit = Process.runSync('git', [
    '-C',
    dist,
    'log',
    '-1',
    '--format=%H',
    '--',
    '.',
  ]).stdout.toString().trim();

  final table = StringBuffer()
    ..writeln(
      '/// The Bifrost commit whose `logos/orpheus/dist/` the table was',
    )
    ..writeln('/// generated from.')
    ..writeln("const iconSetCommit = '$commit';")
    ..writeln()
    ..writeln(
      "/// Each file's path here to the length and fingerprint of Bifrost's.",
    )
    ..writeln('const iconFingerprints = <String, ({int length, String fnv})>{');
  for (final MapEntry(key: path, value: source) in iconSources.entries) {
    final bytes = File('$dist/$source').readAsBytesSync();
    table.writeln(
      "  '$path': (length: ${bytes.length}, fnv: '${fingerprint(bytes)}'),",
    );
  }
  table.writeln('};');

  if (!arguments.contains('--write')) {
    stdout.write(table);
    return;
  }
  final file = File('test/support/icon_fingerprints.dart');
  final source = file.readAsStringSync();
  const begin = '// BEGIN TABLE\n';
  const end = '// END TABLE';
  final start = source.lastIndexOf(begin);
  final stop = source.lastIndexOf(end);
  file.writeAsStringSync(
    '${source.substring(0, start + begin.length)}$table'
    '${source.substring(stop)}',
  );
}

/// The Android densities, from the smallest.
const androidDensities = ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'];

/// Each density's scale over mdpi.
const androidScale = {
  'mdpi': 1.0,
  'hdpi': 1.5,
  'xhdpi': 2.0,
  'xxhdpi': 3.0,
  'xxxhdpi': 4.0,
};

/// The Android layers of each density: the legacy icon, then the adaptive
/// icon's foreground and monochrome layers.
const androidLayers = [
  'ic_launcher',
  'ic_launcher_foreground',
  'ic_launcher_monochrome',
];

/// Where the Android resources live.
const androidRes = 'android/app/src/main/res';

/// The adaptive icon, whose copy keeps a comment of this repository's.
const adaptiveIcon = '$androidRes/mipmap-anydpi-v26/ic_launcher.xml';

/// Every file of the set: its path in this repository to its path in
/// Bifrost's `logos/orpheus/dist/`.
final iconSources = <String, String>{
  for (final density in androidDensities)
    for (final layer in androidLayers)
      '$androidRes/mipmap-$density/$layer.png':
          'android/res/mipmap-$density/$layer.png',
  for (final density in androidDensities)
    '$androidRes/drawable-$density/ic_notification.png':
        'android/res/drawable-$density/ic_notification.png',
  adaptiveIcon: 'android/res/mipmap-anydpi-v26/ic_launcher.xml',
  '$androidRes/values/ic_launcher_background.xml':
      'android/res/values/ic_launcher_background.xml',
  'windows/runner/resources/app_icon.ico': 'windows/app_icon.ico',
  'linux/runner/resources/app_icon.png': 'linux/icon-256.png',
  'assets/brand/mark.png': 'flutter/mark.png',
  'assets/brand/2.0x/mark.png': 'flutter/2.0x/mark.png',
  'assets/brand/3.0x/mark.png': 'flutter/3.0x/mark.png',
};

/// The bytes of the copy at [path] that are Bifrost's: the file itself, but
/// for the adaptive icon, read without the comment this repository keeps
/// above Bifrost's elements.
List<int> iconBytes(String path) {
  final bytes = File(path).readAsBytesSync();
  if (path != adaptiveIcon) return bytes;

  return utf8.encode(
    utf8.decode(bytes).replaceFirst(RegExp(r'<!--.*?-->\n', dotAll: true), ''),
  );
}

/// 64-bit FNV-1a of [bytes], as 16 hex digits.
String fingerprint(List<int> bytes) {
  var hash = 0xcbf29ce484222325;
  for (final byte in bytes) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  String half(int value) =>
      (value & 0xffffffff).toRadixString(16).padLeft(8, '0');
  return '${half(hash >>> 32)}${half(hash)}';
}

/// The width and height a PNG's header (IHDR) declares.
(int, int) pngSize(List<int> bytes) {
  int word(int at) =>
      bytes[at] << 24 |
      bytes[at + 1] << 16 |
      bytes[at + 2] << 8 |
      bytes[at + 3];
  return (word(16), word(20));
}

/// The fingerprints of the icons `packaging/icon/make_icon.py` drew, the blue
/// lyre: none may remain in the application.
const makeIconOutputs = {
  // android mipmap-mdpi/ic_launcher.png
  'f0443bf1f9a09ec2',
  // android mipmap-mdpi/ic_launcher_foreground.png
  '13ef99c2b16aec1f',
  // android mipmap-hdpi/ic_launcher.png
  '8331622ef9f228cf',
  // android mipmap-hdpi/ic_launcher_foreground.png
  '6cb9c3a824590552',
  // android mipmap-xhdpi/ic_launcher.png
  'd7226ce09852395f',
  // android mipmap-xhdpi/ic_launcher_foreground.png
  '66ea1a998ca123d8',
  // android mipmap-xxhdpi/ic_launcher.png
  '3896cf77b027e72e',
  // android mipmap-xxhdpi/ic_launcher_foreground.png
  'cb96ee504fa6f3b9',
  // android mipmap-xxxhdpi/ic_launcher.png
  '32a65c767e1bdcc9',
  // android mipmap-xxxhdpi/ic_launcher_foreground.png
  '08f23331a4904f70',
  // windows/runner/resources/app_icon.ico
  '1454b1f8b68534ce',
  // linux/runner/resources/app_icon.png
  'a41e9fa4bdbcc0c2',
  // packaging/icon/orpheus.png, the 1024 px master
  '0498d6f454deddee',
};

// BEGIN TABLE
/// The Bifrost commit whose `logos/orpheus/dist/` the table was
/// generated from.
const iconSetCommit = '5a277003c8faef0f7ddbdddfad6c065c341223b9';

/// Each file's path here to the length and fingerprint of Bifrost's.
const iconFingerprints = <String, ({int length, String fnv})>{
  'android/app/src/main/res/mipmap-mdpi/ic_launcher.png': (
    length: 1345,
    fnv: '14081c9ae23046cb',
  ),
  'android/app/src/main/res/mipmap-mdpi/ic_launcher_foreground.png': (
    length: 1642,
    fnv: 'a3964525d5388924',
  ),
  'android/app/src/main/res/mipmap-mdpi/ic_launcher_monochrome.png': (
    length: 1521,
    fnv: '458f6b2f9c4923a2',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher.png': (
    length: 1874,
    fnv: '91c42ece27ca5adc',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher_foreground.png': (
    length: 2597,
    fnv: 'bc93f8e33028a8dc',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher_monochrome.png': (
    length: 2449,
    fnv: '98ce5ef995ee6668',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher.png': (
    length: 2432,
    fnv: '54ea725343e0e3fd',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher_foreground.png': (
    length: 3731,
    fnv: 'cd3be00f9f718b28',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher_monochrome.png': (
    length: 3486,
    fnv: 'e9a6ff07194e0a76',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png': (
    length: 3851,
    fnv: '6af5662d2cce853a',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher_foreground.png': (
    length: 5144,
    fnv: 'c4a0a326e87d3ede',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher_monochrome.png': (
    length: 5100,
    fnv: '68bab4966849ad9a',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png': (
    length: 4929,
    fnv: 'c62baece10b55135',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_foreground.png': (
    length: 7813,
    fnv: '539de3a21ea33a13',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_monochrome.png': (
    length: 7307,
    fnv: '7face5c3627f6bae',
  ),
  'android/app/src/main/res/drawable-mdpi/ic_notification.png': (
    length: 551,
    fnv: 'bd3c45ee42857533',
  ),
  'android/app/src/main/res/drawable-hdpi/ic_notification.png': (
    length: 772,
    fnv: 'eda0f93d76533ca2',
  ),
  'android/app/src/main/res/drawable-xhdpi/ic_notification.png': (
    length: 1191,
    fnv: '305b9bfe8cc90920',
  ),
  'android/app/src/main/res/drawable-xxhdpi/ic_notification.png': (
    length: 1676,
    fnv: '403c04fe91fec914',
  ),
  'android/app/src/main/res/drawable-xxxhdpi/ic_notification.png': (
    length: 2442,
    fnv: 'db68ed63dfa2a3e5',
  ),
  'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml': (
    length: 334,
    fnv: '49a390e239477124',
  ),
  'android/app/src/main/res/values/ic_launcher_background.xml': (
    length: 121,
    fnv: '932682426d9d5522',
  ),
  'windows/runner/resources/app_icon.ico': (
    length: 49664,
    fnv: 'beff81bb2ec3763a',
  ),
  'linux/runner/resources/app_icon.png': (
    length: 6642,
    fnv: '8e923765928f3467',
  ),
  'assets/brand/mark.png': (length: 926, fnv: '6ba0ea427d831fe3'),
  'assets/brand/2.0x/mark.png': (length: 1737, fnv: '01fd377328f9aeaa'),
  'assets/brand/3.0x/mark.png': (length: 2432, fnv: '54ea725343e0e3fd'),
};
// END TABLE

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The suite draws in the test font, and in nothing else.
///
/// The suite runs as four bundles, each one process, and a font loaded into
/// a process cannot be put back: every file run after the one that loaded it
/// would measure its text in that font, and pass or fail by the order the
/// bundles happen to put the files in. The screenshot harness draws in the
/// application's fonts; it lives in `tool/`, outside the suite.
void main() {
  test('GivenTheSuitesFiles_WhenRead_ThenNoneLoadsRealFonts', () {
    final offenders = <String>[];

    for (final entity in Directory('test').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;

      // Compared with forward slashes whatever the platform walks with.
      final path = entity.path.replaceAll(r'\', '/');
      // This file names what it looks for.
      if (path.endsWith('/no_real_fonts_test.dart')) continue;

      final lines = entity.readAsLinesSync();
      for (final (index, line) in lines.indexed) {
        if (_loadsFonts.hasMatch(line)) {
          offenders.add('$path:${index + 1}: ${line.trim()}');
        }
      }
    }

    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('GivenEachWayToLoadAFont_WhenALineCallsIt_ThenTheGuardCatchesIt', () {
    for (final line in const [
      'setUpAll(loadBifrostFonts);',
      "final loader = FontLoader('Geist');",
      "await loadFontFromList(bytes, fontFamily: 'Geist');",
      'await loadAppFonts();',
    ]) {
      expect(_loadsFonts.hasMatch(line), isTrue, reason: line);
    }
  });
}

/// Bifrost's loader of every bundled font, Flutter's own, the engine's
/// loader of a font's bytes, or golden_toolkit's loader of an app's fonts.
final RegExp _loadsFonts = RegExp(
  r'\bloadBifrostFonts\b|\bFontLoader\(|\bloadFontFromList\b|\bloadAppFonts\b',
);

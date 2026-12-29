import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bifrost_ui/testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Which set of screenshots a run writes: `--dart-define=SHOTS=<set>`, and
/// `after` when the flag is absent.
const String screenshotSet = String.fromEnvironment(
  'SHOTS',
  defaultValue: 'after',
);

/// The name a theme goes by in a capture's file and in a recorded fault.
String themeName(Brightness brightness) =>
    brightness == Brightness.dark ? 'dark' : 'light';

/// The name a capture's file and its faults go by: `<name>_<theme>_<width>`.
String captureName(String name, Brightness brightness, int width) =>
    '${name}_${themeName(brightness)}_$width';

// --- Fonts ------------------------------------------------------------------

Future<void>? _fontsLoading;

/// What a run's text and icons are drawn with, said at the end of the run so
/// a capture is never read as drawn in a font the application ships.
final List<String> fontsUsed = <String>[];

/// Loads the fonts a capture is drawn with, so text is drawn with letters and
/// icons with glyphs instead of the test engine's boxes: the Material icons
/// and Bifrost's Geist and JetBrains Mono, all from the application's
/// `FontManifest.json` (`loadBifrostFonts` registers every family there).
///
/// Nothing else: a glyph Geist lacks (the ✓ of the about-exports table) is
/// drawn from JetBrains Mono, the fallback the theme's text names, and the
/// test engine falls back to no font by itself, so one that both lack is
/// drawn as a box, where a desktop or a phone would draw it in a font of the
/// system's.
///
/// Fails unless the icons are found. Call it once, before the first frame;
/// calling it again does nothing more.
///
/// The one place the fonts are chosen.
Future<void> loadScreenshotFonts() => _fontsLoading ??= _loadFonts();

Future<void> _loadFonts() async {
  final manifest = json.decode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<Object?>;
  final icons = manifest.cast<Map<String, Object?>>().where(
    (entry) => entry['family'] == 'MaterialIcons',
  );
  if (icons.isEmpty) {
    throw StateError(
      'The Material icons are not in the FontManifest.json: is '
      '`uses-material-design: true` still in pubspec.yaml?',
    );
  }
  final iconLoader = FontLoader('MaterialIcons');
  for (final font in icons.single['fonts']! as List<Object?>) {
    final asset = (font! as Map<String, Object?>)['asset']! as String;
    iconLoader.addFont(rootBundle.load(asset));
  }
  await iconLoader.load();
  fontsUsed.add('icons: MaterialIcons (the application bundle)');

  await loadBifrostFonts();
  fontsUsed.add(
    'text: Geist and JetBrains Mono (bifrost_ui, the application bundle)',
  );
}

// --- Captures ---------------------------------------------------------------

File _captureFile(String name, Brightness brightness, int width) => File(
  'build/screenshots/$screenshotSet/'
  '${captureName(name, brightness, width)}.png',
);

/// Deletes the file the capture [name] would be written to, so that a capture
/// that fails leaves no image of an earlier run behind it. Call it before the
/// screen is pumped.
void discardCapture(String name, Brightness brightness, int width) {
  final file = _captureFile(name, brightness, width);
  if (file.existsSync()) file.deleteSync();
}

/// Fails at once unless the run started at the repository's root: the
/// captures and the lists of faults are written to `build/screenshots/`,
/// relative to the directory the run started in.
void requireRepositoryRoot() {
  final pubspec = File('pubspec.yaml');
  if (!pubspec.existsSync() ||
      !pubspec.readAsStringSync().contains(
        RegExp(r'^name: orpheus$', multiLine: true),
      ) ||
      !File('tool/screenshots/capture_test.dart').existsSync()) {
    throw StateError(
      'Run the screenshot harness from the root of orpheus (where '
      'pubspec.yaml is), not from ${Directory.current.path}: '
      'flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=<set>',
    );
  }
}

/// Gives what is loaded outside the test's fake clock — a sleeve or a cover
/// being decoded — the real time it needs, then draws what it brought.
/// `pumpAndSettle` does not wait for it.
Future<void> settleImages(WidgetTester tester) async {
  for (var round = 0; round < 3; round++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
  }
}

/// Whether [element] is drawn in the window as it stands: laid out, its
/// middle inside the window and inside every clip above it (a scrolled list's
/// viewport, a dialog's rounded shape), and under no opacity of nought. A row
/// a list builds below the fold, ready to scroll in, is not drawn.
bool isInWindow(WidgetTester tester, Element element) {
  final object = element.renderObject;
  if (object is! RenderBox || !object.attached || !object.hasSize) {
    return false;
  }
  // Global coordinates are the window's physical pixels.
  var shown = Offset.zero & tester.view.physicalSize;
  RenderObject child = object;
  for (var parent = child.parent; parent != null; parent = parent.parent) {
    if (parent is RenderOpacity && parent.opacity == 0) return false;
    if (parent is RenderAnimatedOpacity && parent.opacity.value == 0) {
      return false;
    }
    if (parent.describeApproximatePaintClip(child) case final clip?) {
      shown = shown.intersect(
        MatrixUtils.transformRect(parent.getTransformTo(null), clip),
      );
    }
    child = parent;
  }
  final box = MatrixUtils.transformRect(
    object.getTransformTo(null),
    Offset.zero & object.size,
  );
  return shown.contains(box.center);
}

/// The element at the end of the tree's first-child chain: under the app's
/// Theme whatever the widgets in between are.
Element _leaf(WidgetTester tester) {
  Element leaf = tester.binding.rootElement!;
  var more = true;
  while (more) {
    more = false;
    leaf.visitChildren((child) {
      if (!more) {
        leaf = child;
        more = true;
      }
    });
  }
  return leaf;
}

/// Writes what the pumped window shows to
/// `build/screenshots/<set>/<name>_<theme>_<width>.png`, or to [to] where it
/// is given, at one pixel per logical pixel. Fails unless the app resolved the
/// [brightness] asked for: the capture would be written under the wrong name.
Future<void> capture(
  WidgetTester tester,
  String name,
  Brightness brightness, {
  File? to,
}) async {
  await settleImages(tester);

  final view = tester.view;
  final size = view.physicalSize / view.devicePixelRatio;
  final resolved = Theme.of(_leaf(tester)).brightness;
  if (resolved != brightness) {
    throw StateError(
      'The capture "$name" asked for the ${themeName(brightness)} theme (the '
      "stored theme preference), but the app's tree resolved the "
      '${themeName(resolved)} one.',
    );
  }
  final file = to ?? _captureFile(name, resolved, size.width.round());
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;

  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & size, pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    if (bytes == null) {
      throw StateError('Encoding ${file.path} as a PNG gave no bytes.');
    }
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

// --- Faults -----------------------------------------------------------------
//
// Two lists, kept apart on purpose. A layout overflow is a fault of the look,
// and the image shows where it is: the capture is written with the overflow's
// stripes in it, the screen is listed in `overflows.txt`, and the run goes
// on. Anything else a screen throws, and anything a capture itself throws, is
// a capture that cannot be trusted: it is listed in `exceptions.txt` and
// fails its test. Neither file exists unless something was listed in it.

File _faultFile(String name) => File('build/screenshots/$screenshotSet/$name');

final File _exceptionsFile = _faultFile('exceptions.txt');
final File _overflowsFile = _faultFile('overflows.txt');

int _exceptions = 0;
int _overflows = 0;

/// Deletes the set's `exceptions.txt` and `overflows.txt`, so an old run's
/// are never mistaken for this one's. Call it at the start of a run.
void clearRecordedFaults() {
  _exceptions = 0;
  _overflows = 0;
  _overflowsListed.clear();
  for (final file in <File>[_exceptionsFile, _overflowsFile]) {
    if (file.existsSync()) file.deleteSync();
  }
}

void _append(File file, String line) {
  file.parent.createSync(recursive: true);
  file.writeAsStringSync('$line\n', mode: FileMode.append);
}

/// Whether [details] is a layout overflow: the report a render object makes
/// when it is laid out larger than the room it was given ("A RenderFlex
/// overflowed by 98 pixels on the right."), and nothing else that happens to
/// use the word.
bool isOverflow(FlutterErrorDetails details) {
  final exception = details.exception;
  return exception is FlutterError &&
      RegExp(r'^A Render\w+ overflowed by ').hasMatch(exception.message);
}

/// The first line of [error] and, for an error the framework reports, the
/// widget that caused it, with the package and file it was created in when
/// the report says.
String describeFault(Object error, {FlutterErrorDetails? details}) {
  final lines = (details?.toString() ?? error.toString()).split('\n');
  final first = (details?.exceptionAsString() ?? error.toString())
      .split('\n')
      .first;
  final buffer = StringBuffer(first);
  final marker = lines.indexWhere(
    (line) => line.contains('error-causing widget was'),
  );

  if (marker >= 0 && marker + 1 < lines.length) {
    buffer.write(' | ${lines[marker + 1].trim()}');
    final created = lines
        .skip(marker + 1)
        .take(3)
        .map(
          (line) =>
              RegExp(r'[\w.-]+/lib/\S+:\d+:\d+').firstMatch(line)?.group(0),
        )
        .nonNulls;
    if (created.isNotEmpty) buffer.write(' at ${created.first}');
  }
  return buffer.toString();
}

/// The overflows listed so far, as their lines in `overflows.txt`.
final Set<String> _overflowsListed = <String>{};

/// Lists a layout overflow of the capture [capture] in `overflows.txt`, once:
/// the same message at the same place in the same capture (six tiles of a
/// grid, say, each laid out too wide) is one line.
void recordOverflow(String capture, FlutterErrorDetails details) {
  final line =
      '$capture: ${describeFault(details.exception, details: details)}';
  if (!_overflowsListed.add(line)) return;
  _append(_overflowsFile, line);
  _overflows++;
}

/// Lists a fault of the capture [capture] in `exceptions.txt`.
void recordException(String capture, String description) {
  _append(_exceptionsFile, '$capture: $description');
  _exceptions++;
}

/// Says loudly, at the end of a run, which fonts drew it, how many captures
/// overflowed and how many faults were recorded, and where each list is.
void reportRecordedFaults() {
  // ignore: avoid_print
  print('--- drawn with ${fontsUsed.join('; ')}');
  if (_overflows > 0) {
    // ignore: avoid_print
    print(
      '--- $_overflows layout overflow(s), drawn in their captures: '
      '${_overflowsFile.absolute.path}',
    );
  }
  if (_exceptions > 0) {
    // ignore: avoid_print
    print(
      '!!! $_exceptions exception(s) while capturing: '
      '${_exceptionsFile.absolute.path}',
    );
  }
}

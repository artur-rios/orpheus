// Captures the application's screens, in both themes and three window sizes,
// as PNG files:
//
//   flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=before
//
// On the DevOps Server, through the container wrapper, since `flutter test`
// builds native code against GTK there. The files are written to
// `build/screenshots/<SHOTS>/` (see `capture`). A screen laid out wider than
// its window is drawn as it overflows and listed in `overflows.txt`; anything
// else a capture throws is listed in `exceptions.txt` and fails its test (see
// `screenshot_support.dart`), as does a screen whose window does not show the
// texts its state is known by, or fails a check of its own; a capture that
// fails leaves no picture. The desktop's first window (1280 x 820) is
// checked as well, in the light theme, and not drawn. It
// lives outside `test/` on purpose: `tools/test_bundles.dart` reads `test/`
// only, so the suite never runs it, and it asserts nothing about the look.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'screens.dart';
import 'screenshot_support.dart';

const List<Size> _sizes = <Size>[
  Size(360, 760),
  Size(768, 1024),
  Size(1440, 900),
];

/// The size a first desktop launch opens at: checked, not drawn.
const Size _firstWindow = Size(1280, 820);

const List<(ThemeMode, Brightness)> _themes = <(ThemeMode, Brightness)>[
  (ThemeMode.light, Brightness.light),
  (ThemeMode.dark, Brightness.dark),
];

void main() {
  setUpAll(() async {
    requireRepositoryRoot();
    await loadScreenshotFonts();
    clearRecordedFaults();
  });
  tearDownAll(reportRecordedFaults);

  for (final screen in screens) {
    for (final (mode, brightness) in _themes) {
      for (final size in _sizes) {
        _shoot(screen, mode, brightness, size);
      }
    }
  }

  _shoot(
    screens.singleWhere((screen) => screen.name == 'music-artists'),
    ThemeMode.light,
    Brightness.light,
    _firstWindow,
    drawn: false,
  );
}

/// Draws [screen] in the theme [mode] and window [size], and writes it.
/// Where [drawn] is false the screen is opened and checked, and nothing is
/// written.
void _shoot(
  Screen screen,
  ThemeMode mode,
  Brightness brightness,
  Size size, {
  bool drawn = true,
}) {
  final width = size.width.round();
  final shot = drawn
      ? captureName(screen.name, brightness, width)
      : '${captureName(screen.name, brightness, width)} (checked, not drawn)';

  testWidgets(shot, (tester) async {
    // flutter_test paints every elevation shadow as a solid black outline;
    // the application draws a soft one. Put back before the framework checks
    // its debug variables.
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The platform says the other brightness, so the theme drawn is the one
    // the stored preference chose and nothing else.
    tester.platformDispatcher.platformBrightnessTestValue =
        brightness == Brightness.dark ? Brightness.light : Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    // Reduced motion, as the suite's own `pumpHarness` asks for it: the sound
    // bars' ticker, the story's timer and a sliding title then stand still,
    // so every screen comes to rest and is drawn the same way every run.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    if (screen.platform case final platform?) {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
    }
    discardCapture(screen.name, brightness, width);

    // What the framework reports while the screen is drawn is kept here and
    // sorted below, rather than failing the test at the first overflow.
    final reported = <FlutterErrorDetails>[];
    final faults = <String>[];
    final handler = FlutterError.onError;
    FlutterError.onError = reported.add;

    try {
      await openScreen(tester, screen, mode);
      // Looked for in the window as it is about to be drawn: a text built
      // below the fold, or under a clip, is not in the picture.
      final missing = missingFromWindow(tester, screen);
      for (final text in missing) {
        faults.add('Expected the window to show "$text", and it does not.');
      }
      // And what else the screen asks of its window, checked as it is about
      // to be drawn; not of the old app, which the "before" set records as
      // it was.
      final broken = screenshotSet == 'before'
          ? const <String>[]
          : screen.checks?.call(tester) ?? const <String>[];
      faults.addAll(broken);
      if (drawn && missing.isEmpty && broken.isEmpty) {
        await capture(tester, screen.name, brightness);
      }
    } on Object catch (error) {
      faults.add(describeFault(error));
    } finally {
      FlutterError.onError = handler;
    }

    // Sorted and described while the tree they name is still there.
    for (final details in reported) {
      if (isOverflow(details)) {
        recordOverflow(shot, details);
      } else {
        faults.add(describeFault(details.exception, details: details));
      }
    }
    for (final fault in faults) {
      recordException(shot, fault);
    }

    // The tree goes before the test ends, and with it what the screens keep:
    // the player's "open" flag is lowered only when its screen is disposed,
    // and a capture that left it raised would keep the next one from opening
    // the player. The container goes in the tear-down the harness
    // registered.
    await tester.pumpWidget(const SizedBox.shrink());

    if (faults.isNotEmpty) {
      // A picture of a capture that failed is not left to be mistaken for
      // the screen: it may have been written before the fault was reported.
      discardCapture(screen.name, brightness, width);
      fail('$shot: ${faults.join('\n')}');
    }
  });
}

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The light and dark themes: Bifrost's, in Orpheus' own accent.
///
/// Every screen reads its colours from `Theme.of(context).colorScheme` or
/// `BifrostColors.of(context)`, and the guard test in
/// `test/core/theme/no_colour_literal_test.dart` keeps colour literals out of
/// the application.
abstract final class AppTheme {
  /// The light theme.
  static ThemeData get light =>
      BifrostTheme.light(accent: BifrostAccents.orpheus);

  /// The dark theme.
  static ThemeData get dark =>
      BifrostTheme.dark(accent: BifrostAccents.orpheus);
}

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/core/theme/app_theme.dart';

/// The two themes are Bifrost's, in Orpheus' own accent.
void main() {
  /// The family the theme's text asks for: Geist, from the package that
  /// bundles it.
  const geist = 'packages/${BifrostFonts.package}/${BifrostFonts.sans}';

  test(
    'GivenTheLightTheme_WhenItsSchemeIsRead_ThenThePrimaryIsOrpheusRose',
    () {
      expect(AppTheme.light.brightness, Brightness.light);
      expect(
        AppTheme.light.colorScheme.primary,
        BifrostAccents.orpheus.light,
      );
    },
  );

  test(
    'GivenTheDarkTheme_WhenItsSchemeIsRead_ThenThePrimaryIsOrpheusRose',
    () {
      expect(AppTheme.dark.brightness, Brightness.dark);
      expect(AppTheme.dark.colorScheme.primary, BifrostAccents.orpheus.dark);
    },
  );

  test(
    'GivenEitherTheme_WhenItsTextIsRead_ThenTheFamilyIsGeist',
    () {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        final text = theme.textTheme;
        final styles = <String, TextStyle?>{
          'displayLarge': text.displayLarge,
          'headlineMedium': text.headlineMedium,
          'titleLarge': text.titleLarge,
          'titleMedium': text.titleMedium,
          'bodyLarge': text.bodyLarge,
          'bodyMedium': text.bodyMedium,
          'bodySmall': text.bodySmall,
          'labelLarge': text.labelLarge,
          'labelSmall': text.labelSmall,
        };
        for (final MapEntry(key: name, value: style) in styles.entries) {
          expect(
            style?.fontFamily,
            geist,
            reason: '${theme.brightness.name} $name',
          );
        }
      }
    },
  );
}

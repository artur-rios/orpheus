import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/core/di/providers.dart';
import 'package:orpheus/core/settings/in_memory_settings_store.dart';
import 'package:orpheus/features/data_export/presentation/about_exports_dialog.dart';
import 'package:orpheus/features/playback/domain/queue_continuation.dart';
import 'package:orpheus/features/shell/presentation/preferences_dialog.dart';

import '../../../support/dialogs.dart';
import '../../../support/fakes.dart';
import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The Preferences dialog's *Show auto playlists* switch.
void main() {
  Future<Harness> open(WidgetTester tester, {required bool shown}) async {
    final harness = Harness(
      settings: InMemorySettingsStore(showsAutoPlaylists: shown),
    );
    await tester.pumpHarness(harness, const _OpenPreferences());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    return harness;
  }

  Finder autoSwitch() => find.ancestor(
    of: find.text('Show auto playlists'),
    matching: find.byType(SwitchListTile),
  );

  testWidgets(
    'GivenAPreferenceCannotBeSaved_WhenItIsChanged_ThenTheNoteSitsAboveTheYourDataSection',
    (tester) async {
      final harness = Harness(settings: UnwritableSettingsStore());
      await tester.pumpHarness(harness, const _OpenPreferences());
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(autoSwitch());
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: autoSwitch(), matching: find.byType(Switch)),
      );
      await tester.pumpAndSettle();

      final note = find.text(
        'This applies now, but could not be saved for next time.',
      );
      expect(note, findsOneWidget);
      expect(
        tester.getTopLeft(note).dy,
        lessThan(tester.getTopLeft(find.text('Your data')).dy),
      );
    },
  );

  testWidgets(
    'GivenTheAutoPlaylistsShown_WhenThePreferencesOpen_ThenTheSwitchIsOn',
    (tester) async {
      await open(tester, shown: true);

      expect(tester.widget<SwitchListTile>(autoSwitch()).value, isTrue);
    },
  );

  testWidgets(
    'GivenTheAutoPlaylistsShown_WhenTheSwitchIsTurnedOff_ThenThatIsStored',
    (tester) async {
      final harness = await open(tester, shown: true);

      await tester.ensureVisible(autoSwitch());
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: autoSwitch(), matching: find.byType(Switch)),
      );
      await tester.pumpAndSettle();

      expect(harness.settings.showsAutoPlaylists, isFalse);
      expect(
        harness.read(preferencesControllerProvider).showsAutoPlaylists,
        isFalse,
      );
      expect(tester.widget<SwitchListTile>(autoSwitch()).value, isFalse);
    },
  );

  testWidgets(
    'GivenTheAutoPlaylistsHidden_WhenTheSwitchIsTurnedOn_ThenThatIsStored',
    (tester) async {
      final harness = await open(tester, shown: false);

      await tester.ensureVisible(autoSwitch());
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: autoSwitch(), matching: find.byType(Switch)),
      );
      await tester.pumpAndSettle();

      expect(harness.settings.showsAutoPlaylists, isTrue);
    },
  );

  testWidgets(
    'GivenThePreferences_WhenTheOwnerPicksWholeLibrary_ThenItIsStored',
    (tester) async {
      final harness = await open(tester, shown: true);
      final dropdown = find.text('When the queue ends');

      await tester.ensureVisible(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play anything from the library').last);
      await tester.pumpAndSettle();

      expect(
        harness.settings.getString(queueContinuationSettingsKey),
        'library',
      );
    },
  );

  group('the form', () {
    Future<void> openIn(
      WidgetTester tester,
      Size window, {
      Locale locale = const Locale('en'),
    }) async {
      await tester.pumpHarness(
        Harness(),
        const _OpenPreferences(),
        window: window,
        locale: locale,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'GivenAPhone_WhenPreferencesOpen_ThenItIsAFullScreenFormWithItsCloseAction',
      (tester) async {
        await openIn(tester, phoneWindow);

        expectFullScreenForm(tester, phoneWindow);
        expect(find.text('Preferences'), findsOneWidget);

        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();

        expect(find.byType(PreferencesDialog), findsNothing);
      },
    );

    testWidgets(
      'GivenThePreferences_WhenTheyOpen_ThenTheirHeadingsAreInTheTextColourNotTheAccent',
      (tester) async {
        // One rule for every heading: the accent marks the primary action,
        // the selected item and focus, and a heading is none of them.
        await openIn(tester, desktopWindow);

        final colours = BifrostColors.of(
          tester.element(find.byType(PreferencesDialog)),
        );
        for (final heading in ['Appearance', 'Playback', 'Lyrics', 'Updates']) {
          final drawn = tester
              .renderObject<RenderParagraph>(
                find.descendant(
                  of: find.byType(PreferencesDialog),
                  matching: find.text(heading),
                ),
              )
              .text
              .style
              ?.color;
          expect(drawn, colours.text, reason: heading);
        }
      },
    );

    testWidgets(
      'GivenADesktop_WhenPreferencesOpen_ThenItIsACentredDialogNoWiderThanBifrostsDialogMax',
      (tester) async {
        await openIn(tester, desktopWindow);

        expectCentredDialog(tester, desktopWindow);
        // Done stays where it is while the body scrolls: below the last
        // section, inside the window.
        final done = tester.getRect(find.widgetWithText(FilledButton, 'Done'));
        expect(done.bottom, lessThanOrEqualTo(dialogCard(tester).bottom));
      },
    );

    // At twice the text size on a small phone every section is reached by
    // scrolling and nothing overflows: not even the theme's and the
    // language's dropdowns, whose choices ("Follow the system" in the test
    // font, every glyph a square em) are wider than the field and end in an
    // ellipsis.
    for (final (language, locale, sections, done) in [
      (
        'English',
        const Locale('en'),
        ['Appearance', 'Playback', 'Lyrics', 'Updates', 'Volume', 'Your data'],
        'Done',
      ),
      (
        'Portuguese',
        const Locale('pt', 'BR'),
        [
          'Aparência',
          'Reprodução',
          'Letras',
          'Atualizações',
          'Volume',
          'Seus dados',
        ],
        'Concluído',
      ),
    ]) {
      testWidgets(
        'GivenAPhoneAtTwiceTheTextSizeIn${language}_WhenPreferencesOpen_ThenEverySectionIsReachedAndNothingOverflows',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          const small = Size(360, 640);
          await openIn(tester, small, locale: locale);
          expect(tester.takeException(), isNull);

          final body = find
              .descendant(
                of: find.byType(PreferencesDialog),
                matching: find.byType(Scrollable),
              )
              .first;
          for (final section in sections) {
            await tester.scrollUntilVisible(
              find.text(section),
              100,
              scrollable: body,
            );
            final seen = tester.getRect(find.text(section));
            expect(seen.top, greaterThanOrEqualTo(0), reason: section);
            expect(
              seen.bottom,
              lessThanOrEqualTo(small.height),
              reason: section,
            );
            expect(tester.takeException(), isNull, reason: section);
          }
          // Done is pinned in the window, whatever was scrolled.
          final pinned = tester.getRect(
            find.widgetWithText(FilledButton, done),
          );
          expect(pinned.bottom, lessThanOrEqualTo(small.height));
        },
      );
    }

    // About these exports opens over the preferences: on a phone a form over
    // a form. Each way out closes the top one only.
    for (final (name, leave) in <(String, Future<void> Function(WidgetTester))>[
      ('ItsCloseAction', (tester) => tester.tap(find.byTooltip('Close').last)),
      ('Back', (tester) => tester.binding.handlePopRoute()),
      (
        'ItsCloseButton',
        (tester) => tester.tap(find.widgetWithText(FilledButton, 'Close')),
      ),
    ]) {
      testWidgets(
        'GivenAboutTheExportsOverThePreferencesOnAPhone_WhenItIsLeftBy${name}_ThenOnlyItCloses',
        (tester) async {
          await openIn(tester, phoneWindow);
          await tester.ensureVisible(find.text('About these exports'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('About these exports'));
          await tester.pumpAndSettle();
          expect(find.byType(AboutExportsDialog), findsOneWidget);
          expect(find.byType(Dialog), findsNWidgets(2));

          await leave(tester);
          await tester.pumpAndSettle();

          expect(find.byType(AboutExportsDialog), findsNothing);
          expect(find.byType(PreferencesDialog), findsOneWidget);
          expectFullScreenForm(tester, phoneWindow);
        },
      );
    }
  });
}

/// A button that opens the preferences, so the dialog has a navigator.
class _OpenPreferences extends StatelessWidget {
  const _OpenPreferences();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Builder(
      builder: (context) => TextButton(
        onPressed: () => PreferencesDialog.show(context),
        child: const Text('open'),
      ),
    ),
  );
}

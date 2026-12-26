import 'package:bifrost_ui/testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/features/playback/presentation/album_art.dart';
import 'package:orpheus/features/playback/presentation/music_library_view.dart';
import 'package:orpheus/features/shell/presentation/shell_screen.dart';

import '../../../support/entries.dart';
import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The rows of artists and records on a phone, drawn in the fonts the app
/// ships: where a name breaks depends on the width of its letters, which the
/// test font's square boxes do not have.
void main() {
  setUpAll(loadBifrostFonts);

  // The screenshot harness' own artists and records.
  const records = [
    ('Ana Lua', 'Cartas ao Vento'),
    ('Northern Static', 'Signal Fires'),
    ('Harbour Lights Orchestra', 'Nocturnes for a Sleeping City'),
    ('Mono Lake', 'Glass'),
    ('Juniper & the Owls', 'Kitchen Table Songs'),
    ('Tiago Serra', 'Quiet Hours'),
    (
      'Velvet Arcade',
      'The Unbearably Long Title of a Record That Will Not Fit on Any '
          'Screen You Own',
    ),
    ('Quiet Engines', 'Blue Hour Sessions'),
  ];
  // Nineteen tracks a record, so an artist's row says "19 tracks", as the
  // longest count in the harness does.
  final library = [
    for (final (i, (artist, album)) in records.indexed)
      for (var track = 1; track <= 19; track++)
        entry(
          id: '$i-$track',
          title: 'Song $i $track',
          artist: artist,
          album: album,
          track: track,
        ),
  ];

  // In the shell, inside its page inset, as an owner sees them.
  Widget area() => const ShellScreen();

  Finder row(String name) =>
      find.ancestor(of: find.text(name), matching: find.byType(ListTile));

  /// The words [name]'s title is broken inside: each word in which a letter
  /// starts a line below the letter before it.
  List<String> wordsBrokenIn(WidgetTester tester, String name) {
    final title = tester.renderObject<RenderParagraph>(find.text(name));
    Rect? box(int at) {
      final boxes = title.getBoxesForSelection(
        TextSelection(baseOffset: at, extentOffset: at + 1),
      );

      return boxes.isEmpty ? null : boxes.first.toRect();
    }

    final words = <String>[];
    for (var at = 1; at < name.length; at++) {
      final before = box(at - 1);
      final after = box(at);
      if (before == null || after == null) continue;
      if (after.top > before.top + 1 &&
          name[at - 1] != ' ' &&
          name[at] != ' ') {
        final start = name.lastIndexOf(' ', at) + 1;
        final end = name.indexOf(' ', at);
        words.add(name.substring(start, end < 0 ? name.length : end));
      }
    }

    return words;
  }

  /// Whether [word] is wider than the line of [name]'s title, drawn in its
  /// style: a word no text widget can keep whole on one line.
  bool widerThanTheLine(WidgetTester tester, String name, String word) {
    final title = tester.renderObject<RenderParagraph>(find.text(name));
    final painter = TextPainter(
      text: TextSpan(text: word, style: title.text.style),
      textDirection: TextDirection.ltr,
      textScaler: title.textScaler,
    )..layout();
    addTearDown(painter.dispose);

    return painter.width > title.size.width;
  }

  for (final view in ['Artists', 'Albums']) {
    testWidgets('GivenArtistsWithTwoWordNamesOnAPhone_WhenTheRowsAreDrawn_ThenNoNameBreaksInsideAWord'
        ' ($view)', (tester) async {
      await tester.pumpHarness(
        Harness(library: library),
        area(),
        window: const Size(360, 800),
      );
      await tester.tap(find.text(view));
      await tester.pumpAndSettle();

      final names = view == 'Artists'
          ? {for (final (artist, _) in records) artist}
          : {for (final (_, album) in records) album};
      final list = find
          .descendant(
            of: find.byType(MusicLibraryView),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      for (final name in names) {
        // From the top each time: the names are not in the list's order.
        await tester.drag(list, const Offset(0, 5000));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text(name), 60, scrollable: list);
        await tester.pumpAndSettle();
        // One word of the harness' names is wider than a phone's name
        // room: "Unbearably", which no text widget keeps whole on a line
        // without being measured. It is the only word allowed a break.
        final broken = wordsBrokenIn(tester, name);
        expect(broken, everyElement('Unbearably'), reason: name);
        for (final word in broken) {
          expect(widerThanTheLine(tester, name, word), isTrue, reason: word);
        }
      }
    });
  }

  testWidgets(
    'GivenArtistsOnAPhone_WhenTheRowsAreDrawn_ThenTheirTrackCountsAreWhole',
    (tester) async {
      await tester.pumpHarness(
        Harness(library: library),
        area(),
        window: const Size(360, 800),
      );

      for (final count in find.text('19 tracks').evaluate()) {
        expect(
          (count.renderObject! as RenderParagraph).didExceedMaxLines,
          isFalse,
        );
      }
      expect(find.text('19 tracks'), findsWidgets);
    },
  );

  testWidgets(
    'GivenALongOneWordNameOnAPhone_WhenTheRowsAreDrawn_ThenItIsCutOnItsOneLine',
    (tester) async {
      const word = 'Supercalifragilisticexpialidocious';
      await tester.pumpHarness(
        Harness(
          library: [
            entry(id: '1', title: 'One', artist: word, album: 'Record'),
            entry(id: '2', title: 'Two', artist: 'Ana Lua', album: 'Other'),
          ],
        ),
        area(),
        window: const Size(360, 800),
      );

      final long = tester.renderObject<RenderParagraph>(find.text(word));
      final short = tester.renderObject<RenderParagraph>(find.text('Ana Lua'));
      expect(long.didExceedMaxLines, isTrue);
      expect(long.size.height, short.size.height);
    },
  );

  for (final (width, start, end) in const [
    (360.0, 8.0, 0.0),
    (768.0, 16.0, 16.0),
  ]) {
    testWidgets(
      'GivenTheArtistsAt${width.round()}_WhenTheRowsAreDrawn_ThenTheirPaddingIs'
      '${start.round()}And${end.round()}',
      (tester) async {
        await tester.pumpHarness(
          Harness(library: library),
          area(),
          window: Size(width, 900),
        );

        final tile = tester.getRect(row('Ana Lua'));
        final cover = tester.getRect(
          find.descendant(of: row('Ana Lua'), matching: find.byType(AlbumArt)),
        );
        final menu = tester.getRect(
          find.descendant(
            of: row('Ana Lua'),
            matching: find.widgetWithIcon(IconButton, Icons.more_vert),
          ),
        );
        final name = tester.getRect(find.text('Ana Lua'));
        expect(cover.left - tile.left, start);
        expect(tile.right - menu.right, end);
        expect(name.left - cover.right, width < 600 ? 12.0 : 16.0);
        // The buttons keep their whole targets, and the cover its size.
        expect(menu.width, greaterThanOrEqualTo(48));
        expect(cover.width, 44);
      },
    );
  }

  group('the selection bar on a phone', () {
    // 129 songs: 128 picked leaves "Select all" in the bar, the tightest
    // the bar gets.
    final songs = [
      for (var n = 0; n < 129; n++)
        entry(
          id: 's$n',
          title: 'Song ${n.toString().padLeft(3, '0')}',
          artist: 'Band',
          album: 'Record',
          track: n + 1,
        ),
    ];

    /// The Songs view at 360 × 640 in [locale], with [picked] songs picked.
    Future<void> pick(
      WidgetTester tester,
      int picked, {
      Locale locale = const Locale('en'),
    }) async {
      await tester.pumpHarness(
        Harness(library: songs),
        area(),
        window: const Size(360, 640),
        locale: locale,
      );
      await tester.tap(
        find.text(locale.languageCode == 'en' ? 'Songs' : 'Faixas'),
      );
      await tester.pumpAndSettle();
      await tester.longPress(row('Song 000'));
      await tester.pumpAndSettle();
      if (picked == 128) {
        await tester.tap(
          find.byTooltip(
            locale.languageCode == 'en' ? 'Select all' : 'Selecionar tudo',
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(row('Song 000'));
        await tester.pumpAndSettle();
      } else {
        for (var n = 1; n < picked; n++) {
          await tester.tap(row('Song ${n.toString().padLeft(3, '0')}'));
          await tester.pumpAndSettle();
        }
      }
    }

    /// The count's paragraph, as drawn and as laid out, and its box.
    ({RenderParagraph text, Rect drawn, Rect box}) countOf(
      WidgetTester tester,
      String count,
    ) => (
      text: tester.renderObject<RenderParagraph>(find.text(count)),
      drawn: tester.getRect(find.text(count)),
      box: tester.getRect(
        find
            .ancestor(of: find.text(count), matching: find.byType(Expanded))
            .first,
      ),
    );

    testWidgets(
      'GivenThreePickedOnA360Phone_WhenTheBarShows_ThenTheCountIsWholeAtItsNaturalSize',
      (tester) async {
        await pick(tester, 3);

        final count = countOf(tester, '3 selected');
        expect(count.text.didExceedMaxLines, isFalse);
        // Not scaled: drawn as wide as it is laid out.
        expect(count.drawn.width, closeTo(count.text.size.width, 0.01));
        expect(count.drawn.right, lessThanOrEqualTo(count.box.right));
        expect(find.byTooltip('Select all'), findsOneWidget);
      },
    );

    for (final (locale, text) in const [
      (Locale('en'), '128 selected'),
      (Locale('pt', 'BR'), '128 selecionadas'),
    ]) {
      testWidgets(
        'GivenAThreeDigitCountOnA360Phone_WhenTheBarShows_ThenItIsWhole'
        ' (${locale.languageCode})',
        (tester) async {
          await pick(tester, 128, locale: locale);

          final count = countOf(tester, text);
          expect(count.text.didExceedMaxLines, isFalse);
          // Whole inside its box, drawn smaller where it must be.
          expect(count.drawn.left, greaterThanOrEqualTo(count.box.left));
          expect(count.drawn.right, lessThanOrEqualTo(count.box.right + 0.01));
          expect(
            find.byTooltip(
              locale.languageCode == 'en' ? 'Select all' : 'Selecionar tudo',
            ),
            findsOneWidget,
          );
        },
      );
    }

    testWidgets(
      'GivenAThreeDigitCountOnA360PhoneWithLargeText_WhenTheBarShows_ThenNothingOverflowsAndItIsWhole',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await pick(tester, 128);

        expect(tester.takeException(), isNull);
        final count = countOf(tester, '128 selected');
        expect(count.text.didExceedMaxLines, isFalse);
        expect(count.drawn.right, lessThanOrEqualTo(count.box.right + 0.01));
        for (final tooltip in [
          'Stop selecting',
          'Select all',
          'Edit tags…',
          'Add to playlist…',
        ]) {
          final button = find.byTooltip(tooltip);
          expect(button, findsOneWidget, reason: tooltip);
          expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        }
      },
    );
  });
}

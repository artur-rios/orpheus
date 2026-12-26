import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/features/playback/presentation/album_art.dart';
import 'package:orpheus/features/playback/presentation/music_library_view.dart';
import 'package:orpheus/features/shell/presentation/shell_screen.dart';

import '../../../support/entries.dart';
import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The rows of artists and records on a phone.
///
/// Drawn in the test font, as the whole suite is: a font loaded here would
/// stay loaded for every file run after this one in the same bundle. In it
/// every glyph, the space included, is as wide as the text is high, so a
/// name's width is its length times the advance. On a 360 phone the name's
/// column of a row with three buttons is 84 px and a name's advance 15.3 px
/// (15.5 px type): five glyphs a line. So the names below keep their words
/// to five letters, and those words always fit a line; "Unbearably", ten,
/// is the one word wider than the line.
void main() {
  const records = [
    ('Ana Lua', 'Rain Songs'),
    ('Mono Lake', 'Glass'),
    ('Tiago Serra', 'Quiet Hours'),
    ('Pine Owls', 'Blue Hour'),
    ('Rosa Mar', 'Unbearably Long'),
    ('Tide', 'Salt Roads'),
    ('Lena Bloom', 'Night Tapes'),
    ('Ruth Cole', 'Paper Boats'),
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
        // One word of these names is wider than a phone's name room:
        // "Unbearably", which no text widget keeps whole on a line without
        // being measured. It is the only word allowed a break.
        final broken = wordsBrokenIn(tester, name);
        expect(broken, everyElement('Unbearably'), reason: name);
        for (final word in broken) {
          expect(widerThanTheLine(tester, name, word), isTrue, reason: word);
        }
        // Every name of two words is wider than a line here, so each does
        // take its second line: the breaks checked above happened.
        if (name.contains(' ')) {
          final title = tester.renderObject<RenderParagraph>(find.text(name));
          expect(
            title.size.height,
            greaterThan(title.text.style!.fontSize! * 1.5),
            reason: '$name on two lines',
          );
        }
        // And the one word wider than the line is broken, by the allowance.
        if (name == 'Unbearably Long') expect(broken, ['Unbearably']);
      }
    });
  }

  testWidgets(
    'GivenArtistsOnAPhone_WhenTheRowsAreDrawn_ThenTheirTrackCountsAreWhole',
    (tester) async {
      // "19 tracks" is nine glyphs of 13.5 px in the test font, 121.5 px:
      // wider than a 360 phone's 84 px column, which fits it in the app's
      // own font. At 411 the column is 135 px.
      await tester.pumpHarness(
        Harness(library: library),
        area(),
        window: const Size(411, 800),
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
    'GivenTheNarrowestPhone_WhenTheArtistsAreDrawn_ThenANamesColumnIsAtLeast84Wide',
    (tester) async {
      // The room a name has at 360 behind a row's three buttons, which the
      // tests at 411 and 440 no longer measure.
      await tester.pumpHarness(
        Harness(library: library),
        area(),
        window: const Size(360, 800),
      );

      final name = tester.renderObject<RenderParagraph>(find.text('Ana Lua'));
      expect(name.constraints.maxWidth, greaterThanOrEqualTo(84));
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
            // One word that fits the line, so one line high.
            entry(id: '2', title: 'Two', artist: 'Ana', album: 'Other'),
          ],
        ),
        area(),
        window: const Size(360, 800),
      );

      final long = tester.renderObject<RenderParagraph>(find.text(word));
      final short = tester.renderObject<RenderParagraph>(find.text('Ana'));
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

  // The phone's row reserves its height with an unseen box of blank lines,
  // and a screen reader reads the row as it always has: the cover, the name,
  // then its line, with nothing between them. From the medium tier up the
  // row is still the one it was before the redesign, which reads the same.
  for (final width in const [360.0, 768.0]) {
    testWidgets(
      'GivenTheArtistsAt${width.round()}_WhenARowIsRead_ThenItsLabelIsItsCoverNameAndLineAlone',
      (tester) async {
        await tester.pumpHarness(
          Harness(library: library),
          area(),
          window: Size(width, 900),
        );

        expect(
          tester.getSemantics(row('Ana Lua')).label,
          'Album cover\nAna Lua\n19 tracks',
        );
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

    /// The Songs view [width] wide and 640 high in [locale], with [picked]
    /// songs picked.
    Future<void> pick(
      WidgetTester tester,
      int picked, {
      Locale locale = const Locale('en'),
      double width = 360,
    }) async {
      await tester.pumpHarness(
        Harness(library: songs),
        area(),
        window: Size(width, 640),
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
      'GivenThreePickedOnAPhoneWithRoomForTheCount_WhenTheBarShows_ThenTheCountIsWholeAtItsNaturalSize',
      (tester) async {
        // "3 selected" is ten glyphs of 15 px in the test font, 150 px: a 360
        // phone leaves the count 88 px (it fits there in the app's own
        // font), a 440 one 168.
        await pick(tester, 3, width: 440);

        final count = countOf(tester, '3 selected');
        expect(count.text.didExceedMaxLines, isFalse);
        // Not scaled: drawn as wide as it is laid out.
        expect(count.drawn.width, closeTo(count.text.size.width, 0.01));
        expect(count.drawn.right, lessThanOrEqualTo(count.box.right));
        expect(find.byTooltip('Select all'), findsOneWidget);
      },
    );

    testWidgets(
      'GivenThreePickedOnA360Phone_WhenTheBarShows_ThenTheCountsBoxIsAtLeast88Wide',
      (tester) async {
        // The room the narrowest phone leaves the count, which the test at
        // 440 no longer measures.
        await pick(tester, 3);

        final count = countOf(tester, '3 selected');
        expect(count.box.width, greaterThanOrEqualTo(88));
        expect(count.drawn.right, lessThanOrEqualTo(count.box.right + 0.01));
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

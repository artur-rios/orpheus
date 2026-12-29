import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orpheus/core/di/providers.dart';
import 'package:orpheus/features/playback/presentation/album_art.dart';
import 'package:orpheus/features/playback/presentation/queue_view.dart';

import '../../../support/entries.dart';
import '../../../support/pump.dart';
import '../../../support/test_container.dart';

/// The queue: how its rows tell the playing track and a skipped one.
void main() {
  final record = [
    for (final (i, title) in ['Gone', 'Here', 'Next'].indexed)
      entry(
        id: '$i',
        title: title,
        artist: 'Band',
        album: 'Record',
        track: i + 1,
      ),
  ];

  /// The queue of [record], its first track skipped as gone and its second
  /// playing.
  Future<Harness> queue(WidgetTester tester) async {
    final harness = Harness(
      library: record,
      missingTracks: {record.first.file.path},
    );
    await tester.pumpHarness(harness, const Scaffold(body: QueueView()));
    await harness
        .read(audioPlaybackControllerProvider.notifier)
        .playAlbum(record.first.file);
    await tester.pumpAndSettle();

    return harness;
  }

  Finder row(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(ListTile));

  testWidgets(
    'GivenATrackWasSkipped_WhenTheQueueIsDrawn_ThenItIsStruckThroughInTheMutedTone',
    (tester) async {
      await queue(tester);

      final colours = BifrostColors.of(tester.element(row('Gone')));
      final style = tester.widget<Text>(find.text('Gone')).style;
      expect(style?.decoration, TextDecoration.lineThrough);
      expect(style?.color, colours.muted);
      expect(tester.widget<Text>(find.text('Next')).style?.decoration, isNull);
    },
  );

  testWidgets(
    'GivenATrackIsPlaying_WhenTheQueueIsDrawn_ThenItsRowIsSelectedAndMarkedInTheAccent',
    (tester) async {
      await queue(tester);

      final colours = BifrostColors.of(tester.element(row('Here')));
      expect(tester.widget<ListTile>(row('Here')).selected, isTrue);
      expect(tester.widget<ListTile>(row('Next')).selected, isFalse);
      final mark = tester.widget<Icon>(
        find.descendant(
          of: row('Here'),
          matching: find.byWidgetPredicate(
            (widget) => widget is Icon && widget.semanticLabel == 'Playing now',
          ),
        ),
      );
      expect(mark.color, colours.accent);
    },
  );

  testWidgets('GivenAQueue_WhenItIsDrawn_ThenEachCoverHasBifrostsCoverCorner', (
    tester,
  ) async {
    await queue(tester);

    final covers = find.byType(AlbumArt);
    expect(covers, findsNWidgets(3));
    for (final cover in covers.evaluate()) {
      expect((cover.widget as AlbumArt).radius, BifrostRadius.cover);
    }
  });
}

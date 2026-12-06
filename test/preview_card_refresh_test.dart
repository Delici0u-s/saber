import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/home/masonry_files.dart';
import 'package:saber/components/home/preview_card.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// A card on the home page shows its note's preview again only when the
/// preview is written, without a blank moment, and stays the same card
/// when the list reorders.
void main() {
  setUp(() async {
    FlavorConfig.setup();
    setupMockPathProvider();
    await FileManager.init(shouldWatchRootDirectory: false);
  });

  testWidgets('thumbnails reload only when the preview changes', (
    tester,
  ) async {
    final notes = ['/refresh a', '/refresh b'];
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.red, BlendMode.src);
      final image = await recorder.endRecording().toImage(4, 4);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
      for (final note in notes) {
        await FileManager.writeFile('$note${Editor.extension}', [
          0,
        ], awaitWrite: true);
        await FileManager.writeFile(
          '$note${Editor.extension}.p',
          png,
          awaitWrite: true,
        );
      }
    });

    var files = notes;
    late StateSetter setFiles;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                setFiles = setState;
                return CustomScrollView(
                  slivers: [
                    MasonryFiles(
                      crossAxisCount: 2,
                      files: files,
                      selectedFiles: ValueNotifier([]),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Finder cardOf(String note) => find.byWidgetPredicate(
      (widget) => widget is PreviewCard && widget.filePath == note,
    );
    // The thumbnail's version (see the card's AnimatedSwitcher).
    int thumbnailOf(String note) =>
        (tester
                    .widget(
                      find
                          .descendant(
                            of: cardOf(note),
                            matching: find.byWidgetPredicate(
                              (widget) => widget.key is ValueKey<int>,
                            ),
                          )
                          .first,
                    )
                    .key!
                as ValueKey<int>)
            .value;
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pumpAndSettle();
      }
    }

    final before = thumbnailOf(notes[0]);

    // The note itself written (e.g. saved): its preview isn't new yet.
    FileManager.broadcastFileWrite(.write, '${notes[0]}${Editor.extension}');
    await settle();
    expect(thumbnailOf(notes[0]), before);

    // Its preview written: shown again, once.
    FileManager.broadcastFileWrite(.write, '${notes[0]}${Editor.extension}.p');
    await settle();
    expect(thumbnailOf(notes[0]), before + 1);
    expect(
      find.descendant(of: cardOf(notes[0]), matching: find.byType(Image)),
      findsOneWidget,
    );

    // Reordered (the note just closed goes first): the same cards.
    final state = tester.state(cardOf(notes[0]));
    setFiles(() => files = notes.reversed.toList());
    await tester.pumpAndSettle();
    expect(tester.state(cardOf(notes[0])), same(state));
    expect(thumbnailOf(notes[0]), before + 1);
  });
}

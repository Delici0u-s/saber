import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/toolbar/editor_bottom_sheet.dart';
import 'package:saber/components/toolbar/select_modal.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/selection_clipboard.dart';
import 'package:saber/data/editor/selection_transform.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:sbn/has_size.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  FlavorConfig.setup();
  tearDown(() => SelectionClipboard.current = null);

  Stroke line(EditorPage page, int pageIndex, Offset from, Offset to) =>
      Stroke(
          color: Stroke.defaultColor,
          pressureEnabled: false,
          options: StrokeOptions(size: 4),
          pageIndex: pageIndex,
          page: HasSize(page.size),
          toolId: .fountainPen,
        )
        ..addPoint(from)
        ..addPoint(to);

  // Just enough of a file for the test: its bytes are carried, not decoded.
  final pictureBytes = Uint8List.fromList(List.generate(64, (i) => i));

  test('copied from one note, pasted into another after it is gone', () async {
    final from = EditorCoreInfo(filePath: '/from')
      ..pages.addAll([EditorPage(), EditorPage()]);
    final source = from.pages[1];
    final stroke = line(
      source,
      1,
      const Offset(100, 100),
      const Offset(300, 200),
    );
    final picture = PngEditorImage(
      id: 7,
      extension: '.png',
      imageProvider: MemoryImage(pictureBytes),
      pageIndex: 1,
      pageSize: source.size,
      onMoveImage: null,
      onDeleteImage: null,
      onMiscChange: null,
      onLoad: null,
      assetCache: AssetCache(),
      dstRect: const Rect.fromLTWH(250, 150, 100, 80),
    );
    final clip = (await SelectionClipboard.of([stroke], [picture]))!;
    final before = SelectionBox.boundsOf([stroke], [picture])!;
    expect(clip.bounds, before);
    from.dispose();

    final into = EditorCoreInfo(filePath: '/into')..pages.add(EditorPage());
    into.nextImageId = 3;
    const at = Offset(500, 700);
    final pasted = clip.pasteInto(into, pageIndex: 0, at: at);
    expect(pasted.strokes, hasLength(1));
    expect(pasted.images, hasLength(1));
    final after = SelectionBox.boundsOf(pasted.strokes, pasted.images)!;
    expect(after.size.width, moreOrLessEquals(before.width, epsilon: 0.5));
    expect(after.center.dx, moreOrLessEquals(at.dx, epsilon: 0.5));
    expect(after.center.dy, moreOrLessEquals(at.dy, epsilon: 0.5));
    expect(pasted.strokes.single.pageIndex, 0);
    expect(pasted.images.single.pageIndex, 0);
    expect(pasted.images.single.id, 3, reason: 'a new id from the note');
    expect(into.nextImageId, 4);
    final pastedPicture = pasted.images.single as PngEditorImage;
    expect(
      (pastedPicture.imageProvider as MemoryImage).bytes,
      pictureBytes,
      reason: 'its file came along',
    );

    // Pasting twice gives separate copies.
    final again = clip.pasteInto(into, pageIndex: 0, at: at);
    expect(identical(again.strokes.single, pasted.strokes.single), isFalse);
  });

  testWidgets('a picture for other apps: the ink, at its size', (tester) async {
    final note = EditorCoreInfo(filePath: '/picture')..pages.add(EditorPage());
    final page = note.pages.first;
    final stroke = line(
      page,
      0,
      const Offset(100, 100),
      const Offset(300, 150),
    );
    final clip = (await SelectionClipboard.of([stroke], const []))!;
    final bytes = (await tester.runAsync(() async {
      final image = await clip.picture(note);
      expect(
        image.width,
        (clip.bounds.width * SelectionClipboard.pictureRatio).round(),
      );
      final data = await image.toByteData();
      image.dispose();
      return data!.buffer.asUint8List();
    }))!;
    // Some of it is ink (dark), not just the white page.
    var dark = 0;
    for (var i = 0; i < bytes.length; i += 4) {
      if (bytes[i] < 128 && bytes[i + 3] > 0) dark++;
    }
    expect(dark, greaterThan(0));
    expect(note.pages, [page], reason: 'the note is left as it was');
  });

  test('kept on the page where it fits, from the top left where not', () {
    const page = Size(1000, 1400);
    expect(
      SelectionClipboard.keptOnPage(
        const Rect.fromLTWH(950, -20, 100, 50),
        page,
      ),
      const Offset(900, 0),
    );
    expect(
      SelectionClipboard.keptOnPage(const Rect.fromLTWH(10, 20, 100, 50), page),
      const Offset(10, 20),
    );
    expect(
      SelectionClipboard.keptOnPage(
        const Rect.fromLTWH(-500, 300, 3000, 50),
        page,
      ),
      const Offset(0, 300),
    );
  });

  testWidgets('copy, then paste from the menu: selected, and undone', (
    tester,
  ) async {
    setupMockPathProvider();
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      TranslationProvider(child: MaterialApp(home: Editor())),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    await tester.pumpAndSettle();

    final page = state.coreInfo.pages.first;
    final stroke = line(
      page,
      0,
      const Offset(100, 100),
      const Offset(200, 120),
    );
    page.insertStroke(stroke);
    final select = Select.current;
    state.currentTool = select;
    expect(
      select.selectAt(
        const Offset(150, 110),
        0,
        page.strokes,
        page.images,
        reach: 10,
      ),
      isTrue,
    );
    select.selectResult.owner = state;
    // Shown as after selecting by hand.
    tester.element(find.byType(Editor)).markNeedsBuild();
    await tester.pumpAndSettle();

    // No Paste in the menu until something's copied.
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text(t.editor.selectionBar.paste), findsNothing);
    Navigator.of(tester.element(find.byType(EditorBottomSheet))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(t.editor.selectionBar.copy));
    await tester.pump();
    await tester.pump();
    expect(SelectionClipboard.current, isNotNull);
    expect(find.text(t.editor.selectionBar.copied), findsOneWidget);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    final paste = find.text(t.editor.selectionBar.paste);
    await tester.ensureVisible(paste);
    await tester.tap(paste);
    await tester.pumpAndSettle();

    expect(page.strokes, hasLength(2));
    final pasted = page.strokes.firstWhere((s) => !identical(s, stroke));
    final selected = (state.currentTool as Select).selectResult;
    expect(selected.strokes, [pasted]);
    expect((state.currentTool as Select).doneSelecting, isTrue);

    state.undo();
    await tester.pump();
    expect(page.strokes, [stroke]);

    // Also in the selection tool's bar (lasso / box), once copied.
    // (The "Copied" message is over the toolbar until it goes.)
    ScaffoldMessenger.of(tester.element(find.byType(Editor)))
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(t.editor.toolbar.select));
    await tester.pumpAndSettle();
    expect(find.byType(SelectModal), findsOneWidget);
    await tester.tap(find.byTooltip(t.editor.selectionBar.paste));
    await tester.pumpAndSettle();
    expect(page.strokes, hasLength(2));
  });
}

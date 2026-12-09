import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/canvas_image_dialog.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/image_setting_slider.dart';
import 'package:saber/components/canvas/pattern_on_picture.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/selection_clipboard.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/data/tools/select_box.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  FlavorConfig.setup();

  PngEditorImage picture(Uint8List bytes) => PngEditorImage(
    id: 0,
    extension: '.png',
    imageProvider: MemoryImage(bytes),
    pageIndex: 0,
    pageSize: EditorPage.defaultSize,
    onMoveImage: null,
    onDeleteImage: null,
    onMiscChange: null,
    onLoad: null,
    assetCache: AssetCache(),
    dstRect: const Rect.fromLTWH(300, 300, 200, 150),
    naturalSize: const Size(6, 4),
  );

  final someBytes = Uint8List(8);

  /// A small real PNG.
  Future<Uint8List> pngBytes() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 6, 4),
      Paint()..color = const Color(0xFF336699),
    );
    final image = await recorder.endRecording().toImage(6, 4);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  test('saved only when not opaque, read back, and kept by copies', () {
    final image = picture(someBytes);
    expect(image.toJson(OrderedAssetCache()), isNot(contains('op')));
    image.opacity = 0.35;
    final json = image.toJson(OrderedAssetCache());
    expect(json[EditorImage.opacityKey], 0.35);
    expect(image.copy().opacity, 0.35);
    final read = EditorImage.fromJson(
      json,
      inlineAssets: [someBytes],
      sbnPath: '/opacity',
      assetCache: AssetCache(),
    );
    expect(read.opacity, 0.35);
  });

  testWidgets('the slider in Picture options: one undo step per drag', (
    tester,
  ) async {
    setupMockPathProvider();
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      TranslationProvider(child: MaterialApp(home: Editor())),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    await tester.pumpAndSettle();

    final png = (await tester.runAsync(pngBytes))!;

    // Pasted, so it's the editor's picture like any other, and selected.
    SelectionClipboard.current = await tester.runAsync<SelectionClipboard?>(
      () => SelectionClipboard.of(const [], [picture(png)]),
    );
    addTearDown(() => SelectionClipboard.current = null);
    state.currentTool = Select.current;
    state.pasteSelection();
    await tester.pumpAndSettle();
    final page = state.coreInfo.pages.first;
    final image = page.images.single;
    expect(image.opacity, 1);

    await tester.tap(find.byTooltip(t.editor.imageOptions.title));
    await tester.pumpAndSettle();
    final sliders = find.descendant(
      of: find.byType(CanvasImageDialog),
      matching: find.byType(Slider),
    );
    expect(sliders, findsNWidgets(ImageSetting.values.length));
    // In its own cell, after the buttons (and before the wide one).
    final slider = sliders.first;
    expect(
      find.ancestor(of: slider, matching: find.byType(InkWell)),
      findsWidgets,
    );
    // Across most of its cell.
    final cell = tester.getRect(
      find.ancestor(of: slider, matching: find.byType(InkWell)).first,
    );
    final sliderRect = tester.getRect(slider);
    expect(sliderRect.width, greaterThan(cell.width * 0.75));
    // The thumb stays inside the cell, even at the ends.
    final halfThumb =
        const RoundSliderThumbShape().getPreferredSize(true, false).width / 2;
    final slid = tester.widget<Slider>(slider);
    final padding = slid.padding!.resolve(TextDirection.ltr);
    expect(padding.left, greaterThanOrEqualTo(halfThumb));
    expect(sliderRect.left, greaterThanOrEqualTo(cell.left));
    expect(sliderRect.right, lessThanOrEqualTo(cell.right));
    // From full (the thumb at the right end) a quarter of the way down.
    final track = tester.getRect(slider);
    await tester.timedDragFrom(
      // The thumb, at the right end: full, where it already is (just
      // inside the slider).
      Offset(
        track.right -
            tester
                .widget<Slider>(slider)
                .padding!
                .resolve(TextDirection.ltr)
                .right -
            1,
        track.center.dy,
      ),
      Offset(-track.width / 2, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    final dragged = image.opacity;
    expect(dragged, inExclusiveRange(0, 1));

    Navigator.of(tester.element(slider)).pop();
    await tester.pumpAndSettle();

    state.undo();
    await tester.pump();
    expect(image.opacity, 1);
    state.redo();
    await tester.pump();
    expect(image.opacity, dragged);

    // Let the picture's unloading timer run out.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('several pictures: one slider, one undo step; PDF pages too', (
    tester,
  ) async {
    setupMockPathProvider();
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TranslationProvider(child: MaterialApp(home: Editor())),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    await tester.pumpAndSettle();

    final png = (await tester.runAsync(pngBytes))!;
    SelectionClipboard.current = await tester.runAsync<SelectionClipboard?>(
      () => SelectionClipboard.of(const [], [
        picture(png),
        picture(png)..dstRect = const Rect.fromLTWH(600, 600, 100, 80),
      ]),
    );
    addTearDown(() => SelectionClipboard.current = null);
    state.currentTool = Select.current;
    state.pasteSelection();
    await tester.pumpAndSettle();
    final images = state.coreInfo.pages.first.images;
    expect(images, hasLength(2));

    await tester.tap(find.byTooltip(t.editor.imageOptions.title));
    await tester.pumpAndSettle();
    // Pattern on top first, then opacity (see [ImageSetting]).
    Finder slider(ImageSetting setting) => find
        .descendant(
          of: find.byType(ImageSettingsDialog),
          matching: find.byType(Slider),
        )
        .at(setting.index);
    final track = tester.getRect(slider(.opacity));
    await tester.timedDragFrom(
      Offset(
        track.right -
            tester
                .widget<Slider>(slider(.opacity))
                .padding!
                .resolve(TextDirection.ltr)
                .right -
            1,
        track.center.dy,
      ),
      Offset(-track.width / 2, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    final dragged = images.first.opacity;
    expect(dragged, inExclusiveRange(0, 1));
    expect(images.last.opacity, dragged);
    expect(
      find.text(ImageSettingSlider.labelFor(.opacity, images)),
      findsOneWidget,
    );

    // The pattern on top, from none: its own undo step.
    final patternTrack = tester.getRect(slider(.patternAbove));
    await tester.timedDragFrom(
      Offset(
        patternTrack.left +
            tester
                .widget<Slider>(slider(.patternAbove))
                .padding!
                .resolve(TextDirection.ltr)
                .left +
            1,
        patternTrack.center.dy,
      ),
      Offset(patternTrack.width / 2, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    final patternAbove = images.first.patternAbove;
    expect(patternAbove, inExclusiveRange(0, 1));
    expect(images.last.patternAbove, patternAbove);
    // Saved, and kept by copies.
    expect(
      images.first.toJson(OrderedAssetCache())[EditorImage.patternAboveKey],
      patternAbove,
    );
    expect(images.first.copy().patternAbove, patternAbove);
    // Drawn on top of both pictures.
    Finder patternOnPictures() => find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint && widget.foregroundPainter is PatternOnPicture,
    );
    expect(patternOnPictures(), findsNWidgets(2));
    state.undo();
    await tester.pump();
    expect(images.map((i) => i.patternAbove), [0, 0]);
    await tester.pumpAndSettle();
    expect(patternOnPictures(), findsNothing);
    expect(images.first.opacity, dragged);
    await tester.tap(find.text(t.common.done));
    await tester.pumpAndSettle();

    state.undo();
    await tester.pump();
    expect(images.map((i) => i.opacity), [1, 1]);
    state.redo();
    await tester.pump();
    expect(images.map((i) => i.opacity), [dragged, dragged]);

    // Pictures and ink selected together: no picture options.
    final page = state.coreInfo.pages.first;
    Offset onScreen(Offset onPage) => page.renderBox!.localToGlobal(onPage);
    Future<void> drag(Offset from, Offset to) async {
      final gesture = await tester.startGesture(onScreen(from));
      for (var i = 1; i <= 10; i++) {
        await gesture.moveTo(onScreen(Offset.lerp(from, to, i / 10)!));
        await tester.pump(const Duration(milliseconds: 8));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    state.currentTool = Pen.currentPen;
    await drag(const Offset(150, 200), const Offset(400, 220));
    expect(page.strokes, isNotEmpty);
    state.currentTool = SelectBox.currentSelect;
    await drag(const Offset(50, 50), const Offset(900, 900));
    expect(SelectBox.currentSelect.selectResult.strokes, isNotEmpty);
    expect(SelectBox.currentSelect.selectResult.images, isNotEmpty);
    expect(find.byTooltip(t.editor.imageOptions.title), findsNothing);

    // A background (e.g. a PDF page) records the same way.
    final background = images.first;
    final before = {background: background.opacity};
    background.opacity = 0.2;
    ImageSettingSlider.record(.opacity, before);
    state.undo();
    await tester.pump();
    expect(background.opacity, dragged);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('setting a picture as background is one undo step', (
    tester,
  ) async {
    setupMockPathProvider();
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      TranslationProvider(child: MaterialApp(home: Editor())),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    await tester.pumpAndSettle();

    final png = (await tester.runAsync(pngBytes))!;
    SelectionClipboard.current = await tester.runAsync<SelectionClipboard?>(
      () => SelectionClipboard.of(const [], [picture(png)]),
    );
    addTearDown(() => SelectionClipboard.current = null);
    state.currentTool = Select.current;
    state.pasteSelection();
    await tester.pumpAndSettle();
    final page = state.coreInfo.pages.first;
    final image = page.images.single;

    await tester.tap(find.byTooltip(t.editor.imageOptions.title));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.editor.imageOptions.setAsBackground));
    await tester.pumpAndSettle();
    expect(page.backgroundImage, same(image));
    expect(page.images, isEmpty);

    state.undo();
    await tester.pumpAndSettle();
    expect(page.backgroundImage, isNull);
    expect(page.images, [same(image)]);

    state.redo();
    await tester.pumpAndSettle();
    expect(page.backgroundImage, same(image));
    expect(page.images, isEmpty);
    // Let the editor's timers, and the pictures' unloading, run out.
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}

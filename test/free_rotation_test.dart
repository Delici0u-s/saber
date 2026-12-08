import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/number_field.dart';
import 'package:saber/components/toolbar/selection_bar.dart';
import 'package:saber/data/editor/page.dart';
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

  Stroke line(Offset from, Offset to) =>
      Stroke(
          color: Stroke.defaultColor,
          pressureEnabled: false,
          options: StrokeOptions(size: 4),
          pageIndex: 0,
          page: const HasSize(EditorPage.defaultSize),
          toolId: .fountainPen,
        )
        ..addPoint(from)
        ..addPoint(to);

  PngEditorImage picture(Rect rect, {Uint8List? bytes}) => PngEditorImage(
    id: 0,
    extension: '.png',
    imageProvider: MemoryImage(bytes ?? Uint8List(8)),
    pageIndex: 0,
    pageSize: EditorPage.defaultSize,
    onMoveImage: null,
    onDeleteImage: null,
    onMiscChange: null,
    onLoad: null,
    assetCache: AssetCache(),
    dstRect: rect,
  );

  group('pictures turn', () {
    test('around the origin, keeping their size', () {
      const rect = Rect.fromLTWH(100, 0, 40, 20);
      const transform = SelectionTransform(rotation: pi / 2);
      final moved = transform.applyToImage(rect, 0);
      // Its middle (120, 10) a quarter turn clockwise about the origin.
      expect(moved.rect.center.dx, moreOrLessEquals(-10));
      expect(moved.rect.center.dy, moreOrLessEquals(120));
      expect(moved.rect.size.width, moreOrLessEquals(40));
      expect(moved.rect.size.height, moreOrLessEquals(20));
      expect(moved.rotation, moreOrLessEquals(pi / 2));
    });

    test('a turned picture stretches along its own sides', () {
      const rect = Rect.fromLTWH(0, 0, 40, 20);
      // Turned a quarter, so its width runs up the page: stretching the page
      // up twice doubles its width.
      const stretch = SelectionTransform(scaleY: 2);
      final moved = stretch.applyToImage(rect, pi / 2);
      expect(moved.rect.width, moreOrLessEquals(80));
      expect(moved.rect.height, moreOrLessEquals(20));
      expect(moved.rotation, moreOrLessEquals(pi / 2));
    });

    test('takes up its turned box, and saves the turn', () {
      final image = picture(const Rect.fromLTWH(0, 0, 40, 20))
        ..rotation = pi / 2;
      expect(image.bounds.width, moreOrLessEquals(20));
      expect(image.bounds.height, moreOrLessEquals(40));
      expect(image.bounds.center, image.dstRect.center);

      final json = image.toJson(OrderedAssetCache());
      expect(json[Stroke.rotationKey], pi / 2);
      expect(image.copy().rotation, pi / 2);
      expect(
        picture(Rect.zero).toJson(OrderedAssetCache()),
        isNot(contains(Stroke.rotationKey)),
        reason: 'unturned pictures save as before',
      );
    });
  });

  test('ink remembers how far it was turned, also when saved', () {
    final stroke = line(Offset.zero, const Offset(100, 0));
    final turned = const SelectionTransform(rotation: 0.3).apply(stroke);
    final again = const SelectionTransform(rotation: 0.2).apply(turned);
    expect(again.rotation, moreOrLessEquals(0.5));
    expect(again.copy().rotation, again.rotation);
    final read = Stroke.fromJson(
      again.toJson(),
      fileVersion: 19,
      pageIndex: 0,
      page: const HasSize(EditorPage.defaultSize),
    );
    expect(read.rotation, moreOrLessEquals(0.5));
    expect(stroke.toJson(), isNot(contains(Stroke.rotationKey)));
  });

  testWidgets('turned to a value in the bar, and back to how it was', (
    tester,
  ) async {
    setupMockPathProvider();
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
    tester.view.physicalSize = const Size(1600, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      TranslationProvider(child: MaterialApp(home: Editor())),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    await tester.pumpAndSettle();

    final page = state.coreInfo.pages.first;
    final stroke = line(const Offset(200, 300), const Offset(400, 300));
    final png = (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(
        const Rect.fromLTWH(0, 0, 6, 4),
        Paint()..color = const Color(0xFF336699),
      );
      final image = await recorder.endRecording().toImage(6, 4);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    }))!;
    final image = picture(const Rect.fromLTWH(500, 280, 60, 40), bytes: png);
    page.insertStroke(stroke);
    page.images.add(image);
    final select = Select.current;
    state.currentTool = select;
    select.selectAt(
      const Offset(300, 300),
      0,
      page.strokes,
      page.images,
      reach: 10,
    );
    select.selectResult = select.selectResult.copyWith(images: [image]);
    select.selectResult.owner = state;
    tester.element(find.byType(Editor)).markNeedsBuild();
    await tester.pumpAndSettle();
    final original = page.strokes.single.points.toList();
    final imageRect = image.dstRect;

    await tester.tap(find.byTooltip(t.editor.selectionBar.rotation));
    await tester.pumpAndSettle();
    expect(find.byTooltip(t.editor.selectionBar.rotationReset), findsNothing);

    for (final degrees in [30.0, 120.0, -45.5]) {
      state.rotateSelectionTo(degrees);
      await tester.pumpAndSettle();
      expect(state.selectionRotation, moreOrLessEquals(degrees));
      expect(image.rotation * 180 / pi, moreOrLessEquals(degrees));
    }
    expect(find.byTooltip(t.editor.selectionBar.rotationReset), findsOneWidget);
    final stepper = tester.widget<NumberStepper>(
      find.descendant(
        of: find.byType(SelectionBar),
        matching: find.byType(NumberStepper),
      ),
    );
    expect(stepper.value, moreOrLessEquals(-45.5));

    // Back to how it was, after turning three times.
    await tester.tap(find.byTooltip(t.editor.selectionBar.rotationReset));
    await tester.pumpAndSettle();
    expect(state.selectionRotation, moreOrLessEquals(0));
    final back = page.strokes.single.points;
    for (var i = 0; i < original.length; i++) {
      expect(back[i].dx, moreOrLessEquals(original[i].x, epsilon: 1e-6));
      expect(back[i].dy, moreOrLessEquals(original[i].y, epsilon: 1e-6));
    }
    expect(image.rotation, moreOrLessEquals(0));
    expect(image.dstRect.center.dx, moreOrLessEquals(imageRect.center.dx));
    expect(image.dstRect.center.dy, moreOrLessEquals(imageRect.center.dy));

    // Each change is undone on its own.
    state.undo();
    await tester.pump();
    // (Undo unselects.)
    expect(page.strokes.single.rotation * 180 / pi, moreOrLessEquals(-45.5));
    expect(image.rotation * 180 / pi, moreOrLessEquals(-45.5));

    // Let the picture's unloading timer run out.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/canvas_image.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// A picture added goes in the middle of the view, not at the top of the
/// page.
void main() {
  testGoldens('an added picture goes in the middle of the view', (
    tester,
  ) async {
    FlavorConfig.setup();
    setupMockPathProvider();
    setupMockPrinting();
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
    await tester.pumpWidget(
      TranslationProvider(
        child: ScreenshotApp(
          device: GoldenScreenshotDevices.androidPhone.device,
          home: Editor(),
        ),
      ),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    await tester.pumpAndSettle();

    // Zoomed in and scrolled down a little: the view's middle is low on
    // the page and right of its middle.
    final viewer = find.byType(InteractiveCanvasViewer);
    final controller = tester
        .widget<InteractiveCanvasViewer>(viewer)
        .transformationController!;
    controller.value = Matrix4.identity()
      ..translateByDouble(-300, -500, 0, 1)
      ..scaleByDouble(2, 2, 1, 1);
    await tester.pumpAndSettle();
    final page = state.coreInfo.pages.first;
    final middle = page.renderBox!.globalToLocal(tester.getCenter(viewer));
    expect(middle.dy, greaterThan(page.size.height / 4));

    const svg =
        '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="50">'
        '<rect width="100" height="50"/></svg>';
    await tester.runAsync(
      () => state.addPhotos([(bytes: utf8.encode(svg), extension: '.svg')]),
    );
    // Shown straight away, without touching the screen.
    await tester.pump();
    expect(find.byType(CanvasImage), findsOneWidget);
    final image = page.images.single;
    // Sized once loaded (as when it's shown).
    await tester.runAsync(image.loadIn);

    expect(image.dstRect.shortestSide, greaterThan(0));
    expect(image.dstRect.center.dx, moreOrLessEquals(middle.dx, epsilon: 1));
    expect(image.dstRect.center.dy, moreOrLessEquals(middle.dy, epsilon: 1));
    // Closed, so the picture's delayed unloading runs out.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testGoldens('a large photo shows whole once made smaller', (tester) async {
    FlavorConfig.setup();
    // Twice as wide as the largest size kept.
    final max = stows.maxImageSize.value;
    final natural = Size(max * 2, max);
    final bytes = (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(
        Offset.zero & natural,
        Paint()..color = const Color(0xFF336699),
      );
      final image = await recorder.endRecording().toImage(
        natural.width.round(),
        natural.height.round(),
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    }))!;
    final pageSize = Size(natural.width, natural.height * 4);
    final image = PngEditorImage(
      id: 0,
      extension: '.png',
      imageProvider: MemoryImage(bytes),
      pageIndex: 0,
      pageSize: pageSize,
      onMoveImage: null,
      onDeleteImage: null,
      onMiscChange: null,
      onLoad: null,
      assetCache: AssetCache(),
    );
    // (The first call starts loading; the next waits for it.)
    await tester.runAsync(image.loadIn);
    await tester.runAsync(image.loadIn);

    final reduced = EditorImage.resize(natural, .square(max));
    expect(image.naturalSize, reduced);
    expect(image.srcRect, Offset.zero & reduced);
    expect(
      image.dstRect.width / image.dstRect.height,
      moreOrLessEquals(natural.width / natural.height, epsilon: 0.01),
    );
  });
}

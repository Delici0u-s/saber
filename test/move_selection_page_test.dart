import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/select_box.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// A selection goes onto the next page once its middle is there, wherever
/// it's held (e.g. a tall picture held near its top).
void main() {
  testGoldens('a selection changes page by its middle', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlavorConfig.setup();
    setupMockPathProvider();
    setupMockPrinting();
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
    EditorImage.shouldLoadOutImmediately = true;
    addTearDown(() => EditorImage.shouldLoadOutImmediately = false);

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
    if (state.coreInfo.pages.length < 2) state.insertPageAfter(0);
    await tester.pumpAndSettle();
    final first = state.coreInfo.pages[0], second = state.coreInfo.pages[1];

    // A tall picture, most of the first page.
    final rect = Rect.fromLTWH(
      first.size.width / 4,
      first.size.height * 0.25,
      first.size.width / 2,
      first.size.height * 0.7,
    );
    final picture = SvgEditorImage(
      id: state.coreInfo.nextImageId++,
      assetCache: state.coreInfo.assetCache,
      // As tall as [rect], so loading it keeps that size.
      svgString:
          '<svg xmlns="http://www.w3.org/2000/svg" '
          'width="${rect.width}" height="${rect.height}">'
          '<rect width="${rect.width}" height="${rect.height}"/></svg>',
      svgFile: null,
      pageIndex: 0,
      pageSize: first.size,
      onMoveImage: state.onMoveImage,
      onDeleteImage: state.onDeleteImage,
      onMiscChange: null,
    );
    picture.dstRect = rect;
    first.images.add(picture);
    tester.element(find.byType(Editor)).markNeedsBuild();
    await tester.pumpAndSettle();

    // Its middle in the middle of the screen.
    final viewer = find.byType(InteractiveCanvasViewer);
    final controller = tester
        .widget<InteractiveCanvasViewer>(viewer)
        .transformationController!;
    final middle = first.renderBox!.localToGlobal(picture.dstRect.center);
    controller.value = Matrix4.translationValues(
      0,
      tester.getCenter(viewer).dy - middle.dy,
      0,
    )..multiply(controller.value);
    await tester.pumpAndSettle();

    Offset onScreen(Offset onFirstPage) =>
        first.renderBox!.localToGlobal(onFirstPage);
    final pageUnit = onScreen(const Offset(0, 1)).dy - onScreen(Offset.zero).dy;

    // Selected with a tap.
    state.currentTool = SelectBox.currentSelect;
    await tester.tapAt(onScreen(picture.dstRect.center));
    await tester.pumpAndSettle();
    expect(SelectBox.currentSelect.selectResult.images, [picture]);

    // Held in its upper part (below the resize handle) and dragged until its middle (not the finger) is
    // past the middle of the gap below the page.
    final hold =
        picture.dstRect.topCenter + Offset(0, picture.dstRect.height * 0.2);
    final by =
        first.size.height -
        picture.dstRect.center.dy +
        EditorState.changePageThreshold;
    final from = onScreen(hold);
    // (The first [kPanSlop] of a drag only starts it.)
    final to = from + Offset(0, by * pageUnit + 1.25 * kPanSlop);
    expect(
      first.renderBox!.globalToLocal(to).dy,
      lessThan(first.size.height),
      reason: 'the finger stays on the first page',
    );
    final gesture = await tester.startGesture(from);
    for (var t = 1; t <= 10; t++) {
      await gesture.moveTo(Offset.lerp(from, to, t / 10)!);
      await tester.pump(const Duration(milliseconds: 8));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(picture.pageIndex, 1);
    expect(second.images, contains(picture));
    expect(first.images, isNot(contains(picture)));

    state.cancelAutosaveAndMarkSaved();
    await tester.pump(const Duration(seconds: 10));
  });
}

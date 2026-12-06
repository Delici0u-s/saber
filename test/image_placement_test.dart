import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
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
    final image = page.images.single;
    // Sized once loaded (as when it's shown).
    await tester.runAsync(image.loadIn);

    expect(image.dstRect.shortestSide, greaterThan(0));
    expect(image.dstRect.center.dx, moreOrLessEquals(middle.dx, epsilon: 1));
    expect(image.dstRect.center.dy, moreOrLessEquals(middle.dy, epsilon: 1));
    await tester.pump(const Duration(seconds: 10));
  });
}

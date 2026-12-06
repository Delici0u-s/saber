import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_gesture_detector.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// Zoomed in, the view can go past the pages' edges, as far as bringing an
/// edge to the middle of the screen, but no further.
void main() {
  testGoldens('zoomed in, the view goes past the edges, up to half of it', (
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

    final viewer = find.byType(InteractiveCanvasViewer);
    final view = tester.getRect(viewer);
    final controller = tester
        .widget<InteractiveCanvasViewer>(viewer)
        .transformationController!;
    final page = state.coreInfo.pages.first;
    Rect pageOnScreen() {
      final box = page.renderBox!;
      return Rect.fromPoints(
        box.localToGlobal(Offset.zero),
        box.localToGlobal(box.size.bottomRight(Offset.zero)),
      );
    }

    /// Zoomed in [scale] times, the view moved [by] (far) from the top left.
    Future<Rect> panned(double scale, Offset by) async {
      controller.value = Matrix4.identity()
        ..translateByDouble(by.dx, by.dy, 0, 1)
        ..scaleByDouble(scale, scale, 1, 1);
      await tester.pumpAndSettle();
      return pageOnScreen();
    }

    const far = 1e5;
    const scale = CanvasGestureDetector.overscrollFullAt;
    const half = CanvasGestureDetector.overscrollFraction;

    // The left edge no further than the middle, nor the right edge.
    var shown = await panned(scale, const Offset(far, 0));
    expect(shown.left, lessThanOrEqualTo(view.left + view.width * half + 1));
    expect(shown.left, greaterThan(view.left + 1), reason: 'past the edge');
    shown = await panned(scale, const Offset(-far, 0));
    expect(
      shown.right,
      greaterThanOrEqualTo(view.right - view.width * half - 1),
    );
    expect(shown.right, lessThan(view.right - 1), reason: 'past the edge');

    // The top edge down to the middle.
    shown = await panned(scale, const Offset(0, far));
    expect(shown.top, lessThanOrEqualTo(view.top + view.height * half + 1));
    expect(
      shown.top,
      greaterThan(view.top + view.height * half / 2),
      reason: 'past the edge, by more than the gap above the page',
    );

    // At 1×, nothing to the sides (scrolling down doesn't drift).
    shown = await panned(1, const Offset(far, 0));
    final atOne = await panned(1, Offset.zero);
    expect(shown.left, moreOrLessEquals(atOne.left, epsilon: 1));

    // The view's overlay hides after a while.
    await tester.pump(const Duration(seconds: 10));
  });
}

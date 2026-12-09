import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_gesture_detector.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/data/editor/page.dart';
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

  group('landscape pages', () {
    final landscape = Size(
      EditorPage.defaultSize.height,
      EditorPage.defaultSize.width,
    );

    for (final windowWidth in const [400.0, 1000.0, 1600.0])
      testWidgets('show their contents as big as portrait ones, and pan past '
          'their sides (${windowWidth}px window)', (tester) async {
        FlavorConfig.setup();
        setupMockPathProvider();
        setupMockPrinting();
        await tester.runAsync(
          () => FileManager.init(shouldWatchRootDirectory: false),
        );
        CanvasTransformCache.clear();
        tester.view
          ..physicalSize = Size(windowWidth, 900)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          TranslationProvider(child: MaterialApp(home: Editor())),
        );
        final state = tester.state<EditorState>(find.byType(Editor));
        addTearDown(state.cancelAutosaveAndMarkSaved);
        await tester.pumpAndSettle();
        // A portrait page, then a landscape one.
        state.insertPageAfter(0);
        final pages = state.coreInfo.pages;
        pages.last.size = landscape;
        tester.element(find.byType(Editor)).markNeedsBuild();
        await tester.pumpAndSettle();

        final viewer = find.byType(InteractiveCanvasViewer);
        final view = tester.getRect(viewer);
        final controller = tester
            .widget<InteractiveCanvasViewer>(viewer)
            .transformationController!;
        Rect onScreen(EditorPage page) {
          final box = page.renderBox!;
          return Rect.fromPoints(
            box.localToGlobal(Offset.zero),
            box.localToGlobal(box.size.bottomRight(Offset.zero)),
          );
        }

        Future<void> panned(double scale, Offset by) async {
          controller.value = Matrix4.identity()
            ..translateByDouble(by.dx, by.dy, 0, 1)
            ..scaleByDouble(scale, scale, 1, 1);
          await tester.pumpAndSettle();
        }

        // Shown at the same scale: as many pixels per page unit.
        await panned(1, Offset.zero);
        final portraitScale =
            onScreen(pages.first).width / pages.first.size.width;
        // Scrolled down to it.
        await panned(
          1,
          Offset(
            0,
            -CanvasGestureDetector.getTopOfPage(
              pageIndex: 1,
              pages: pages,
              screenWidth: view.width,
            ),
          ),
        );
        final landscapeScale = onScreen(pages.last).width / landscape.width;
        expect(landscapeScale, closeTo(portraitScale, 1e-6));

        // Wider than the view: its sides can go past the view's, by more as
        // it's wider, up to bringing an edge to the middle.
        const far = 1e5;
        for (final scale in [1.0, 1.5, 3.0]) {
          final width =
              onScreen(pages.last).width /
              controller.value.getMaxScaleOnAxis() *
              scale;
          if (width <= view.width) continue;
          final room =
              view.width *
              CanvasGestureDetector.sidewaysOverscrollAt(width / view.width);
          // To the right: the left edge into the view.
          await panned(scale, const Offset(far, -far));
          var shown = onScreen(pages.last);
          expect(shown.left, moreOrLessEquals(view.left + room, epsilon: 1));
          // To the left: the right edge into the view.
          await panned(scale, const Offset(-far, -far));
          shown = onScreen(pages.last);
          expect(shown.right, moreOrLessEquals(view.right - room, epsilon: 1));
          if (width >= view.width * CanvasGestureDetector.overscrollFullAt) {
            expect(
              room,
              moreOrLessEquals(
                view.width * CanvasGestureDetector.overscrollFraction,
              ),
              reason: 'an edge reaches the middle',
            );
          }
        }

        // Zoomed out so it fits: centred.
        await panned(CanvasGestureDetector.kMinScale, const Offset(far, -far));
        final shown = onScreen(pages.last);
        expect(shown.center.dx, moreOrLessEquals(view.center.dx, epsilon: 1));

        await tester.pump(const Duration(seconds: 10));
      });
  });
}

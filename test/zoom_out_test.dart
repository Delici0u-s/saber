import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_gesture_detector.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// Zooming out goes down to the minimum zoom, also when the note is short
/// (e.g. one landscape page) and already fits the window.
void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupMockPathProvider();
    setupMockPrinting();
    setupMockWindowManager();
    FlavorConfig.setup();
    await FileManager.init();
  });

  late bool zoomLock, positionLock;
  setUp(() {
    // Each test starts at the zoom a new note opens with.
    CanvasTransformCache.clear();
    zoomLock = stows.lastZoomLock.value;
    positionLock = stows.lastPositionLock.value;
    stows.lastZoomLock.value = false;
    stows.lastPositionLock.value = false;
  });
  tearDown(() {
    stows.lastZoomLock.value = zoomLock;
    stows.lastPositionLock.value = positionLock;
  });

  final landscape = Size(
    EditorPage.defaultSize.height,
    EditorPage.defaultSize.width,
  );

  for (final size in const [Size(400, 800), Size(1600, 1000), Size(800, 400)])
    for (final pageCount in const [1, 2, 20])
      testWidgets('zooming out reaches the minimum '
          '($pageCount landscape pages, window $size)', (tester) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          TranslationProvider(child: MaterialApp(home: Editor())),
        );
        final editor = tester.state<EditorState>(find.byType(Editor));
        addTearDown(editor.cancelAutosaveAndMarkSaved);
        final pages = editor.coreInfo.pages;
        while (pages.length < pageCount) {
          editor.insertPageAfter(pages.length - 1);
        }
        while (pages.length > pageCount) {
          pages.removeLast();
        }
        for (final page in pages) {
          page.size = landscape;
        }
        tester.element(find.byType(Editor)).markNeedsBuild();
        await tester.pumpAndSettle();

        final viewer = find.byType(InteractiveCanvasViewer);
        final controller = tester
            .widget<InteractiveCanvasViewer>(viewer)
            .transformationController!;
        final center = tester.getCenter(viewer);
        final reach = tester.getSize(viewer).shortestSide / 2;
        // Pinch together, several times.
        for (var pinch = 0; pinch < 4; pinch++) {
          final spread = Offset(reach * 0.9, 0);
          final a = await tester.startGesture(center - spread, pointer: 1);
          final b = await tester.startGesture(center + spread, pointer: 2);
          for (var i = 1; i <= 10; i++) {
            final now = spread * (1 - i / 11);
            await a.moveTo(center - now);
            await b.moveTo(center + now);
            await tester.pump();
          }
          await a.up();
          await b.up();
          await tester.pumpAndSettle();
        }

        expect(
          controller.value.getMaxScaleOnAxis(),
          moreOrLessEquals(CanvasGestureDetector.kMinScale, epsilon: 0.01),
        );
        // Let the HUD's hide timer run out.
        await tester.pump(const Duration(seconds: 10));
      });
}

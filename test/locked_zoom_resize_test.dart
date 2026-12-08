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

/// With zoom locked, pages keep their size on screen when the window is
/// resized (e.g. split screen), so a locked real size stays real.
void main() {
  test('the scale that keeps the size keeps real size real', () {
    const pixelsPerMm = 160 / 25.4;
    for (final (from, to) in const [
      (1600.0, 600.0),
      (600.0, 1600.0),
      (400.0, 300.0),
      (2000.0, 1200.0),
    ]) {
      double real(double width) => CanvasGestureDetector.realSizeScaleFor(
        containerWidth: width,
        logicalPixelsPerMm: pixelsPerMm,
        widthMm: 210,
      );
      expect(
        CanvasGestureDetector.scaleKeepingSize(
          scale: real(from),
          oldWidth: from,
          newWidth: to,
        ),
        closeTo(real(to), 1e-9),
        reason: '$from → $to',
      );
    }
  });

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupMockPathProvider();
    setupMockPrinting();
    setupMockWindowManager();
    FlavorConfig.setup();
    await FileManager.init();
  });

  late bool zoomLock;
  setUp(() {
    CanvasTransformCache.clear();
    zoomLock = stows.lastZoomLock.value;
  });
  tearDown(() => stows.lastZoomLock.value = zoomLock);

  for (final locked in [true, false]) {
    testWidgets('narrowing the window, zoom ${locked ? '' : 'not '}locked', (
      tester,
    ) async {
      stows.lastZoomLock.value = locked;
      tester.view
        ..physicalSize = const Size(1600, 1000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        TranslationProvider(child: MaterialApp(home: Editor())),
      );
      final editor = tester.state<EditorState>(find.byType(Editor));
      addTearDown(editor.cancelAutosaveAndMarkSaved);
      await tester.pumpAndSettle();
      double pageWidthOnScreen() {
        final box = editor.coreInfo.pages.first.renderBox!;
        return (box.localToGlobal(Offset(box.size.width, 0)) -
                box.localToGlobal(Offset.zero))
            .dx;
      }

      final before = pageWidthOnScreen();
      tester.view.physicalSize = const Size(600, 1000);
      await tester.pumpAndSettle();
      final after = pageWidthOnScreen();
      if (locked) {
        expect(after, closeTo(before, 1));
      } else {
        expect(after, lessThan(before * 0.9), reason: 'fits the window');
      }
      expect(find.byType(InteractiveCanvasViewer), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
    });
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_rectangle_stroke.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/components/toolbar/marker_bar.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/fill.dart';
import 'package:saber/data/tools/tool_tabs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:sbn/has_size.dart';

import 'utils/test_mock_channel_handlers.dart';

/// A stroke along [shape] on page 0.
Stroke _shape(StrokeShape shape, {bool isTape = false}) => Stroke(
  color: Colors.black,
  pressureEnabled: false,
  options: StrokeOptions(size: 4),
  pageIndex: 0,
  page: const HasSize(EditorPage.defaultSize),
  toolId: .fountainPen,
  isTape: isTape,
)..setShape(shape);

PathShape _square(Offset center, double half) => PathShape.polygon([
  center + Offset(-half, -half),
  center + Offset(half, -half),
  center + Offset(half, half),
  center + Offset(-half, half),
]);

void main() {
  FlavorConfig.setup();
  final fill = Fill.currentFill;

  group('Stroke.fill', () {
    test('is saved and loaded with a closed shape', () {
      final stroke = _shape(_square(const Offset(100, 100), 50))
        ..fill = const Color(0x6633AAFF);
      final json = stroke.toJson();
      expect(json[Stroke.fillKey], 0x6633AAFF);
      final loaded = Stroke.fromJson(
        json,
        fileVersion: 20,
        pageIndex: 0,
        page: const HasSize(EditorPage.defaultSize),
      );
      expect(loaded.fill, const Color(0x6633AAFF));
      expect(loaded.fillPath, isNotNull);
    });

    test('is not saved where there is nothing to fill', () {
      final line = _shape(PathShape.line(.zero, const Offset(100, 0)))
        ..fill = Colors.red;
      expect(line.fillPath, isNull);
      expect(line.toJson().containsKey(Stroke.fillKey), isFalse);
    });

    test('is kept by copies and restyling', () {
      final stroke = _shape(
        const EllipseShape(
          center: Offset(100, 100),
          u: Offset(50, 0),
          v: Offset(0, 30),
        ),
      )..fill = Colors.red;
      expect(stroke.copy().fill, Colors.red);
      expect(
        stroke
            .restyled(
              toolId: .ballpointPen,
              pressureEnabled: false,
              options: StrokeOptions(size: 2),
              color: Colors.blue,
              lineStyle: .solid,
              lineGap: 1,
            )
            .fill,
        Colors.red,
      );
    });
  });

  group('Fill.shapeAt', () {
    final outer = _shape(_square(const Offset(200, 200), 150));
    final inner = _shape(_square(const Offset(200, 200), 50));
    final page = EditorPage(strokes: [outer, inner]);

    test('the smallest shape around the tap', () {
      expect(Fill.shapeAt(page, const Offset(200, 200)), same(inner));
      expect(Fill.shapeAt(page, const Offset(100, 100)), same(outer));
      expect(Fill.shapeAt(page, const Offset(600, 600)), isNull);
    });

    test('not tape', () {
      final tape = _shape(_square(const Offset(200, 200), 20), isTape: true);
      final taped = EditorPage(strokes: [outer, tape]);
      expect(Fill.shapeAt(taped, const Offset(200, 200)), same(outer));
    });
  });

  test('filling the same colour again takes the fill away', () {
    final stroke = _shape(_square(const Offset(100, 100), 50));
    final filled = fill.filled(stroke);
    expect(filled.fill, fill.fillColor);
    expect(stroke.fill, isNull, reason: 'a new stroke, so it can be undone');
    expect(fill.filled(filled).fill, isNull);
  });

  testWidgets('fills from the toolbar, with undo', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupMockPathProvider();
    setupMockPrinting();
    await tester.runAsync(FileManager.init);

    await tester.pumpWidget(
      TranslationProvider(
        child: ScreenshotApp(
          device: GoldenScreenshotDevices.flathub.device,
          home: Editor(),
        ),
      ),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    await tester.pumpAndSettle();
    final page = state.coreInfo.pages.first;
    // One of each kind: a shape, and a rectangle from before shapes could
    // be edited.
    final square = _shape(_square(const Offset(250, 250), 100));
    final rectangle = RectangleStroke(
      color: Colors.black,
      pressureEnabled: false,
      options: StrokeOptions(size: 4),
      pageIndex: 0,
      page: page,
      toolId: .shapePen,
      rect: const Rect.fromLTWH(500, 500, 200, 100),
    );
    page.strokes.addAll([square, rectangle]);
    Offset onScreen(Offset onPage) => page.renderBox!.localToGlobal(onPage);
    Future<void> tapAt(Offset onPage) async {
      await tester.tapAt(onScreen(onPage));
      await tester.pumpAndSettle();
    }

    // In the highlighter's tab: its button picks it, again opens the tab.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip(ToolTabs.markerKind.label).first);
      await tester.pumpAndSettle();
    }
    final fillButton = find.descendant(
      of: find.byType(MarkerBar),
      matching: find.byTooltip(t.editor.toolbar.fill),
    );
    await tester.ensureVisible(fillButton);
    await tester.pumpAndSettle();
    await tester.tap(fillButton);
    await tester.pumpAndSettle();
    // The button is the fill's now; tapping it closes the tab.
    expect(find.byTooltip(t.editor.toolbar.fill), findsNWidgets(2));
    final inTab = fillButton.evaluate().toSet();
    await tester.tap(
      find.byElementPredicate(
        (element) =>
            find
                .byTooltip(t.editor.toolbar.fill)
                .evaluate()
                .contains(element) &&
            !inTab.contains(element),
      ),
    );
    await tester.pumpAndSettle();
    expect(state.currentTool, same(fill));
    // Notes still open with the pen.
    expect(stows.lastTool.value, isNot(fill.toolId));

    await tapAt(const Offset(250, 250));
    expect(page.strokes.first.fill, fill.fillColor);
    expect(page.strokes.first.shape, square.shape);

    await tapAt(const Offset(600, 550));
    final filledRectangle = page.strokes.last;
    expect(filledRectangle.fill, fill.fillColor);
    expect(filledRectangle.shape, isA<PathShape>());
    expect(filledRectangle.toJson()[Stroke.fillKey], isNotNull);

    // Nothing to fill there.
    await tapAt(const Offset(900, 100));
    expect(page.strokes, hasLength(2));

    state.undo();
    await tester.pump();
    expect(page.strokes.last, same(rectangle));
    expect(page.strokes.first.fill, isNotNull);

    // Again with the same colour: no fill.
    await tapAt(const Offset(250, 250));
    expect(page.strokes.first.fill, isNull);
  });
}

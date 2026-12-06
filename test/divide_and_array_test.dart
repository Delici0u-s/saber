import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/data/editor/divide_and_array.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select_box.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:sbn/has_size.dart';

import 'utils/test_mock_channel_handlers.dart';

Stroke _shaped(StrokeShape shape, {double size = 3}) => Pen.shapeStroke(
  Stroke(
    color: Colors.black,
    pressureEnabled: false,
    options: .new(size: size),
    pageIndex: 0,
    page: const HasSize(Size(1000, 1400)),
    toolId: .ballpointPen,
  ),
  shape,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlavorConfig.setup();

  group('dividing', () {
    test('a line: marks across it at equal steps', () {
      final line = Divisible.of([
        _shaped(PathShape.line(Offset.zero, const Offset(300, 0))),
      ], const [])!;
      expect(line, isA<DivisibleLine>());
      final marks = (line as DivisibleLine).marks(3);
      expect(marks, hasLength(2));
      const half = 3 * DivisibleLine.markLengthPerWidth / 2;
      expect(marks.first.$1, const Offset(100, -half));
      expect(marks.first.$2, const Offset(100, half));
      expect(marks.last.$1.dx, moreOrLessEquals(200));
      // One part: nothing to mark.
      expect(line.marks(1), isEmpty);
    });

    test('a box, also turned: columns and rows between its sides', () {
      const corners = [
        Offset.zero,
        Offset(300, 0),
        Offset(300, 200),
        Offset(0, 200),
      ];
      final box =
          Divisible.of([_shaped(PathShape.polygon(corners))], const [])!
              as DivisibleBox;
      final lines = box.lines(columns: 3, rows: 2);
      expect(lines, [
        (const Offset(100, 0), const Offset(100, 200)),
        (const Offset(200, 0), const Offset(200, 200)),
        (const Offset(0, 100), const Offset(300, 100)),
      ]);

      // Turned a quarter: the same, turned.
      Offset turn(Offset p) => Offset(-p.dy, p.dx);
      final turned =
          Divisible.of([
                _shaped(PathShape.polygon(corners.map(turn).toList())),
              ], const [])!
              as DivisibleBox;
      final turnedLines = turned.lines(columns: 3, rows: 2);
      for (final (i, (start, end)) in lines.indexed) {
        expect(turnedLines[i].$1, turn(start));
        expect(turnedLines[i].$2, turn(end));
      }
    });

    test('only a single line or box', () {
      final line = _shaped(PathShape.line(Offset.zero, const Offset(10, 0)));
      expect(Divisible.of([line, line], const []), isNull);
      expect(Divisible.of(const [], const []), isNull);
      expect(
        Divisible.of([
          _shaped(
            PathShape.polygon(const [Offset.zero, Offset(9, 0), Offset(0, 9)]),
          ),
        ], const []),
        isNull,
        reason: 'a triangle',
      );
      expect(
        Divisible.of([
          _shaped(
            const EllipseShape(
              center: Offset.zero,
              u: Offset(5, 0),
              v: Offset(0, 5),
            ),
          ),
        ], const []),
        isNull,
      );
    });

    test('new lines look like the stroke divided', () {
      final stroke = _shaped(
        PathShape.line(Offset.zero, const Offset(90, 0)),
        size: 7,
      );
      final line = Divisible.of([stroke], const [])! as DivisibleLine;
      final strokes = line.strokesFor(line.marks(3));
      expect(strokes, hasLength(2));
      for (final mark in strokes) {
        expect(mark.options.size, 7);
        expect(mark.color, stroke.color);
        expect(mark.toolId, stroke.toolId);
      }
    });
  });

  test('repeating: copies side by side, gap apart', () {
    const bounds = Rect.fromLTWH(10, 10, 50, 20);
    expect(arrayOffsets(bounds: bounds, count: 3, direction: .right, gap: 5), [
      const Offset(55, 0),
      const Offset(110, 0),
    ]);
    expect(arrayOffsets(bounds: bounds, count: 2, direction: .down, gap: 0), [
      const Offset(0, 20),
    ]);
    expect(
      arrayOffsets(bounds: bounds, count: 1, direction: .down, gap: 0),
      isEmpty,
    );
  });

  testGoldens('from the selection bar, with undo', (tester) async {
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
    final page = state.coreInfo.pages.first;
    List<Stroke> strokes() => page.strokes;
    Offset onScreen(Offset onPage) => page.renderBox!.localToGlobal(onPage);
    Future<void> drag(Offset from, Offset to) async {
      final gesture = await tester.startGesture(from);
      for (var t = 1; t <= 10; t++) {
        await gesture.moveTo(Offset.lerp(from, to, t / 10)!);
        await tester.pump(const Duration(milliseconds: 8));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    final strings = t.editor.selectionBar;
    Finder field(String label) => find.widgetWithText(TextField, label);
    Future<void> menu(String item) async {
      await tester.tap(find.byTooltip(strings.more));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
    }

    // A box, selected.
    const box = Rect.fromLTWH(200, 300, 300, 200);
    page.insertStroke(
      _shaped(
        PathShape.polygon([
          box.topLeft,
          box.topRight,
          box.bottomRight,
          box.bottomLeft,
        ]),
      ),
    );
    tester.element(find.byType(Editor)).markNeedsBuild();
    await tester.pumpAndSettle();
    state.currentTool = SelectBox.currentSelect;
    await drag(
      onScreen(box.topLeft - const Offset(50, 50)),
      onScreen(box.bottomRight + const Offset(50, 50)),
    );
    expect(SelectBox.currentSelect.selectResult.strokes, hasLength(1));

    // Divided into 3 columns and 2 rows: 3 lines more, all selected.
    await menu(strings.divide);
    await tester.enterText(field(strings.columns), '3');
    await tester.enterText(field(strings.rows), '2');
    await tester.pump();
    await tester.tap(find.text(strings.apply));
    await tester.pumpAndSettle();
    expect(strokes(), hasLength(4));
    expect(SelectBox.currentSelect.selectResult.strokes, hasLength(4));

    // Now not a single box: dividing isn't offered.
    await tester.tap(find.byTooltip(strings.more));
    await tester.pumpAndSettle();
    expect(find.text(strings.divideUnavailable), findsOneWidget);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();

    // Repeated 3 times in all, downwards, 5 mm apart.
    await menu(strings.array);
    await tester.enterText(field(strings.count), '3');
    await tester.tap(find.text(strings.down));
    await tester.enterText(field(strings.gap), '5');
    await tester.pump();
    await tester.tap(find.text(strings.apply));
    await tester.pumpAndSettle();
    expect(strokes(), hasLength(12));
    final step = box.height + 3 + EditorPage.mmToExactUnits(5);
    final tops = {
      for (final stroke in strokes()) stroke.lowQualityPath.getBounds().top,
    };
    expect(
      tops.where((top) => (top - (box.top + 2 * step)).abs() < 3),
      isNotEmpty,
      reason: 'the third copy, two steps down',
    );

    // One undo each.
    state.undo();
    await tester.pumpAndSettle();
    expect(strokes(), hasLength(4));
    state.undo();
    await tester.pumpAndSettle();
    expect(strokes(), hasLength(1));
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/components/number_field.dart';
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

    test('by length: a part every step, the rest left at the end', () {
      expect(Divisible.fractionsEvery(30, 100), [0.3, 0.6, 0.9]);
      // No mark right on the end.
      expect(Divisible.fractionsEvery(25, 100), [0.25, 0.5, 0.75]);
      expect(Divisible.fractionsEvery(150, 100), isEmpty);
      expect(Divisible.fractionsEvery(0, 100), isEmpty);
      expect(Divisible.fractionsEvery(5, 0), isEmpty);
      // Never more parts than allowed, however short the step.
      expect(
        Divisible.fractionsEvery(1e-6, 1000),
        hasLength(Divisible.partsRange.max - 1),
      );
      for (final length in [0.1, 3.0, 49.9, 1000.0, 1e6]) {
        final step = Divisible.shortestStep(length, 0.5);
        expect(step % 0.5, moreOrLessEquals(0));
        expect(
          (length / step).ceil(),
          lessThanOrEqualTo(Divisible.partsRange.max),
        );
      }

      final line =
          Divisible.of([
                _shaped(PathShape.line(Offset.zero, const Offset(0, 100))),
              ], const [])!
              as DivisibleLine;
      expect(line.length, 100);
      final marks = line.marksAt(Divisible.fractionsEvery(40, line.length));
      expect(
        [for (final mark in marks) (mark.$1.dy + mark.$2.dy) / 2],
        [40, 80],
      );

      final box =
          Divisible.of([
                _shaped(
                  PathShape.polygon(const [
                    Offset.zero,
                    Offset(300, 0),
                    Offset(300, 200),
                    Offset(0, 200),
                  ]),
                ),
              ], const [])!
              as DivisibleBox;
      expect((box.width, box.height), (300, 200));
      final lines = box.linesAt(
        columns: Divisible.fractionsEvery(100, box.width),
        rows: Divisible.fractionsEvery(70, box.height),
      );
      expect(lines, [
        (const Offset(100, 0), const Offset(100, 200)),
        (const Offset(200, 0), const Offset(200, 200)),
        (const Offset(0, 70), const Offset(300, 70)),
        (const Offset(0, 140), const Offset(300, 140)),
      ]);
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

  group('repeating', () {
    const bounds = Rect.fromLTWH(10, 10, 50, 20);

    test('a row or a column, gap apart', () {
      expect(arrayOffsets(bounds: bounds, across: 3, down: 1, gap: 5), [
        const Offset(55, 0),
        const Offset(110, 0),
      ]);
      expect(arrayOffsets(bounds: bounds, across: 1, down: 2, gap: 0), [
        const Offset(0, 20),
      ]);
      expect(arrayOffsets(bounds: bounds, across: 1, down: 1, gap: 0), isEmpty);
    });

    test('overlapping, but each copy further along', () {
      expect(arrayOffsets(bounds: bounds, across: 2, down: 1, gap: -40), [
        const Offset(10, 0),
      ]);
      double minGap(int across, int down) =>
          arrayMinGap(bounds.size, across: across, down: down, minStep: 1);
      expect(minGap(3, 1), -49);
      expect(minGap(1, 3), -19);
      expect(minGap(2, 2), -19, reason: 'the shorter side');
      expect(minGap(1, 1), 0);
    });

    test('a grid, row by row, any way round', () {
      expect(arrayOffsets(bounds: bounds, across: 2, down: 2, gap: 5), [
        const Offset(55, 0),
        const Offset(0, 25),
        const Offset(55, 25),
      ]);
      expect(
        arrayOffsets(
          bounds: bounds,
          across: 2,
          down: 2,
          leftward: true,
          upward: true,
          gap: 5,
        ),
        [const Offset(-55, 0), const Offset(0, -25), const Offset(-55, -25)],
      );
    });

    test('never more copies than the limit', () {
      for (final other in [1, 2, 3, 7, arrayCountRange.max]) {
        final along = arrayMaxAlong(other);
        expect(along, inInclusiveRange(1, arrayCountRange.max));
        expect(along * other, lessThanOrEqualTo(arrayMaxCopies));
      }
      expect(arrayMaxAlong(1), arrayCountRange.max);
    });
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
    Finder stepper(String label) => find.ancestor(
      of: find.text(label),
      matching: find.byType(NumberStepper),
    );
    // The bar scrolls sideways on a phone: to each control first.
    Future<void> tapOn(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> tapIn(Finder stepper, IconData icon) =>
        tapOn(find.descendant(of: stepper, matching: find.byIcon(icon)));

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

    // Dividing shows 2 columns at once, on the page and selected.
    await tapOn(find.byTooltip(strings.divide));
    expect(strokes(), hasLength(2));
    // By length: columns as wide as the 2 shown, then 10 mm narrower.
    await tapOn(find.byTooltip(strings.byLength));
    expect(strokes(), hasLength(2));
    final widthMm = EditorPage.unitsToMm(box.width);
    final columnMm = tester
        .widget<NumberStepper>(stepper(strings.columnWidth))
        .value;
    expect(columnMm, moreOrLessEquals(widthMm / 2, epsilon: 0.5));
    await tester.ensureVisible(stepper(strings.columnWidth));
    await tester.enterText(
      find.descendant(
        of: stepper(strings.columnWidth),
        matching: find.byType(TextField),
      ),
      '${(columnMm - 10).round()}',
    );
    await tester.pumpAndSettle();
    expect(
      strokes(),
      hasLength(
        1 +
            Divisible.fractionsEvery(
              EditorPage.mmToExactUnits((columnMm - 10).roundToDouble()),
              box.width,
            ).length,
      ),
    );
    // Back to parts: as before.
    await tapOn(find.byTooltip(strings.byParts));
    expect(strokes(), hasLength(2));

    // + makes 3 columns; dragging across the rows makes 4 rows.
    await tapIn(stepper(strings.columns), Icons.add);
    expect(strokes(), hasLength(3));
    final rows = find.descendant(
      of: stepper(strings.rows),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(rows);
    await tester.pumpAndSettle();
    await tester.drag(
      rows,
      // 3 steps, past the touch slop.
      const Offset(NumberStepping.dragPerStep * 3.5, 0),
      // The stepper takes the drag, over its field.
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    // 2 columns and 3 rows of lines.
    expect(strokes(), hasLength(6));
    expect(SelectBox.currentSelect.selectResult.strokes, hasLength(6));
    // Dragging doesn't start typing (no keyboard).
    expect(
      tester.widget<TextField>(rows).focusNode?.hasFocus ??
          FocusManager.instance.primaryFocus?.context?.widget is EditableText,
      isFalse,
    );
    // ✕ takes them away again; dividing once more and ✓ keeps them.
    await tapOn(find.byTooltip(t.common.cancel));
    expect(strokes(), hasLength(1));
    expect(SelectBox.currentSelect.selectResult.strokes, hasLength(1));
    await tapOn(find.byTooltip(strings.divide));
    await tapIn(stepper(strings.columns), Icons.add);
    await tapIn(stepper(strings.rows), Icons.add);
    await tapOn(find.byTooltip(t.common.done));
    expect(strokes(), hasLength(4));
    expect(SelectBox.currentSelect.selectResult.strokes, hasLength(4));

    // Now not a single box: dividing isn't offered.
    expect(find.byTooltip(strings.divideUnavailable), findsOneWidget);

    // Repeated 3 times in all, downwards, 5 mm apart.
    await tapOn(find.byTooltip(strings.array));
    expect(strokes(), hasLength(8));
    // Across back to 1 and 3 down, then up instead.
    await tapIn(stepper(strings.across), Icons.remove);
    await tapIn(stepper(strings.down), Icons.add);
    await tapIn(stepper(strings.down), Icons.add);
    await tapOn(find.byTooltip(strings.directionDown));
    await tapOn(find.byTooltip(strings.directionDown));
    await tester.ensureVisible(stepper(strings.gap));
    // Below no gap: overlapping.
    await tapIn(stepper(strings.gap), Icons.remove);
    expect(
      find.descendant(of: stepper(strings.gap), matching: find.text('-0.5')),
      findsOneWidget,
    );
    await tester.enterText(
      find.descendant(
        of: stepper(strings.gap),
        matching: find.byType(TextField),
      ),
      '5',
    );
    await tester.pumpAndSettle();
    await tapOn(find.byTooltip(t.common.done));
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

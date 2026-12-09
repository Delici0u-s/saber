import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/components/toolbar/eraser_modal.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:sbn/has_size.dart';
import 'package:sbn/tool_id.dart';

/// A line from (100, y) to (300, y) drawn with [toolId].
Stroke _line(double y, {ToolId toolId = .fountainPen, bool isTape = false}) =>
    Stroke(
        color: Colors.black,
        pressureEnabled: false,
        options: StrokeOptions(size: 4),
        pageIndex: 0,
        page: const HasSize(EditorPage.defaultSize),
        toolId: toolId,
        isTape: isTape,
      )
      ..addPoint(Offset(100, y))
      ..addPoint(Offset(300, y))
      ..markPolygonNeedsUpdating();

/// A filled square around [center], [half] from its middle to its sides.
Stroke _filledSquare(Offset center, double half) =>
    Stroke(
        color: Colors.black,
        pressureEnabled: false,
        options: StrokeOptions(size: 4),
        pageIndex: 0,
        page: const HasSize(EditorPage.defaultSize),
        toolId: .fountainPen,
      )
      ..setShape(
        PathShape.polygon([
          center + Offset(-half, -half),
          center + Offset(half, -half),
          center + Offset(half, half),
          center + Offset(-half, half),
        ]),
      )
      ..fill = Colors.red;

void main() {
  FlavorConfig.setup();

  late String filter;
  setUp(() => filter = stows.lastEraserFilter.value);
  tearDown(() => stows.lastEraserFilter.value = filter);

  /// A pen line, a highlighter line and a tape strip, each crossing x = 200.
  List<Stroke> inks() => [
    _line(100),
    _line(200, toolId: .highlighter),
    _line(300, toolId: .shapePen, isTape: true),
  ];

  for (final areaEraser in [false, true]) {
    final mode = areaEraser ? 'area eraser' : 'stroke eraser';
    for (final (filter, erased) in [
      (EraserFilter.everything, [0, 1, 2]),
      (EraserFilter.pens, [0]),
      (EraserFilter.markers, [1, 2]),
      (EraserFilter.fills, <int>[]),
    ]) {
      test('$mode, ${filter.name}: erases strokes $erased', () {
        EraserFilter.current = filter;
        final strokes = inks();
        final before = List.of(strokes);
        final eraser = Eraser(size: 10, areaEraser: areaEraser);
        for (final y in [100.0, 200.0, 300.0]) {
          for (final stroke in eraser.checkForOverlappingStrokes(
            Offset(200, y),
            strokes,
          )) {
            strokes.remove(stroke);
          }
        }
        eraser.onDragEnd();
        for (var i = 0; i < before.length; i++) {
          final touched =
              !strokes.contains(before[i]) ||
              before[i].length != 2 ||
              strokes.length > before.length;
          if (erased.contains(i)) {
            expect(touched, isTrue, reason: 'stroke $i');
          } else {
            expect(strokes, contains(before[i]), reason: 'stroke $i');
            expect(before[i].length, 2, reason: 'stroke $i');
          }
        }
      });
    }

    test('$mode: inside a fill, only the fill goes, as one undo step', () {
      for (final filter in EraserFilter.values) {
        EraserFilter.current = filter;
        final square = _filledSquare(const Offset(300, 300), 100);
        final strokes = [square];
        final eraser = Eraser(size: 10, areaEraser: areaEraser);
        final removed = eraser.checkForOverlappingStrokes(
          const Offset(300, 300),
          strokes,
        );
        final result = eraser.onDragEnd();
        expect(removed, isEmpty, reason: filter.name);
        expect(strokes, [same(square)], reason: filter.name);
        if (filter.erasesFills) {
          expect(square.fill, isNull, reason: filter.name);
          // Undo puts back the stroke as it was, with its fill.
          expect(result.erasedStrokes.single.fill, Colors.red);
          expect(result.replacementStrokes, [same(square)]);
        } else {
          expect(square.fill, Colors.red, reason: filter.name);
          expect(result.erasedStrokes, isEmpty, reason: filter.name);
        }
      }
    });

    test('$mode: the fill, then its outline: the stroke is gone', () {
      EraserFilter.current = .everything;
      final square = _filledSquare(const Offset(300, 300), 100);
      final strokes = [square];
      final eraser = Eraser(size: 10, areaEraser: areaEraser);
      for (final position in [
        const Offset(300, 300),
        const Offset(300, 250),
        const Offset(300, 200),
      ]) {
        for (final stroke in eraser.checkForOverlappingStrokes(
          position,
          strokes,
        )) {
          strokes.remove(stroke);
        }
      }
      final result = eraser.onDragEnd();
      // The original, with its fill, for undo.
      expect(result.erasedStrokes.single.fill, Colors.red);
      if (!areaEraser) {
        expect(strokes, isEmpty);
        expect(result.replacementStrokes, isEmpty);
      } else {
        // Cut open: the rest of the outline, without its fill.
        for (final stroke in strokes) {
          expect(stroke.fill, isNull);
        }
      }
    });
  }

  test('cutting a stroke in two keeps only the original for undo', () {
    EraserFilter.current = .everything;
    final line = Stroke(
      color: Colors.black,
      pressureEnabled: false,
      options: StrokeOptions(size: 4),
      pageIndex: 0,
      page: const HasSize(EditorPage.defaultSize),
      toolId: .fountainPen,
    );
    for (var x = 100.0; x <= 300; x += 5) {
      line.addPoint(Offset(x, 100));
    }
    line.markPolygonNeedsUpdating();
    final drawn = line.length;
    final strokes = [line];
    final eraser = Eraser(size: 10, areaEraser: true);
    // Twice in one drag, at the cut.
    for (var i = 0; i < 2; i++) {
      eraser.checkForOverlappingStrokes(const Offset(200, 100), strokes);
    }
    final result = eraser.onDragEnd();
    expect(strokes, hasLength(2));
    // Undo removes both halves and puts back only the whole line.
    expect(result.erasedStrokes, hasLength(1));
    expect(result.erasedStrokes.single.length, drawn);
    expect(result.replacementStrokes, unorderedEquals(strokes));
  });

  testWidgets('the eraser tab picks what it erases', (tester) async {
    final eraser = Eraser();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              scrollDirection: .horizontal,
              child: EraserModal(getTool: () => eraser),
            ),
          ),
        ),
      ),
    );
    for (final filter in [...EraserFilter.values.reversed]) {
      await tester.ensureVisible(find.byTooltip(filter.label));
      await tester.tap(find.byTooltip(filter.label));
      await tester.pumpAndSettle();
      expect(EraserFilter.current, filter);
      expect(stows.lastEraserFilter.value, filter.name);
    }
    // Let the tooltips hide.
    await tester.pump(const Duration(seconds: 10));
  });
}

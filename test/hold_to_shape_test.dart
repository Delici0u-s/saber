import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/line_style.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/shape_placer.dart';

/// Points around a circle, ending where it started.
List<Offset> _circle({int steps = 64}) => [
  for (var i = 0; i <= steps; i++)
    const Offset(500, 500) + Offset.fromDirection(2 * pi * i / steps, 200),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlavorConfig.setup();
  final delay = Duration(milliseconds: stows.holdToShapeDelay.value);

  /// Draws [points] with [pen], then runs [afterDrawing], and ends the stroke.
  Stroke? draw(
    Pen pen,
    List<Offset> points, {
    required void Function(FakeAsync async) afterDrawing,
  }) {
    late Stroke? stroke;
    fakeAsync((async) {
      pen.onDragStart(points.first, EditorPage(), 0, null);
      for (final point in points.skip(1)) {
        pen.onDragUpdate(point, null);
      }
      afterDrawing(async);
      stroke = pen.onDragEnd();
    });
    return stroke;
  }

  group('hold to shape', () {
    setUp(() => stows.holdToShapeDelay.value = delay.inMilliseconds);
    tearDown(() => Pen.detectedShape = null);

    test('holding still at the end turns a circle into a shape', () {
      final stroke = draw(
        Pen.fountainPen(),
        _circle(),
        afterDrawing: (async) => async.elapse(delay * 2),
      );
      expect(stroke?.shape, isA<EllipseShape>());
    });

    test('a styled shape keeps its style, without changing the pen', () {
      final pen = Pen.fountainPen();
      final previousStyle = pen.lineStyle;
      addTearDown(() => pen.lineStyle = previousStyle);
      pen.lineStyle = .dotted;
      final taper = pen.options.start.taperEnabled;
      final stroke = draw(
        pen,
        _circle(),
        afterDrawing: (async) => async.elapse(delay * 2),
      )!;
      expect(stroke.lineStyle, LineStyle.dotted);
      expect(stroke.isInPieces, isTrue);
      expect(stroke.highQualityPieces.length, greaterThan(10));
      // Still round: every point on the circle the drawing was close to.
      for (final point in stroke.points) {
        expect((point - const Offset(500, 500)).distance, closeTo(200, 20));
      }
      expect(pen.options.start.taperEnabled, taper);
    });

    test('releasing before the delay keeps the drawn stroke', () {
      final stroke = draw(
        Pen.fountainPen(),
        _circle(),
        afterDrawing: (async) => async.elapse(delay ~/ 2),
      );
      expect(stroke?.shape, isNull);
    });

    test('jitter within the stroke width still counts as holding', () {
      final pen = Pen.fountainPen();
      final end = _circle().last;
      final stroke = draw(
        pen,
        _circle(),
        afterDrawing: (async) {
          for (var i = 0; i < 4; i++) {
            async.elapse(delay ~/ 4);
            pen.onDragUpdate(end + Offset(pen.options.size / 2, 0), null);
          }
          async.elapse(delay ~/ 4);
        },
      );
      expect(stroke?.shape, isA<EllipseShape>());
    });

    test('moving on after a shape was recognized adjusts it', () {
      final pen = Pen.fountainPen();
      // Held at the circle's right; its left stays put.
      final heldAt = _circle().last;
      final stroke = draw(
        pen,
        _circle(),
        afterDrawing: (async) {
          async.elapse(delay * 2);
          expect(Pen.detectedShape, isA<EllipseShape>());
          final inkLength = Pen.currentStroke!.points.length;
          pen.onDragUpdate(heldAt + const Offset(200, 0), null);
          expect(
            Pen.currentStroke!.points.length,
            inkLength,
            reason: 'the shape follows the pen, not the ink',
          );
        },
      );
      final ellipse = stroke!.shape! as EllipseShape;
      expect(ellipse.u.distance, closeTo(300, 10));
      expect(ellipse.v.distance, closeTo(300, 10));
      expect(ellipse.center.dx, closeTo(600, 10));
      expect(ellipse.center.dy, closeTo(500, 10));
    });

    test('moving on turns the shape with the pen', () {
      final pen = Pen.fountainPen();
      const start = Offset(100, 100), end = Offset(400, 100);
      final stroke = draw(
        pen,
        [for (var i = 0; i <= 30; i++) Offset.lerp(start, end, i / 30)!],
        afterDrawing: (async) {
          async.elapse(delay * 2);
          expect(Pen.detectedShape, isA<PathShape>());
          pen.onDragUpdate(const Offset(100, 400), null);
        },
      );
      final [from, to] = stroke!.shape!.anchors;
      expect(from, start);
      expect((to - const Offset(100, 400)).distance, lessThan(1e-6));
    });

    test('does nothing when disabled', () {
      stows.holdToShapeDelay.value = -1;
      final stroke = draw(
        Pen.fountainPen(),
        _circle(),
        afterDrawing: (async) => async.elapse(const Duration(hours: 1)),
      );
      expect(stroke?.shape, isNull);
    });
  });

  test("the shapes' Auto turns a circle into a shape on release", () {
    stows.holdToShapeDelay.value = -1;
    final placer = ShapePlacer.currentPlacer;
    final sample = placer.sample;
    addTearDown(() => placer.sample = sample);
    placer.chooseAuto();
    final stroke = draw(placer, _circle(), afterDrawing: (_) {});
    expect(stroke?.shape, isA<EllipseShape>());
  });

  group('shape pen (the pen tab\'s toggle)', () {
    late bool shapes;
    setUp(() => shapes = stows.lastPenTabShapes.value);
    tearDown(() {
      stows.lastPenTabShapes.value = shapes;
      Pen.detectedShape = null;
    });

    for (final on in [true, false]) {
      test('${on ? 'on' : 'off'}: a circle lifted right away '
          '${on ? 'becomes a shape' : 'stays ink'}', () {
        stows.lastPenTabShapes.value = on;
        for (final pen in [Pen.fountainPen(), Pen.ballpointPen()]) {
          final stroke = draw(pen, _circle(), afterDrawing: (_) {});
          expect(stroke?.shape, on ? isA<EllipseShape>() : isNull);
          // The stroke as drawn, for undo.
          expect(Pen.drawnStroke, on ? isNotNull : isNull);
        }
      });
    }

    test('only for the pen tab: not the highlighter', () {
      stows.lastPenTabShapes.value = true;
      final stroke = draw(Highlighter(), _circle(), afterDrawing: (_) {});
      expect(stroke?.shape, isNull);
    });

    test('a scribble stays ink', () {
      stows.lastPenTabShapes.value = true;
      final scribble = [
        for (var i = 0; i <= 12; i++)
          Offset(100 + (i.isEven ? 0 : 300), 100 + i * 4.0),
      ];
      final stroke = draw(Pen.fountainPen(), scribble, afterDrawing: (_) {});
      if (stows.scribbleToErase.value) expect(stroke?.shape, isNull);
    });
  });
}

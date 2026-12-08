import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:saber/components/canvas/shape_recognizer.dart';
import 'package:saber/components/canvas/stroke_shape.dart';

/// How wide the test strokes are.
const _strokeSize = 5.0;

/// The sizes (across) and turns the samples are drawn at.
const _sizes = [60.0, 300.0, 1500.0];
const _turns = [0.0, 0.5, 2.2];

/// Seeds for how the samples wobble.
const _seeds = [1, 2, 3];

/// Points along [corners] (closing back to the first if [closed]), about
/// [step] apart, wobbling by up to [wobble] of the size like a hand, with
/// the corners rounded by [rounding] of the size.
List<Offset> _drawn(
  List<Offset> corners, {
  bool closed = false,
  double wobble = 0.015,
  double rounding = 0.02,
  double overshoot = 0,
  int seed = 1,
}) {
  final random = Random(seed);
  final path = [...corners, if (closed) corners.first];
  var size = 0.0;
  for (final a in corners) {
    for (final b in corners) {
      size = max(size, (a - b).distance);
    }
  }
  final step = size / 200;
  final points = <Offset>[];
  for (var i = 0; i < path.length - 1; i++) {
    final a = path[i], b = path[i + 1];
    final count = max(2, ((b - a).distance / step).ceil());
    for (var j = 0; j < count; j++) {
      points.add(Offset.lerp(a, b, j / count)!);
    }
  }
  points.add(path.last);
  if (closed && overshoot > 0) {
    final extra = (overshoot * points.length).round();
    points.addAll(points.skip(1).take(extra));
  }
  // Rounded corners: each point the mean of its neighbours within reach.
  final reach = max(1, (rounding * size / step).round());
  final smooth = [
    for (var i = 0; i < points.length; i++)
      () {
        var sum = Offset.zero;
        var count = 0;
        for (var j = i - reach; j <= i + reach; j++) {
          if (j < 0 || j >= points.length) continue;
          sum += points[j];
          count++;
        }
        return sum / count.toDouble();
      }(),
  ];
  // A slow wobble.
  final phaseX = random.nextDouble() * 2 * pi;
  final phaseY = random.nextDouble() * 2 * pi;
  return [
    for (var i = 0; i < smooth.length; i++)
      smooth[i] +
          Offset(
                sin(i / 17 + phaseX) + 0.3 * (random.nextDouble() - 0.5),
                cos(i / 23 + phaseY) + 0.3 * (random.nextDouble() - 0.5),
              ) *
              (wobble * size),
  ];
}

/// [points] turned by [turn] around the origin and scaled by [scale], then
/// moved by [offset].
List<Offset> _placed(
  List<Offset> points, {
  double turn = 0,
  double scale = 1,
  Offset offset = const Offset(500, 500),
}) => [
  for (final p in points)
    offset +
        Offset(
              p.dx * cos(turn) - p.dy * sin(turn),
              p.dx * sin(turn) + p.dy * cos(turn),
            ) *
            scale,
];

/// The corners of a regular [n]-gon of radius 0.5, first one up.
List<Offset> _regular(int n, {double radius = 0.5, int every = 1}) => [
  for (var i = 0; i < n; i++)
    Offset.fromDirection(-pi / 2 + 2 * pi * i * every / n, radius),
];

List<Offset> _star(int points) => [
  for (var i = 0; i < 2 * points; i++)
    Offset.fromDirection(-pi / 2 + pi * i / points, i.isEven ? 0.5 : 0.2),
];

StrokeShape? _recognize(List<Offset> points, {bool tidy = true}) =>
    ShapeRecognizer.recognize(points, strokeSize: _strokeSize, tidy: tidy);

/// Runs [check] for [corners] drawn at every size and turn.
void _everyWay(
  String name,
  List<Offset> corners,
  void Function(StrokeShape? shape, double size, double turn) check, {
  bool closed = false,
  double overshoot = 0,
}) {
  for (final size in _sizes) {
    for (final turn in _turns) {
      for (final seed in _seeds) {
        test('$name, $size across, turned $turn, wobble $seed', () {
          final points = _placed(
            _drawn(corners, closed: closed, overshoot: overshoot, seed: seed),
            turn: turn,
            scale: size,
          );
          check(_recognize(points), size, turn);
        });
      }
    }
  }
}

int _corners(StrokeShape? shape) => (shape! as PathShape).points.length;

void main() {
  group('closed', () {
    for (final (name, n) in [
      ('triangle', 3),
      ('square', 4),
      ('pentagon', 5),
      ('hexagon', 6),
    ]) {
      _everyWay(name, _regular(n), closed: true, (shape, size, turn) {
        expect(shape, isA<PathShape>());
        expect((shape! as PathShape).closed, isTrue);
        expect(_corners(shape), n);
      });
    }

    _everyWay(
      'a rectangle',
      const [Offset.zero, Offset(1, 0), Offset(1, 0.5), Offset(0, 0.5)],
      closed: true,
      (shape, size, turn) => expect(_corners(shape), 4),
    );

    _everyWay(
      'a parallelogram',
      const [Offset.zero, Offset(1, 0), Offset(1.3, 0.6), Offset(0.3, 0.6)],
      closed: true,
      (shape, size, turn) => expect(_corners(shape), 4),
    );

    _everyWay('a five-pointed star', _star(5), closed: true, (
      shape,
      size,
      turn,
    ) {
      expect(_corners(shape), 10);
    });

    _everyWay(
      'a pentagram drawn in one go',
      _regular(5, every: 2),
      closed: true,
      (shape, size, turn) => expect(_corners(shape), 5),
    );

    _everyWay('a circle', _regular(64), closed: true, overshoot: 0.05, (
      shape,
      size,
      turn,
    ) {
      expect(shape, isA<EllipseShape>());
      final ellipse = shape! as EllipseShape;
      expect(ellipse.u.distance, closeTo(size / 2, size * 0.05));
      expect(ellipse.u.distance, ellipse.v.distance, reason: 'tidied');
    });

    _everyWay(
      'a circle stopping a tenth short of its start',
      _regular(64).take(59).toList(),
      (shape, size, turn) => expect(shape, isA<EllipseShape>()),
    );

    _everyWay('a circle with its ends curling in', () {
      final arc = _regular(64).take(59).toList();
      // Hooks turning back in towards the middle.
      return [arc.first * 0.85, ...arc, arc.last * 0.85];
    }(), (shape, size, turn) => expect(shape, isA<EllipseShape>()));

    _everyWay(
      'a circle drawn on past its start',
      _regular(64),
      closed: true,
      overshoot: 0.25,
      (shape, size, turn) => expect(shape, isA<EllipseShape>()),
    );

    _everyWay(
      'a square drawn on past its start',
      _regular(4),
      closed: true,
      overshoot: 0.2,
      (shape, size, turn) => expect(_corners(shape), 4),
    );

    _everyWay(
      'a squashed circle is meant as one',
      [for (final p in _regular(64)) Offset(p.dx, p.dy * 0.77)],
      closed: true,
      (shape, size, turn) {
        final circle = shape! as EllipseShape;
        expect(circle.u.distance, circle.v.distance);
      },
    );

    for (final ratio in [2.0, 4.0]) {
      _everyWay(
        'an ellipse $ratio times as long as wide',
        [for (final p in _regular(64)) Offset(p.dx, p.dy / ratio)],
        closed: true,
        (shape, size, turn) {
          final ellipse = shape! as EllipseShape;
          final (a, b) = (ellipse.u.distance, ellipse.v.distance);
          expect(max(a, b), closeTo(size / 2, size * 0.05));
          expect(min(a, b), closeTo(size / 2 / ratio, size * 0.05));
        },
      );
    }

    _everyWay('an ellipse curling in at its end', () {
      final arc = [
        for (final p in _regular(64).take(59)) Offset(p.dx, p.dy * 0.5),
      ];
      // A gradual curl, turning in towards the middle.
      final end = arc.last, along = arc.last - arc[arc.length - 2];
      return [
        ...arc,
        end + along * 1.5 + end * -0.08,
        end + along * 2 + end * -0.2,
      ];
    }(), (shape, size, turn) => expect(shape, isA<EllipseShape>()));

    _everyWay(
      'a teardrop is no shape',
      [
        for (var i = 0; i < 48; i++)
          () {
            final angle = 2 * pi * i / 48;
            final r = 0.5 * pow(sin(angle / 2), 1.5);
            return Offset.fromDirection(angle, r);
          }(),
      ],
      closed: true,
      (shape, size, turn) => expect(shape, isNull),
    );
  });

  group('open', () {
    _everyWay('a line', const [Offset.zero, Offset(1, 0)], (shape, size, turn) {
      final path = shape! as PathShape;
      expect(path.closed, isFalse);
      expect(path.points.length, 2);
      expect(path.startHead || path.endHead, isFalse);
    });

    _everyWay(
      'connected lines',
      const [Offset.zero, Offset(1, 0), Offset(0.6, 0.8), Offset(1.4, 0.8)],
      (shape, size, turn) {
        final path = shape! as PathShape;
        expect(path.closed, isFalse);
        expect(path.points.length, 4);
      },
    );

    // A shaft, then one side of the head back from the tip.
    final arrow = [
      Offset.zero,
      const Offset(1, 0),
      const Offset(1, 0) + Offset.fromDirection(pi * 5 / 6, 0.2),
    ];
    _everyWay('an arrow', arrow, (shape, size, turn) {
      final path = shape! as PathShape;
      expect(path.points.length, 2);
      expect(path.endHead, isTrue);
      expect(path.startHead, isFalse);
    });

    _everyWay(
      'an arrow with both sides of its head',
      [
        ...arrow,
        const Offset(1, 0),
        const Offset(1, 0) + Offset.fromDirection(-pi * 5 / 6, 0.2),
      ],
      (shape, size, turn) {
        final path = shape! as PathShape;
        expect(path.points.length, 2);
        expect(path.endHead, isTrue);
      },
    );

    _everyWay(
      'a double arrow',
      [
        Offset.zero + Offset.fromDirection(-pi / 6, 0.2),
        Offset.zero,
        ...arrow.skip(1),
      ],
      (shape, size, turn) {
        final path = shape! as PathShape;
        expect(path.points.length, 2);
        expect(path.startHead && path.endHead, isTrue);
      },
    );

    _everyWay('an arc is no shape', [
      for (var i = 0; i <= 16; i++) Offset.fromDirection(pi * i / 16, 0.5),
    ], (shape, size, turn) => expect(shape, isNull));

    _everyWay('a wave is no shape', [
      for (var i = 0; i <= 40; i++) Offset(i / 40, 0.2 * sin(i / 40 * 2 * pi)),
    ], (shape, size, turn) => expect(shape, isNull));
  });

  group('tidying', () {
    test('a nearly level line becomes level', () {
      final shape =
          _recognize(
                _placed(
                  _drawn(const [Offset.zero, Offset(1, 0.05)]),
                  scale: 300,
                ),
              )!
              as PathShape;
      final [start, end] = shape.anchors;
      expect(end.dy, closeTo(start.dy, 1e-9));
    });

    test('a line at an odd angle keeps it', () {
      final shape =
          _recognize(
                _placed(
                  _drawn(const [Offset.zero, Offset(1, 0.3)]),
                  scale: 300,
                ),
              )!
              as PathShape;
      final [start, end] = shape.anchors;
      expect((end - start).direction, closeTo(atan2(0.3, 1), 0.05));
    });

    test('a sloppy square becomes exact and level', () {
      final shape =
          _recognize(
                _placed(
                  _drawn(_regular(4), closed: true),
                  turn: pi / 4 + 0.04,
                  scale: 300,
                ),
              )!
              as PathShape;
      final corners = shape.anchors;
      final sides = [
        for (var i = 0; i < 4; i++) corners[(i + 1) % 4] - corners[i],
      ];
      for (final side in sides) {
        expect(side.distance, closeTo(sides.first.distance, 1e-6));
        // Level or upright.
        expect(min(side.dx.abs(), side.dy.abs()), closeTo(0, 1e-6));
      }
    });

    test('a nearly round ellipse becomes a circle', () {
      final shape =
          _recognize(
                _placed(
                  _drawn([
                    for (final p in _regular(64)) Offset(p.dx, p.dy * 0.93),
                  ], closed: true),
                  scale: 300,
                ),
              )!
              as EllipseShape;
      expect(shape.u.distance, shape.v.distance);
    });

    test('without tidying, a squashed circle stays an ellipse', () {
      final shape =
          _recognize(
                _placed(
                  _drawn([
                    for (final p in _regular(64)) Offset(p.dx, p.dy * 0.8),
                  ], closed: true),
                  scale: 300,
                ),
                tidy: false,
              )!
              as EllipseShape;
      final (a, b) = (shape.u.distance, shape.v.distance);
      expect(max(a, b), closeTo(150, 15));
      expect(min(a, b), closeTo(120, 15));
    });

    test('without tidying, shapes stay as drawn', () {
      final shape =
          _recognize(
                _placed(
                  _drawn(const [Offset.zero, Offset(1, 0.05)]),
                  scale: 300,
                ),
                tidy: false,
              )!
              as PathShape;
      final [start, end] = shape.anchors;
      expect((end - start).direction, isNot(0));
    });
  });

  test('a stroke a few widths across is no shape', () {
    expect(
      _recognize(
        _placed(_drawn(_regular(4), closed: true), scale: 2 * _strokeSize),
      ),
      isNull,
    );
  });

  test('a scribble is no shape', () {
    final random = Random(3);
    final points = [
      for (var i = 0; i < 300; i++)
        Offset(random.nextDouble() * 300, random.nextDouble() * 300),
    ];
    expect(_recognize(points), isNull);
  });
}

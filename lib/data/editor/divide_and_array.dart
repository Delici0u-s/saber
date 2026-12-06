import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/data/tools/pen.dart';

/// A selection that can be divided into equal parts (see
/// [DivisibleLine.marks] and [DivisibleBox.lines]): a single straight line,
/// or a single four-cornered box (e.g. a rectangle, also turned).
sealed class Divisible {
  const new();

  /// The fewest and most parts a line, or columns or rows a box, is
  /// divided into.
  static const partsRange = (min: 1, max: 100);

  /// What [strokes] and [images], a selection, can be divided as, or null
  /// if they can't.
  static Divisible? of(List<Stroke> strokes, List<EditorImage> images) {
    if (images.isNotEmpty || strokes.length != 1) return null;
    final stroke = strokes.single;
    return switch (StrokeShape.of(stroke)) {
      PathShape(points: [final a, final b], closed: false)
          when !a.smooth && !b.smooth =>
        DivisibleLine(stroke, a.position, b.position),
      PathShape(points: [final a, final b, final c, final d], closed: true)
          when [a, b, c, d].every((corner) => !corner.smooth) =>
        DivisibleBox(stroke, [a.position, b.position, c.position, d.position]),
      _ => null,
    };
  }

  /// The stroke divided, whose look the new lines take.
  Stroke get stroke;

  /// The new lines, as strokes looking like [stroke], from the [ends] of
  /// each.
  List<Stroke> strokesFor(Iterable<(Offset, Offset)> ends) => [
    for (final (start, end) in ends)
      Pen.shapeStroke(stroke, PathShape.line(start, end)),
  ];
}

/// A straight line from [start] to [end], divided by marks across it.
class DivisibleLine extends Divisible {
  const new(this.stroke, this.start, this.end);

  @override
  final Stroke stroke;
  final Offset start, end;

  /// How long the marks across the line are, in widths of [stroke].
  static const markLengthPerWidth = 4.0;

  /// The marks dividing the line into [parts] equal parts, across it.
  List<(Offset, Offset)> marks(int parts) {
    final along = end - start;
    if (parts < 2 || along.distance == 0) return const [];
    final across =
        Offset(-along.dy, along.dx) /
        along.distance *
        (stroke.options.size * markLengthPerWidth / 2);
    return [
      for (var i = 1; i < parts; i++)
        if (Offset.lerp(start, end, i / parts)! case final point)
          (point - across, point + across),
    ];
  }
}

/// A box with [corners] (in order round it), divided by lines between its
/// opposite sides.
class DivisibleBox extends Divisible {
  const new(this.stroke, this.corners);

  @override
  final Stroke stroke;
  final List<Offset> corners;

  /// The lines dividing the box into [columns] equal parts between its
  /// first and second corner (across, for a rectangle drawn from its top
  /// left) and [rows] between its first and last.
  List<(Offset, Offset)> lines({required int columns, required int rows}) {
    final [a, b, c, d] = corners;
    Offset at(Offset from, Offset to, double t) => Offset.lerp(from, to, t)!;
    return [
      for (var i = 1; i < columns; i++)
        (at(a, b, i / columns), at(d, c, i / columns)),
      for (var i = 1; i < rows; i++) (at(a, d, i / rows), at(b, c, i / rows)),
    ];
  }
}

/// How to divide a [Divisible]: into [parts] (a line's parts, or a box's
/// columns) and, for a box, [rows].
typedef DivideOptions = ({int parts, int rows});

/// How to repeat a selection (see [arrayOffsets]): [count] in all,
/// towards [direction], [gapMm] apart.
typedef RepeatOptions = ({int count, ArrayDirection direction, double gapMm});

/// Dividing or repeating the selection, shown on the page while its
/// options change ([previewDivide], [previewRepeat]) until [finish]ed.
class SelectionAdditions {
  const new({
    required this.divisible,
    required this.previewDivide,
    required this.previewRepeat,
    required this.finish,
  });

  /// What the selection can be divided as, if it can.
  final Divisible? divisible;
  final ValueChanged<DivideOptions> previewDivide;
  final ValueChanged<RepeatOptions> previewRepeat;

  /// Keeps what's shown, or removes it if not [keep].
  final void Function({required bool keep}) finish;

  static const DivideOptions defaultDivide = (parts: 2, rows: 1);
  static const RepeatOptions defaultRepeat = (
    count: 2,
    direction: ArrayDirection.right,
    gapMm: 0,
  );
}

/// Which way an array of copies goes (see [arrayOffsets]).
enum ArrayDirection { right, down }

/// The fewest and most copies in an array, the selection included.
const arrayCountRange = (min: 2, max: 100);

/// Where to put copies of a selection whose content is within [bounds] so
/// there are [count] of them in all, side by side towards [direction],
/// [gap] apart: the offset of each copy after the selection itself.
List<Offset> arrayOffsets({
  required Rect bounds,
  required int count,
  required ArrayDirection direction,
  required double gap,
}) {
  final step = switch (direction) {
    .right => Offset(bounds.width + gap, 0),
    .down => Offset(0, bounds.height + gap),
  };
  return [for (var i = 1; i < count; i++) step * i.toDouble()];
}

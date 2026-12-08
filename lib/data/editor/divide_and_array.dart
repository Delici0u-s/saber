import 'dart:math';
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

  /// Where [parts] equal parts meet, as fractions of the way along.
  static List<double> equalFractions(int parts) => [
    for (var i = 1; i < parts; i++) i / parts,
  ];

  /// Where parts [step] long meet along a [length], as fractions of the way
  /// along: the remainder is left at the end. At most [partsRange]'s parts.
  static List<double> fractionsEvery(double step, double length) {
    if (!(step > 0) || !(length > 0)) return const [];
    // Short of the end by a hair's breadth: no mark right on it.
    final last = length * (1 - 1e-9);
    return [
      for (var i = 1; i < partsRange.max && step * i < last; i++)
        step * i / length,
    ];
  }

  /// The shortest step [fractionsEvery] is to be given along [length] to
  /// stay within [partsRange], rounded up to whole [stepOf]s.
  static double shortestStep(double length, double stepOf) =>
      max(stepOf, (length / partsRange.max / stepOf).ceil() * stepOf);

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

  /// How long the line is.
  double get length => (end - start).distance;

  /// The marks dividing the line into [parts] equal parts, across it.
  List<(Offset, Offset)> marks(int parts) =>
      marksAt(Divisible.equalFractions(parts));

  /// Marks across the line at [fractions] of the way along it.
  List<(Offset, Offset)> marksAt(List<double> fractions) {
    final along = end - start;
    if (fractions.isEmpty || along.distance == 0) return const [];
    final across =
        Offset(-along.dy, along.dx) /
        along.distance *
        (stroke.options.size * markLengthPerWidth / 2);
    return [
      for (final fraction in fractions)
        if (Offset.lerp(start, end, fraction)! case final point)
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
  List<(Offset, Offset)> lines({required int columns, required int rows}) =>
      linesAt(
        columns: Divisible.equalFractions(columns),
        rows: Divisible.equalFractions(rows),
      );

  /// How wide the box is along its first side (between its first and
  /// second corner), and how tall along its last.
  double get width => (corners[1] - corners[0]).distance;
  double get height => (corners[3] - corners[0]).distance;

  /// Lines between its opposite sides at [columns] of the way across (from
  /// its first corner to its second) and [rows] of the way down (from its
  /// first corner to its last).
  List<(Offset, Offset)> linesAt({
    required List<double> columns,
    required List<double> rows,
  }) {
    final [a, b, c, d] = corners;
    Offset at(Offset from, Offset to, double t) => Offset.lerp(from, to, t)!;
    return [
      for (final t in columns) (at(a, b, t), at(d, c, t)),
      for (final t in rows) (at(a, d, t), at(b, c, t)),
    ];
  }
}

/// How to divide a [Divisible]: into [parts] (a line's parts, or a box's
/// columns) and, for a box, [rows]; or, [byLength], into parts [partMm]
/// long (a box's columns that wide) and rows [rowMm] tall, leaving the
/// remainder at the end.
typedef DivideOptions = ({
  int parts,
  int rows,
  bool byLength,
  double partMm,
  double rowMm,
});

/// How to repeat a selection (see [arrayOffsets]): a grid of [across] by
/// [down] copies, the selection included, going left instead of right if
/// [leftward] and up instead of down if [upward], [gapMm] apart.
typedef RepeatOptions = ({
  int across,
  int down,
  bool leftward,
  bool upward,
  double gapMm,
});

/// Dividing or repeating the selection, shown on the page while its
/// options change ([previewDivide], [previewRepeat]) until [finish]ed.
class SelectionAdditions {
  const new({
    required this.divisible,
    this.repeatedSize,
    required this.previewDivide,
    required this.previewRepeat,
    required this.finish,
  });

  /// What the selection can be divided as, if it can.
  final Divisible? divisible;

  /// How big the selection is that's repeated, on the page, if known (see
  /// [arrayMinGap]).
  final Size? repeatedSize;
  final ValueChanged<DivideOptions> previewDivide;
  final ValueChanged<RepeatOptions> previewRepeat;

  /// Keeps what's shown, or removes it if not [keep].
  final void Function({required bool keep}) finish;

  static const DivideOptions defaultDivide = (
    parts: 2,
    rows: 1,
    byLength: false,
    partMm: 10,
    rowMm: 10,
  );
  static const RepeatOptions defaultRepeat = (
    across: 2,
    down: 1,
    leftward: false,
    upward: false,
    gapMm: 0,
  );
}

/// The fewest and most copies across or down an array, the selection
/// included.
const arrayCountRange = (min: 1, max: 100);

/// The most copies an array has in all, so a preview stays quick.
const arrayMaxCopies = 400;

/// The most copies [arrayCountRange] allows along one side of an array
/// with [other] along the other side, keeping within [arrayMaxCopies].
int arrayMaxAlong(int other) => (arrayMaxCopies ~/ max(other, 1)).clamp(
  arrayCountRange.min,
  arrayCountRange.max,
);

/// The smallest gap between [across] by [down] copies of something [size]
/// big: they may overlap, but each is at least [minStep] further along.
double arrayMinGap(
  Size size, {
  required int across,
  required int down,
  required double minStep,
}) {
  final sides = [if (across > 1) size.width, if (down > 1) size.height];
  if (sides.isEmpty) return 0;
  return minStep - sides.reduce(min);
}

/// Where to put copies of a selection whose content is within [bounds] so
/// there are [across] by [down] of them, side by side, [gap] apart (going
/// left if [leftward], up if [upward]): the offset of each copy, row by row,
/// leaving out the selection itself.
List<Offset> arrayOffsets({
  required Rect bounds,
  required int across,
  required int down,
  bool leftward = false,
  bool upward = false,
  required double gap,
}) {
  final stepX = (bounds.width + gap) * (leftward ? -1 : 1);
  final stepY = (bounds.height + gap) * (upward ? -1 : 1);
  return [
    for (var row = 0; row < down; row++)
      for (var column = 0; column < across; column++)
        if (row != 0 || column != 0) Offset(stepX * column, stepY * row),
  ];
}

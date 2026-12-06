import 'dart:math';
import 'dart:ui';

import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/tools/select_lasso.dart';

/// Scribbling back and forth over strokes erases them, like in Samsung Notes
/// or OneNote (see [Stows.scribbleToErase]).
abstract final class ScribbleErase {
  /// A scribble turns back at least this many times along its main
  /// direction.
  static const minReversals = 4;

  /// Each stretch between two turns has to be at least this fraction of
  /// the scribble's length along its main direction, so loopy handwriting
  /// (e.g. "eeee") doesn't count...
  static const minLegFraction = 0.5;

  /// ...and at least this many stroke widths, so jitter doesn't count.
  static const minLegWidths = 2.0;

  /// A scribble can also zigzag across its main direction while moving
  /// along it (e.g. up and down across a word, moving along the word).
  /// Then each stretch has to be at least this fraction of the scribble's
  /// height across (it often gets smaller towards the end)...
  static const minCrossLegFraction = 0.4;

  /// ...and move along by at most this fraction of that height, so it's
  /// steep: handwriting like "www" or "eee" moves along more...
  static const maxDriftPerLeg = 0.4;

  /// ...and turn back at least this many times: a single "w" or "m" is
  /// steep too.
  static const minCrossReversals = 6;

  /// A stroke only partly under the scribble is still erased if at least
  /// this share of its length is under the scribble...
  static const minPartInside = 0.3;

  /// ...and the scribble crosses it at least this many times, so a line
  /// it only touches (e.g. an axis through a dot filled in by circling)
  /// stays.
  static const minCrossings = 2;

  /// The strokes of [strokes] that [scribble] erases, if it's a scribble
  /// (see [isScribble]), else none: those it mostly covers (as much as a
  /// lasso needs, see [SelectLasso.minPercentInside]), and those partly
  /// under it that it crosses back and forth (see [minPartInside]).
  static List<Stroke> erasedBy(Stroke scribble, Iterable<Stroke> strokes) {
    final points = scribble.pointVectors;
    if (!isScribble(points, scribble.options.size)) return const [];
    final area = Path()..addPolygon(_convexHull(points), true);
    final bounds = area.getBounds();
    bool erases(Stroke stroke) {
      final polygon = stroke.lowQualityPolygon;
      if (polygon.isEmpty) return false;
      if (!stroke.lowQualityPath.getBounds().overlaps(bounds)) return false;
      final inside = SelectLasso.polygonPercentInside(area, polygon);
      if (inside >= SelectLasso.minPercentInside) return true;
      final strokePoints = stroke.pointVectors;
      return _shareOfLengthInside(area, strokePoints) >= minPartInside &&
          _crossings(points, strokePoints) >= minCrossings;
    }

    return [
      for (final stroke in strokes)
        if (!identical(stroke, scribble) && erases(stroke)) stroke,
    ];
  }

  /// Whether [points], drawn [strokeSize] wide, go back and forth: at least
  /// [minReversals] times along their main direction in long stretches, or
  /// across it in steep ones (see [minCrossLegFraction]).
  static bool isScribble(List<Offset> points, double strokeSize) {
    if (points.length < 2 * minReversals) return false;
    final (along, across) = _alongAndAcross(points);
    double extent(List<double> values) =>
        values.reduce(max) - values.reduce(min);
    final length = extent(along), height = extent(across);
    final minWidth = strokeSize * minLegWidths;

    // Back and forth along the main direction.
    if (_reversals(along, max(length * minLegFraction, minWidth)) >=
        minReversals) {
      return true;
    }

    // Zigzagging across it while moving along, steeply.
    final reversals = _reversals(
      across,
      max(height * minCrossLegFraction, minWidth),
    );
    if (reversals < minCrossReversals) return false;
    final driftPerLeg = length / (reversals + 1);
    return driftPerLeg <= height * maxDriftPerLeg;
  }

  /// How often [values] turn back, ignoring wobbles shorter than [minLeg].
  static int _reversals(List<double> values, double minLeg) {
    if (!(minLeg > 0)) return 0;

    // Count the turns, ignoring wobbles shorter than a leg.
    var direction = 0; // 1 or -1 once moving
    var extreme = values.first;
    var reversals = 0;
    for (final position in values) {
      if (direction == 0) {
        if ((position - extreme).abs() >= minLeg) {
          direction = (position - extreme).sign.toInt();
          extreme = position;
        }
      } else if ((position - extreme) * direction > 0) {
        extreme = position;
      } else if ((extreme - position) * direction >= minLeg) {
        reversals++;
        direction = -direction;
        extreme = position;
      }
    }
    return reversals;
  }

  /// How far along their main direction (the one they spread out most in)
  /// each of [points] is, and how far across it.
  static (List<double>, List<double>) _alongAndAcross(List<Offset> points) {
    final mean =
        points.fold(Offset.zero, (sum, point) => sum + point) /
        points.length.toDouble();
    var xx = 0.0, yy = 0.0, xy = 0.0;
    for (final point in points) {
      final d = point - mean;
      xx += d.dx * d.dx;
      yy += d.dy * d.dy;
      xy += d.dx * d.dy;
    }
    final angle = atan2(2 * xy, xx - yy) / 2;
    final direction = Offset(cos(angle), sin(angle));
    return (
      [for (final point in points) _dot(point, direction)],
      [
        for (final point in points)
          _dot(point, Offset(-direction.dy, direction.dx)),
      ],
    );
  }

  static double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

  /// How much of the length of the line through [points] is inside [area]
  /// (0 to 1), by the middles of its pieces. Not by the points, which
  /// bunch up where the pen moved slowly (e.g. at the start of a line).
  static double _shareOfLengthInside(Path area, List<Offset> points) {
    var total = 0.0, inside = 0.0;
    for (var i = 1; i < points.length; i++) {
      final length = (points[i] - points[i - 1]).distance;
      total += length;
      if (area.contains((points[i] + points[i - 1]) / 2)) inside += length;
    }
    return total > 0 ? inside / total : 0;
  }

  /// How many times the lines through [a] and through [b] cross.
  static int _crossings(List<Offset> a, List<Offset> b) {
    double cross(Offset o, Offset p, Offset q) =>
        (p.dx - o.dx) * (q.dy - o.dy) - (p.dy - o.dy) * (q.dx - o.dx);
    var count = 0;
    for (var i = 1; i < a.length; i++) {
      final p1 = a[i - 1], p2 = a[i];
      final segment = Rect.fromPoints(p1, p2);
      for (var j = 1; j < b.length; j++) {
        final q1 = b[j - 1], q2 = b[j];
        if (!segment.overlaps(Rect.fromPoints(q1, q2).inflate(0.001))) {
          continue;
        }
        final d1 = cross(q1, q2, p1), d2 = cross(q1, q2, p2);
        final d3 = cross(p1, p2, q1), d4 = cross(p1, p2, q2);
        // Half-open, so a line through a point of the other counts once.
        if ((d1 > 0) != (d2 > 0) && (d3 > 0) != (d4 > 0)) count++;
      }
    }
    return count;
  }

  /// The convex hull of [points] (Andrew's monotone chain).
  static List<Offset> _convexHull(List<Offset> points) {
    final sorted = [...points]
      ..sort(
        (a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy),
      );
    double cross(Offset o, Offset a, Offset b) =>
        (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
    List<Offset> half(Iterable<Offset> points) {
      final hull = <Offset>[];
      for (final point in points) {
        while (hull.length >= 2 &&
            cross(hull[hull.length - 2], hull.last, point) <= 0) {
          hull.removeLast();
        }
        hull.add(point);
      }
      return hull..removeLast();
    }

    return [...half(sorted), ...half(sorted.reversed)];
  }
}

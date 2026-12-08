import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/stroke_shape.dart';

/// Recognises a hand-drawn stroke as a shape (see [recognize]) from its own
/// corners: any polygon, star, ellipse, line, connected lines and arrows.
///
/// Corners are found with the *ShortStraw* method (Wolin et al., 2008): the
/// stroke is resampled evenly, and a corner is where the points bunch up
/// (where a short "straw" across a few points is shortest), kept only where
/// the stroke turns sharply right there, so a curve has no corners.
abstract final class ShapeRecognizer {
  /// Points the stroke is resampled to, per length of its bounding box's
  /// diagonal.
  static const resamplePerDiagonal = 80;

  /// The most points a stroke is resampled to, however long it is.
  static const maxResampled = 400;

  /// A straw spans this many resampled points on each side.
  static const strawWindow = 6;

  /// A corner's straw is shorter than this share of the median straw.
  static const strawThreshold = 0.95;

  /// The ink between two corners is straight when the distance between
  /// them is at least this share of the ink's length.
  static const straightRatio = 0.95;

  /// A corner turns at least this much (radians) across its straw; a
  /// curve turns less there.
  static const minCornerTurn = 25 * pi / 180;

  /// A corner turns at least this share of what the line turns across
  /// twice as far: a corner turns all at once, a curve gradually.
  static const cornerConcentration = 0.75;

  /// An ellipse has no corner turning more than this (radians) more than
  /// the ellipse fitted to it turns there, e.g. a teardrop's point (a narrow
  /// ellipse's ends turn sharply, but so does the fitted one).
  static const maxEllipseCorner = 50 * pi / 180;

  /// A closed shape's stroke may start or end with a hook (the pen curling
  /// as it lands or lifts) up to this share of the diagonal long, turning
  /// more than [hookTurn] from the stroke after it; if the stroke as drawn
  /// isn't a closed shape, it's tried without.
  static const hookLength = 0.15;
  static const hookTurn = 45 * pi / 180;

  /// A closed stroke comes back closer than this share of the diagonal to
  /// where it started (its end may stop short or go on past it).
  static const closedGap = 0.25;

  /// A shape is kept only if the ink is, on average, closer to it than
  /// this share of the diagonal.
  static const maxFitError = 0.05;

  /// Corners closer than this share of the diagonal merge into one.
  static const mergeDistance = 0.05;

  /// A shape is at least this many stroke widths across.
  static const minSizeInStrokes = 4.0;

  /// The most corners a polygon has.
  static const maxCorners = 12;

  /// An arrow head's lines are at most this share of the shaft's length.
  static const headLength = 0.4;

  /// An arrow head's first line turns back from the shaft at least this
  /// much (radians).
  static const headTurn = 100 * pi / 180;

  /// Lines with at most this many pieces of an arrow head after the tip.
  static const maxHeadPieces = 3;

  // Tidying (see [recognize]'s `tidy`).

  /// Directions within this (radians) of a multiple of [angleStep] snap to
  /// it.
  static const angleSnap = 5 * pi / 180;
  static const angleStep = 15 * pi / 180;

  /// Corners of a polygon within this share of their mean distance from
  /// the middle count as equally far; ...
  static const regularRadius = 0.15;

  /// ... and steps between them within this (radians) as equal.
  static const regularAngle = 12 * pi / 180;

  /// A four-cornered shape whose corners are this close (radians) to right
  /// angles is a rectangle.
  static const rightAngle = 15 * pi / 180;

  /// A rectangle whose sides are at least this share of each other is a
  /// square.
  static const roundRatio = 0.88;

  /// An ellipse whose axes are at least this share of each other is a
  /// circle: hand-drawn circles come out squashed more than squares do.
  static const circleRatio = 0.7;

  /// A star's inner corners are at most this share of its outer corners'
  /// distance from the middle.
  static const starRatio = 0.75;

  /// The shape [points] (a stroke [strokeSize] wide) were drawn as, or null
  /// if they're not one. [tidy] snaps it into its neat form: angles to
  /// steps of [angleStep], nearly regular polygons regular, nearly square
  /// rectangles square and nearly round ellipses circles.
  static StrokeShape? recognize(
    List<Offset> points, {
    required double strokeSize,
    bool tidy = true,
  }) {
    if (points.length < 3) return null;
    final bounds = _bounds(points);
    final diagonal = bounds.size.longestSide == 0
        ? 0.0
        : sqrt(bounds.width * bounds.width + bounds.height * bounds.height);
    if (diagonal < minSizeInStrokes * strokeSize) return null;
    final spacing = max(
      diagonal / resamplePerDiagonal,
      _length(points) / maxResampled,
    );

    // A closed shape as drawn, or without hooks at the ends; failing that,
    // an open one.
    List<Offset> unhooked() => _withoutHook(
      _withoutHook(points, diagonal).reversed.toList(),
      diagonal,
    ).reversed.toList();
    return _closedShape(points, spacing, diagonal, tidy) ??
        _closedShape(unhooked(), spacing, diagonal, tidy) ??
        _open(points, spacing, diagonal, tidy);
  }

  /// [points] without a hook at their start (see [hookLength]).
  static List<Offset> _withoutHook(List<Offset> points, double diagonal) {
    final reach = hookLength * diagonal;
    // The point [length] along from [from], or the last.
    int along(int from, double length) {
      var i = from;
      while (i < points.length - 1 && length > 0) {
        length -= (points[i + 1] - points[i]).distance;
        i++;
      }
      return i;
    }

    var cut = 0;
    var cutTurn = hookTurn;
    final last = along(0, reach);
    for (var i = 1; i < last; i++) {
      final turn = _turn(points.first, points[i], points[along(i, reach)]);
      if (turn.abs() > cutTurn) {
        cut = i;
        cutTurn = turn.abs();
      }
    }
    return points.sublist(cut);
  }

  /// The closed shape [points] were drawn as, if they come back near their
  /// start after the far side (stopping short or going on past it).
  static StrokeShape? _closedShape(
    List<Offset> points,
    double spacing,
    double diagonal,
    bool tidy,
  ) {
    if (points.length < 3) return null;
    var far = 0;
    for (var i = 1; i < points.length; i++) {
      if ((points[i] - points.first).distance >
          (points[far] - points.first).distance) {
        far = i;
      }
    }
    var back = points.length - 1;
    for (var i = far; i < points.length; i++) {
      if ((points[i] - points.first).distance <
          (points[back] - points.first).distance) {
        back = i;
      }
    }
    if ((points[back] - points.first).distance >= closedGap * diagonal) {
      return null;
    }
    return _closed(points, back, spacing, diagonal, tidy);
  }

  // Closed shapes.

  /// The closed shape [points] were drawn as, cut off at [end] where they
  /// came back to the start.
  static StrokeShape? _closed(
    List<Offset> points,
    int end,
    double spacing,
    double diagonal,
    bool tidy,
  ) {
    final loop = _resample([...points.take(end + 1), points.first], spacing)
      ..removeLast();
    if (loop.length < 4 * strawWindow) return null;

    final corners = _corners(loop, diagonal, closed: true);
    final fitted = _fitEllipse(loop);
    final ellipse = fitted != null && !_pointed(loop, corners, fitted.$1)
        ? fitted
        : null;
    final ellipseError = ellipse == null ? double.infinity : ellipse.$2;
    final polygon = [for (final i in corners) loop[i]];
    final polygonError = polygon.length >= 3 && polygon.length <= maxCorners
        ? _polylineError(loop, polygon, closed: true)
        : double.infinity;

    final maxError = maxFitError * diagonal;
    if (polygonError <= maxError && polygonError <= ellipseError) {
      return tidy ? _tidyPolygon(polygon) : PathShape.polygon(polygon);
    }
    if (ellipseError <= maxError) {
      return tidy ? _tidyEllipse(ellipse!.$1) : ellipse!.$1;
    }
    return null;
  }

  /// Whether one of [corners] of [loop] turns sharper than [ellipse] does
  /// there, by more than [maxEllipseCorner].
  static bool _pointed(
    List<Offset> loop,
    List<int> corners,
    EllipseShape ellipse,
  ) {
    final (a, b) = (ellipse.u.distance, ellipse.v.distance);
    // The point on the ellipse in the direction of [point] from its middle.
    Offset onEllipse(Offset point) {
      final d = point - ellipse.center;
      final t = atan2(
        _dot(d, ellipse.v) / (b * b),
        _dot(d, ellipse.u) / (a * a),
      );
      return ellipse.center + ellipse.u * cos(t) + ellipse.v * sin(t);
    }

    for (final i in corners) {
      final before = loop[(i - strawWindow) % loop.length];
      final after = loop[(i + strawWindow) % loop.length];
      final drawn = _turn(before, loop[i], after).abs();
      final fitted = _turn(
        onEllipse(before),
        onEllipse(loop[i]),
        onEllipse(after),
      ).abs();
      if (drawn - fitted > maxEllipseCorner) return true;
    }
    return false;
  }

  /// The ellipse closest to [loop] and how far [loop] is from it on
  /// average, or null if [loop] encloses nothing.
  static (EllipseShape, double)? _fitEllipse(List<Offset> loop) {
    final center = _centroid(loop);
    if (center == null) return null;
    // The axes point along the spread of the points.
    var xx = 0.0, xy = 0.0, yy = 0.0;
    for (final point in loop) {
      final d = point - center;
      xx += d.dx * d.dx;
      xy += d.dx * d.dy;
      yy += d.dy * d.dy;
    }
    final angle = atan2(2 * xy, xx - yy) / 2;
    final (cosA, sinA) = (cos(angle), sin(angle));
    // The radii from a least-squares fit of x²/a² + y²/b² = 1.
    var x4 = 0.0, x2y2 = 0.0, y4 = 0.0, x2 = 0.0, y2 = 0.0;
    for (final point in loop) {
      final d = point - center;
      final x = d.dx * cosA + d.dy * sinA, y = -d.dx * sinA + d.dy * cosA;
      x4 += x * x * x * x;
      x2y2 += x * x * y * y;
      y4 += y * y * y * y;
      x2 += x * x;
      y2 += y * y;
    }
    final determinant = x4 * y4 - x2y2 * x2y2;
    if (determinant == 0) return null;
    final inverseA2 = (x2 * y4 - y2 * x2y2) / determinant;
    final inverseB2 = (y2 * x4 - x2 * x2y2) / determinant;
    if (inverseA2 <= 0 || inverseB2 <= 0) return null;
    final a = 1 / sqrt(inverseA2), b = 1 / sqrt(inverseB2);
    final ellipse = EllipseShape(
      center: center,
      u: Offset.fromDirection(angle, a),
      v: Offset.fromDirection(angle + pi / 2, b),
    );

    // How far along the line from the middle each point is from it.
    var error = 0.0;
    for (final point in loop) {
      final d = point - center;
      final x = d.dx * cosA + d.dy * sinA, y = -d.dx * sinA + d.dy * cosA;
      final r = sqrt(x * x / (a * a) + y * y / (b * b));
      error += r == 0 ? max(a, b) : (1 - 1 / r).abs() * d.distance;
    }
    return (ellipse, error / loop.length);
  }

  /// [ellipse] as a circle as big on average if its axes are at least
  /// [circleRatio] of each other (a circle drawn a bit squashed is meant as
  /// one), or else with its axes at a neat angle.
  static StrokeShape _tidyEllipse(EllipseShape ellipse) {
    final a = ellipse.u.distance, b = ellipse.v.distance;
    if (min(a, b) >= circleRatio * max(a, b)) {
      final r = (a + b) / 2;
      return EllipseShape(
        center: ellipse.center,
        u: Offset(r, 0),
        v: Offset(0, r),
      );
    }
    final angle = _snapAngle(ellipse.u.direction);
    return EllipseShape(
      center: ellipse.center,
      u: Offset.fromDirection(angle, a),
      v: Offset.fromDirection(angle + pi / 2, b),
    );
  }

  static PathShape _tidyPolygon(List<Offset> corners) {
    if (_rectangle(corners) case final rectangle?) return rectangle;
    if (_regular(corners) case final regular?) return regular;
    if (_star(corners) case final star?) return star;
    return PathShape.polygon(corners);
  }

  /// [corners] as a rectangle, if they have about right angles.
  static PathShape? _rectangle(List<Offset> corners) {
    if (corners.length != 4) return null;
    for (var i = 0; i < 4; i++) {
      final turn = _turn(
        corners[(i + 3) % 4],
        corners[i],
        corners[(i + 1) % 4],
      );
      if ((turn.abs() - pi / 2).abs() > rightAngle) return null;
    }
    // The sides' mean direction, a quarter turn counting as none.
    var sum = Offset.zero;
    for (var i = 0; i < 4; i++) {
      final side = corners[(i + 1) % 4] - corners[i];
      sum += Offset.fromDirection(4 * side.direction);
    }
    final angle = _snapAngle(sum.direction / 4);
    final along = Offset.fromDirection(angle),
        across = Offset.fromDirection(angle + pi / 2);
    final center = corners.reduce((a, b) => a + b) / 4;
    double extent(Offset axis) {
      final projections = [
        for (final corner in corners) _dot(corner - center, axis),
      ]..sort();
      // The mean of the two on each side.
      return (projections[2] +
              projections[3] -
              projections[0] -
              projections[1]) /
          4;
    }

    var width = extent(along), height = extent(across);
    if (min(width, height) >= roundRatio * max(width, height)) {
      width = height = (width + height) / 2;
    }
    // In the order they were drawn: the same way round.
    final clockwise = _signedArea(corners) > 0;
    return PathShape.polygon([
      for (final (x, y) in [(-1, -1), (1, -1), (1, 1), (-1, 1)])
        center + along * (x * width) + across * ((clockwise ? y : -y) * height),
    ]);
  }

  /// [corners] as a regular polygon (or a regular star drawn in one go,
  /// e.g. a pentagram), if they're about evenly spread around their middle.
  static PathShape? _regular(List<Offset> corners) {
    final n = corners.length;
    final center = corners.reduce((a, b) => a + b) / n.toDouble();
    final radii = [for (final corner in corners) (corner - center).distance];
    final radius = radii.reduce((a, b) => a + b) / n;
    if (radius == 0) return null;
    if (radii.any((r) => (r - radius).abs() > regularRadius * radius)) {
      return null;
    }
    final steps = [
      for (var i = 0; i < n; i++)
        _wrap(
          (corners[(i + 1) % n] - center).direction -
              (corners[i] - center).direction,
        ),
    ];
    final step = steps.reduce((a, b) => a + b) / n;
    // Each step is a whole number of n-ths of a turn.
    final turns = (step * n / (2 * pi)).round();
    if (turns == 0) return null;
    final exact = 2 * pi * turns / n;
    if (steps.any((s) => (s - exact).abs() > regularAngle)) return null;
    final start = _snapAngle((corners.first - center).direction);
    return PathShape.polygon([
      for (var i = 0; i < n; i++)
        center + Offset.fromDirection(start + i * exact, radius),
    ]);
  }

  /// [corners] as a regular star, if they alternate between far from and
  /// close to their middle, evenly spread around it.
  static PathShape? _star(List<Offset> corners) {
    final n = corners.length;
    if (n.isOdd || n < 6) return null;
    final center = corners.reduce((a, b) => a + b) / n.toDouble();
    final radii = [for (final corner in corners) (corner - center).distance];
    double mean(int parity) {
      var sum = 0.0;
      for (var i = parity; i < n; i += 2) sum += radii[i];
      return sum / (n / 2);
    }

    var outerParity = 0;
    if (mean(1) > mean(0)) outerParity = 1;
    final outer = mean(outerParity), inner = mean(1 - outerParity);
    if (outer == 0 || inner > starRatio * outer) return null;
    for (var i = 0; i < n; i++) {
      final r = i % 2 == outerParity ? outer : inner;
      if ((radii[i] - r).abs() > regularRadius * outer) return null;
    }
    final steps = [
      for (var i = 0; i < n; i++)
        _wrap(
          (corners[(i + 1) % n] - center).direction -
              (corners[i] - center).direction,
        ),
    ];
    final direction = steps.reduce((a, b) => a + b).sign;
    final exact = direction * 2 * pi / n;
    if (steps.any((s) => (s - exact).abs() > regularAngle)) return null;
    final first = corners[outerParity];
    final start = _snapAngle((first - center).direction) - outerParity * exact;
    return PathShape.polygon([
      for (var i = 0; i < n; i++)
        center +
            Offset.fromDirection(
              start + i * exact,
              i % 2 == outerParity ? outer : inner,
            ),
    ]);
  }

  // Open shapes.

  static PathShape? _open(
    List<Offset> points,
    double spacing,
    double diagonal,
    bool tidy,
  ) {
    final line = _resample(points, spacing);
    if (line.length < 2 * strawWindow + 2) return null;
    var corners = _corners(line, diagonal, closed: false);

    // Arrow heads: a few short lines at an end, turning back.
    final (endHead, withoutEnd) = _head(line, corners);
    final (startHead, withoutStart) = _head(line.reversed.toList(), [
      for (final i in withoutEnd.reversed) line.length - 1 - i,
    ]);
    corners = [for (final i in withoutStart.reversed) line.length - 1 - i];
    if (corners.length > maxCorners) return null;

    final shaft = line.sublist(corners.first, corners.last + 1);
    var anchors = [for (final i in corners) line[i]];
    if (_polylineError(shaft, anchors, closed: false) >
        maxFitError * diagonal) {
      return null;
    }
    if (tidy) anchors = _snapLines(anchors);
    return PathShape(
      [for (final anchor in anchors) ShapeAnchor(anchor)],
      startHead: startHead,
      endHead: endHead,
    );
  }

  /// Whether [line] ends in an arrow head, and [corners] without it.
  static (bool, List<int>) _head(List<Offset> line, List<int> corners) {
    if (corners.length < 3) return (false, corners);
    double piece(int i) => (line[corners[i + 1]] - line[corners[i]]).distance;
    final longest = [for (var i = 0; i < corners.length - 1; i++) piece(i)]
        .reduce(max);
    // The tip: the end of the last long line.
    var tip = corners.length - 2;
    while (tip > 0 && piece(tip) <= headLength * longest) {
      tip--;
    }
    tip++;
    final pieces = corners.length - 1 - tip;
    if (tip < 1 || pieces < 1 || pieces > maxHeadPieces) {
      return (false, corners);
    }
    final turn = _turn(
      line[corners[tip - 1]],
      line[corners[tip]],
      line[corners[tip + 1]],
    );
    if (turn.abs() < headTurn) return (false, corners);
    final reach = headLength * longest;
    for (var i = tip + 1; i < corners.length; i++) {
      if ((line[corners[i]] - line[corners[tip]]).distance > reach) {
        return (false, corners);
      }
    }
    return (true, corners.sublist(0, tip + 1));
  }

  /// [anchors] with each line's direction snapped (see [_snapAngle]),
  /// keeping its length.
  static List<Offset> _snapLines(List<Offset> anchors) {
    final snapped = [anchors.first];
    for (var i = 1; i < anchors.length; i++) {
      final line = anchors[i] - anchors[i - 1];
      snapped.add(
        snapped.last +
            Offset.fromDirection(_snapAngle(line.direction), line.distance),
      );
    }
    return snapped;
  }

  // Corners (ShortStraw).

  /// The indices of [points]' corners, in order; an open line's ends are
  /// always corners.
  static List<int> _corners(
    List<Offset> points,
    double diagonal, {
    required bool closed,
  }) {
    final n = points.length;
    // Going round a closed line, stopping at an open one's ends.
    int index(int i) => closed ? i % n : i.clamp(0, n - 1);
    Offset at(int i) => points[index(i)];
    const w = strawWindow;
    final straws = [
      for (var i = 0; i < n; i++)
        if (closed || (i >= w && i < n - w))
          (at(i + w) - at(i - w)).distance
        else
          double.infinity,
    ];
    final finite = [...straws.where((s) => s.isFinite)]..sort();
    if (finite.isEmpty) return closed ? [] : [0, n - 1];
    final threshold = finite[finite.length ~/ 2] * strawThreshold;

    // The shortest straw of each run below the threshold.
    final corners = <int>[];
    // A closed line's runs are found starting outside one.
    final start = closed
        ? straws.indexWhere((s) => s >= threshold).clamp(0, n - 1)
        : 0;
    int? best;
    for (var k = 0; k <= n; k++) {
      final i = (start + k) % n;
      final inRun = k < n && straws[i] < threshold;
      if (inRun) {
        if (best == null || straws[i] < straws[best]) best = i;
      } else if (best != null) {
        corners.add(best);
        best = null;
      }
    }
    corners.sort();

    // Close ones are one corner (e.g. one cut off).
    final groups = <List<int>>[];
    for (final i in corners) {
      if (groups.isNotEmpty &&
          (points[i] - points[groups.last.last]).distance <
              mergeDistance * diagonal) {
        groups.last.add(i);
      } else {
        groups.add([i]);
      }
    }
    if (closed &&
        groups.length > 1 &&
        (points[groups.first.first] - points[groups.last.last]).distance <
            mergeDistance * diagonal) {
      // Round the end: its indices go on past the last point.
      groups.first.insertAll(0, groups.removeLast().map((i) => i - n));
    }

    // Only where the line turns sharply, all at once.
    corners
      ..clear()
      ..addAll([
        for (final group in groups)
          if (_sharpCorner(at, group) case final corner?) index(corner),
      ])
      ..sort();
    if (!closed) {
      corners
        ..remove(0)
        ..remove(n - 1)
        ..insert(0, 0)
        ..add(n - 1);
    }

    // Close corners merge.
    final merged = <int>[];
    for (final i in corners) {
      if (merged.isNotEmpty &&
          (points[i] - points[merged.last]).distance <
              mergeDistance * diagonal) {
        // An open line keeps its ends.
        if (!closed && i == n - 1) merged.last = i;
        continue;
      }
      merged.add(i);
    }
    if (closed &&
        merged.length > 1 &&
        (points[merged.first] - points[merged.last]).distance <
            mergeDistance * diagonal) {
      merged.removeLast();
    }

    // Corners between straight lines that go on straight are none.
    var changed = true;
    while (changed && merged.length > (closed ? 3 : 2)) {
      changed = false;
      final count = merged.length;
      for (var k = closed ? 0 : 1; k < (closed ? count : count - 1); k++) {
        final previous = merged[(k - 1) % count],
            next = merged[(k + 1) % count];
        if (_isStraight(points, previous, next, closed: closed)) {
          merged.removeAt(k);
          changed = true;
          break;
        }
      }
    }
    return merged;
  }

  /// The corner of [group] (indices in order, of the line read with [at]):
  /// near them, where the line turns most, if it turns sharply there, all
  /// at once (see [minCornerTurn], [cornerConcentration]).
  static int? _sharpCorner(Offset Function(int) at, List<int> group) {
    const w = strawWindow;
    double turn(int i, int reach) =>
        _turn(at(i - reach), at(i), at(i + reach)).abs();
    var corner = group.first;
    for (var i = group.first - w; i <= group.last + w; i++) {
      if (turn(i, w) > turn(corner, w)) corner = i;
    }
    final sharp =
        turn(corner, w) >= minCornerTurn &&
        turn(corner, w) >= cornerConcentration * turn(corner, 2 * w);
    return sharp ? corner : null;
  }

  /// Whether [points] from [from] to [to] (going round, if [closed]) are
  /// about a straight line.
  static bool _isStraight(
    List<Offset> points,
    int from,
    int to, {
    required bool closed,
  }) {
    final n = points.length;
    var length = 0.0;
    for (var i = from; i != to; i = (i + 1) % n) {
      length += (points[(i + 1) % n] - points[i]).distance;
    }
    if (length == 0) return true;
    return (points[to] - points[from]).distance >= straightRatio * length;
  }

  // Geometry.

  /// [points] [spacing] apart along their line, from its start to its end.
  static List<Offset> _resample(List<Offset> points, double spacing) {
    final result = [points.first];
    var previous = points.first;
    var left = spacing;
    for (var i = 1; i < points.length; i++) {
      final next = points[i];
      var distance = (next - previous).distance;
      while (distance >= left && distance > 0) {
        previous = Offset.lerp(previous, next, left / distance)!;
        result.add(previous);
        distance -= left;
        left = spacing;
      }
      left -= distance;
      previous = next;
    }
    if ((result.last - points.last).distance > spacing / 2) {
      result.add(points.last);
    }
    return result;
  }

  /// How far [points] are, on average, from the lines through [anchors].
  static double _polylineError(
    List<Offset> points,
    List<Offset> anchors, {
    required bool closed,
  }) {
    final count = closed ? anchors.length : anchors.length - 1;
    var error = 0.0;
    for (final point in points) {
      var nearest = double.infinity;
      for (var i = 0; i < count; i++) {
        nearest = min(
          nearest,
          _distanceToSegment(
            point,
            anchors[i],
            anchors[(i + 1) % anchors.length],
          ),
        );
      }
      error += nearest;
    }
    return error / points.length;
  }

  static double _distanceToSegment(Offset point, Offset a, Offset b) {
    final ab = b - a;
    final lengthSquared = _dot(ab, ab);
    if (lengthSquared == 0) return (point - a).distance;
    final t = (_dot(point - a, ab) / lengthSquared).clamp(0.0, 1.0);
    return (point - (a + ab * t)).distance;
  }

  /// How far (radians, signed) the line from [a] through [b] turns there
  /// to go to [c]: 0 straight on, ±π straight back.
  static double _turn(Offset a, Offset b, Offset c) {
    final first = b - a, second = c - b;
    if (first == .zero || second == .zero) return 0;
    return _wrap(second.direction - first.direction);
  }

  /// [angle] between -π and π.
  static double _wrap(double angle) => atan2(sin(angle), cos(angle));

  /// [angle] snapped to a multiple of [angleStep] if it's within
  /// [angleSnap] of one.
  static double _snapAngle(double angle) {
    final snapped = (angle / angleStep).round() * angleStep;
    return (angle - snapped).abs() <= angleSnap ? snapped : angle;
  }

  static double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

  static double _length(List<Offset> points) {
    var length = 0.0;
    for (var i = 1; i < points.length; i++) {
      length += (points[i] - points[i - 1]).distance;
    }
    return length;
  }

  static Rect _bounds(List<Offset> points) {
    var left = points.first.dx, right = left;
    var top = points.first.dy, bottom = top;
    for (final point in points) {
      left = min(left, point.dx);
      right = max(right, point.dx);
      top = min(top, point.dy);
      bottom = max(bottom, point.dy);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// Twice the area inside [polygon], positive going clockwise on screen.
  static double _signedArea(List<Offset> polygon) {
    var area = 0.0;
    for (var i = 0; i < polygon.length; i++) {
      final a = polygon[i], b = polygon[(i + 1) % polygon.length];
      area += a.dx * b.dy - b.dx * a.dy;
    }
    return area;
  }

  /// The middle of the area inside [loop], or null if it has none.
  static Offset? _centroid(List<Offset> loop) {
    var area = 0.0, x = 0.0, y = 0.0;
    for (var i = 0; i < loop.length; i++) {
      final a = loop[i], b = loop[(i + 1) % loop.length];
      final cross = a.dx * b.dy - b.dx * a.dy;
      area += cross;
      x += (a.dx + b.dx) * cross;
      y += (a.dy + b.dy) * cross;
    }
    if (area.abs() < 1e-9) return null;
    return Offset(x, y) / (3 * area);
  }
}

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:saber/data/extensions/color_extensions.dart';
import 'package:sbn/canvas_background_pattern.dart';

class CanvasBackgroundPainter extends CustomPainter {
  const new({
    required this.invert,
    required this.backgroundColor,
    this.backgroundPattern = .none,
    required this.lineHeight,
    required this.lineThickness,
    this.patternLayout = .none,
    this.primaryColor = Colors.blue,
    this.secondaryColor = Colors.red,
    this.preview = false,
  });

  final bool invert;
  final Color backgroundColor;

  /// The pattern to use for the background. See [CanvasBackgroundPatterns].
  final CanvasBackgroundPattern backgroundPattern;

  /// The height between each line in the background pattern
  final int lineHeight;
  final int lineThickness;

  /// Exactly where the pattern goes (see [PatternLayout]).
  final PatternLayout patternLayout;
  final Color primaryColor, secondaryColor;

  /// Whether to draw the background pattern in a preview mode (more opaque).
  final bool preview;

  @override
  void paint(Canvas canvas, Size size) {
    final canvasRect = Offset.zero & size;
    final paint = Paint();

    paint.color = backgroundColor.withInversion(invert);
    canvas.drawRect(canvasRect, paint);

    if (backgroundPattern.requiresClipping) {
      canvas.save();
      canvas.clipRect(canvasRect);
    }

    for (final element in getPatternElements(
      pattern: backgroundPattern,
      size: size,
      lineHeight: lineHeight,
      layout: patternLayout,
    )) {
      if (element.secondaryColor) {
        paint.color = secondaryColor.withValues(alpha: preview ? 0.5 : 0.2);
      } else {
        paint.color = primaryColor.withValues(alpha: preview ? 0.5 : 0.2);
      }

      paint.strokeWidth =
          (element.isMajor
              ? lineThickness * PatternElement.majorWidthFactor
              : lineThickness.toDouble()) *
          patternLayout.printMagnify;
      if (element.isLine) {
        canvas.drawLine(element.start, element.end, paint);
      } else {
        canvas.drawCircle(element.start, paint.strokeWidth * 4 / 3, paint);
      }
    }

    if (backgroundPattern.requiresClipping) {
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(CanvasBackgroundPainter oldDelegate) =>
      kDebugMode ||
      oldDelegate.invert != invert ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.backgroundPattern != backgroundPattern ||
      oldDelegate.lineHeight != lineHeight ||
      oldDelegate.patternLayout != patternLayout ||
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.secondaryColor != secondaryColor;

  /// The lines and dots of [pattern] on a page of [size], [lineHeight]
  /// apart, laid out by [layout]: lined, college, grid and dot patterns
  /// start where it says and stay inside its padding; the others use its
  /// spacing and stay inside its padding sideways.
  static Iterable<PatternElement> getPatternElements({
    required CanvasBackgroundPattern pattern,
    required Size size,
    required int lineHeight,
    PatternLayout layout = .none,
  }) sync* {
    var spacing = layout.spacingFor(lineHeight);
    if (!(spacing > 0)) return;
    // Inside the padding, and clear of what a printer leaves out.
    final margins = layout.printMargins;
    var area = Rect.fromLTRB(
      max(layout.padding.width, margins.left),
      max(layout.padding.height, margins.top),
      size.width - max(layout.padding.width, margins.right),
      size.height - max(layout.padding.height, margins.bottom),
    );
    if (area.isEmpty) return;
    var fromTopLeft = layout.startFor(spacing);
    // Bigger about the page's middle, for a printer that shrinks it.
    final magnify = layout.printMagnify;
    if (magnify != 1) {
      final middle = size.center(Offset.zero);
      area = Rect.fromPoints(
        middle + (area.topLeft - middle) * magnify,
        middle + (area.bottomRight - middle) * magnify,
      );
      spacing *= magnify;
      fromTopLeft *= magnify;
    }
    final start = area.topLeft + fromTopLeft;

    /// Positions from [from] to [to] (inclusive if [inclusive]), [spacing]
    /// apart, counted from [from] so they don't drift.
    Iterable<double> steps(
      double from,
      double to, {
      bool inclusive = false,
    }) sync* {
      for (var i = 0; ; i++) {
        final at = from + i * spacing;
        if (inclusive ? at > to : at >= to) return;
        yield at;
      }
    }

    /// The first position at or after [min] that's [spacing] apart from
    /// [at], so a column [at] lines up with the rest.
    double alignedFrom(double at, double min) => min + (at - min) % spacing;

    switch (pattern) {
      case .none:
        return;
      case .collegeLtr:
      case .collegeRtl:
      case .lined:
        // horizontal lines
        for (final y in steps(start.dy, area.bottom)) {
          yield PatternElement(
            Offset(area.left, y),
            Offset(area.right, y),
            isLine: true,
          );
        }

        // vertical line
        if (pattern == .collegeLtr) {
          yield PatternElement(
            Offset(area.left + spacing * 2, area.top),
            Offset(area.left + spacing * 2, area.bottom),
            isLine: true,
            secondaryColor: true,
          );
        } else if (pattern == .collegeRtl) {
          yield PatternElement(
            Offset(area.right - spacing * 2, area.top),
            Offset(area.right - spacing * 2, area.bottom),
            isLine: true,
            secondaryColor: true,
          );
        }
      case .grid:
        for (final y in steps(start.dy, area.bottom)) {
          yield PatternElement(
            Offset(area.left, y),
            Offset(area.right, y),
            isLine: true,
          );
        }
        for (final x in steps(alignedFrom(start.dx, area.left), area.right)) {
          yield PatternElement(
            Offset(x, start.dy),
            Offset(x, area.bottom),
            isLine: true,
          );
        }
      case .dots:
        for (final y in steps(start.dy, area.bottom, inclusive: true)) {
          for (final x in steps(
            alignedFrom(start.dx, area.left),
            area.right,
            inclusive: true,
          )) {
            yield PatternElement(Offset(x, y), Offset(x, y), isLine: false);
          }
        }
      case .staffs:
      case .tablature:
        final staffSpaces = pattern == .staffs ? 4 : 5;
        final staffHeight = spacing * staffSpaces;
        final staffSpacing = spacing * 3;
        final left = area.left + spacing, right = area.right - spacing;

        for (
          double topOfStaff = area.top + staffSpacing - spacing;
          topOfStaff + staffHeight < area.bottom;
          topOfStaff += staffHeight + staffSpacing
        ) {
          // horizontal lines
          for (int line = 0; line < staffSpaces + 1; line++) {
            yield PatternElement(
              Offset(left, topOfStaff + spacing * line),
              Offset(right, topOfStaff + spacing * line),
              isLine: true,
            );
          }

          // vertical lines on either side
          yield PatternElement(
            Offset(left, topOfStaff),
            Offset(left, topOfStaff + staffHeight),
            isLine: true,
          );
          yield PatternElement(
            Offset(right, topOfStaff),
            Offset(right, topOfStaff + staffHeight),
            isLine: true,
          );
        }
      case .cornell:
        final left = area.left + spacing, right = area.right - spacing;
        final middle = (area.left + area.right) / 2;
        // half-width line for name field
        yield PatternElement(
          Offset(left, area.top + spacing * 2),
          Offset(middle - spacing / 2, area.top + spacing * 2),
          isLine: true,
        );
        // half-width line for date field
        yield PatternElement(
          Offset(middle + spacing / 2, area.top + spacing * 2),
          Offset(right, area.top + spacing * 2),
          isLine: true,
        );
        // full-width line for title field
        yield PatternElement(
          Offset(left, area.top + spacing * 3),
          Offset(right, area.top + spacing * 3),
          isLine: true,
        );

        // lines for main notes
        final cues = area.left + area.width * 0.35; // 35% for the cues
        final bottom = area.top + area.height * 0.7; // 30% for the summary
        for (final y in steps(area.top + spacing * 5, bottom)) {
          yield PatternElement(Offset(cues, y), Offset(right, y), isLine: true);
        }
      case .log:
        yield* _logElements(area, layout, spacing: spacing, start: start);
    }
  }

  /// [CanvasBackgroundPattern.log] paper in [area]: logarithmic axes (see
  /// [PatternLayout.logAxes]) with lines at 1 to 9 of each decade, the
  /// decades [PatternElement.isMajor], counted from the left and from the
  /// bottom (or the other side, see [PatternLayout.reverseX]); linear axes [spacing] apart from [start], like a grid.
  static Iterable<PatternElement> _logElements(
    Rect area,
    PatternLayout layout, {
    required double spacing,
    required Offset start,
  }) sync* {
    final axes = layout.logAxes;
    final decadeX = area.width / layout.decades;
    final decadeY = switch (axes) {
      .y => area.height / layout.decades,
      _ => switch (layout.decadesUp) {
        final decades? => area.height / decades,
        null => decadeX,
      },
    };

    /// Positions from 0 up to [length], at log10(1..9) of each [decade],
    /// and whether each is a decade.
    Iterable<(double, bool)> logSteps(double length, double decade) sync* {
      for (var d = 0; ; d++) {
        for (var k = 1; k <= 9; k++) {
          final at = (d + log(k) / ln10) * decade;
          // A little slack, so the last decade's edge isn't lost to rounding.
          if (at > length + _edgeSlack) return;
          yield (min(at, length), k == 1);
        }
      }
    }

    /// Positions [spacing] apart from [from] to [to], counted from [from].
    Iterable<(double, bool)> linearSteps(double from, double to) sync* {
      for (var i = 0; from + i * spacing <= to; i++) {
        yield (from + i * spacing, false);
      }
    }

    final columns = axes.logX
        ? [
            for (final (x, major) in logSteps(area.width, decadeX))
              (layout.reverseX ? area.right - x : area.left + x, major),
          ]
        : [...linearSteps(area.left + start.dx % spacing, area.right)];
    final rows = axes.logY
        ? [
            for (final (y, major) in logSteps(area.height, decadeY))
              (layout.reverseY ? area.top + y : area.bottom - y, major),
          ]
        : [...linearSteps(area.top + start.dy % spacing, area.bottom)];

    for (final (x, major) in columns) {
      yield PatternElement(
        Offset(x, area.top),
        Offset(x, area.bottom),
        isMajor: major,
      );
    }
    for (final (y, major) in rows) {
      yield PatternElement(
        Offset(area.left, y),
        Offset(area.right, y),
        isMajor: major,
      );
    }
  }

  /// How far past the edge a log line may land and still be drawn on it.
  static const _edgeSlack = 1e-6;
}

class PatternElement {
  final Offset start, end;

  /// Whether this is a line or a dot
  final bool isLine;

  /// Whether this should use a secondary color
  final bool secondaryColor;

  /// Whether this is a main line (e.g. a decade on log paper), drawn
  /// [majorWidthFactor] times as thick.
  final bool isMajor;

  static const majorWidthFactor = 2.0;

  const new(
    this.start,
    this.end, {
    this.isLine = true,
    this.secondaryColor = false,
    this.isMajor = false,
  });
}

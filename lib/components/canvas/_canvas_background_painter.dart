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

    paint.strokeWidth = lineThickness.toDouble();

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
    final spacing = layout.spacingFor(lineHeight);
    if (!(spacing > 0)) return;
    final area = Rect.fromLTRB(
      layout.padding.width,
      layout.padding.height,
      size.width - layout.padding.width,
      size.height - layout.padding.height,
    );
    if (area.isEmpty) return;
    final start = area.topLeft + layout.startFor(spacing);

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
    }
  }
}

class PatternElement {
  final Offset start, end;

  /// Whether this is a line or a dot
  final bool isLine;

  /// Whether this should use a secondary color
  final bool secondaryColor;

  const new(
    this.start,
    this.end, {
    this.isLine = true,
    this.secondaryColor = false,
  });
}

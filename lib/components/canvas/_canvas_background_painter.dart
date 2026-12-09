import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/editor/page.dart';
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
    this.pixelsPerUnit,
    this.onScreen,
    super.repaint,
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

  /// The orange of printed millimetre paper, and how opaque its lines are.
  static const millimetreColor = Color(0xFFE8782A);
  static const millimetreOpacity = 0.6;

  /// How much thinner than the line thickness millimetre paper's medium
  /// lines are, since it has ten times as many lines as a grid.
  static const millimetreThinning = 3.0;

  /// Whether to draw the background pattern in a preview mode (more opaque).
  final bool preview;

  /// How many device pixels a page unit is drawn as on screen, or null to
  /// draw the pattern exactly (e.g. exports). On screen, lines thinner than
  /// a pixel are drawn a pixel wide and paler instead (so they don't come
  /// and go between pixels), and millimetre paper's finer lines fade out
  /// as they get too close together (see [fadeFromPixels]).
  final double? pixelsPerUnit;

  /// Where the page is on screen, in device pixels, when it's painted: a
  /// page point p is at `origin + p * scale`; null if unknown or turned.
  /// Lines are then put on whole pixels, so they all look alike instead of
  /// some falling between two pixels (fainter and wider). Repainted with
  /// [CustomPainter.repaint], e.g. as the view moves. Its scale is used
  /// instead of [pixelsPerUnit].
  final ({double scale, Offset origin})? Function()? onScreen;

  /// How many device pixels apart millimetre paper's fine (and medium)
  /// lines are shown fully, and from how close they're hidden; faded in
  /// between, so zooming out doesn't show an uneven blur of lines.
  static const fadeFromPixels = 6.0, hideBelowPixels = 2.0;

  /// The least opacity worth drawing: one step of an 8-bit channel.
  static const _faintest = 1 / 255;

  /// How much of a line [apart] page units from the next one is shown
  /// (see [fadeFromPixels]): from 0 (hidden) to 1.
  static double _shownApart(double apart, double? pixels) {
    if (pixels == null) return 1;
    return ((apart * pixels - hideBelowPixels) /
            (fadeFromPixels - hideBelowPixels))
        .clamp(0.0, 1.0);
  }

  /// The thinnest line exports draw, in mm (the finest common technical
  /// pen): thinner pattern lines are drawn this wide and paler instead (see
  /// [atLeast]), so viewers and printers show them all alike.
  static const thinnestExportedLineMm = 0.1;

  /// A line [width] wide in [color] on [background], drawn at least
  /// [thinnest] wide: as much paler as it's widened, so it looks as strong.
  /// Solid colours are faded into an opaque [background], so crossings
  /// aren't darker than the lines. Null if it'd be too faint to see.
  static ({Color color, double width})? atLeast(
    double thinnest, {
    required Color color,
    required double width,
    required Color background,
  }) {
    if (width >= thinnest) return (color: color, width: width);
    final strength = width / thinnest;
    final paler = color.a == 1 && background.a == 1
        ? Color.lerp(background, color, strength)!
        : color.withValues(alpha: color.a * strength);
    if (paler.a < _faintest ||
        (paler.a == 1 && paler == background && color != background)) {
      return null;
    }
    return (color: paler, width: thinnest);
  }

  /// The pattern's lines and dots on a page of [size], each with the colour
  /// and width it's drawn in (also for exports, see [EditorExporter]).
  Iterable<({PatternElement element, Color color, double width})>
  styledElements(Size size) sync* {
    for (final element in getPatternElements(
      pattern: backgroundPattern,
      size: size,
      lineHeight: lineHeight,
      layout: patternLayout,
    )) {
      final Color color;
      if (backgroundPattern == .millimetre) {
        // Like the printed paper, whatever the theme's colour; solid, so
        // crossings aren't darker than the lines.
        color = Color.alphaBlend(
          millimetreColor
              .withInversion(invert)
              .withValues(alpha: preview ? 1 : millimetreOpacity),
          backgroundColor.withInversion(invert),
        );
      } else if (element.secondaryColor) {
        color = secondaryColor.withValues(alpha: preview ? 0.5 : 0.2);
      } else {
        color = primaryColor.withValues(alpha: preview ? 0.5 : 0.2);
      }
      yield (
        element: element,
        color: color,
        width:
            lineThickness *
            element.widthFactor *
            patternLayout.printMagnify /
            (backgroundPattern == .millimetre ? millimetreThinning : 1),
      );
    }
  }

  /// A line from [start] to [end], [width] wide, moved (if it's level or
  /// upright) and thickened or thinned to cover whole device pixels on
  /// [screen] (see [onScreen]).
  static (Offset, Offset, double) _onWholePixels(
    Offset start,
    Offset end,
    double width,
    ({double scale, Offset origin}) screen,
  ) {
    final scale = screen.scale;
    final pixels = max(1, (width * scale).round());
    // Its middle on a pixel's middle if it's an odd number of pixels wide,
    // else between two pixels.
    double snap(double at, double origin) {
      final onScreen = origin + at * scale;
      final snapped = pixels.isOdd
          ? onScreen.floorToDouble() + 0.5
          : onScreen.roundToDouble();
      return (snapped - origin) / scale;
    }

    if (start.dx == end.dx) {
      final x = snap(start.dx, screen.origin.dx);
      (start, end) = (Offset(x, start.dy), Offset(x, end.dy));
    } else if (start.dy == end.dy) {
      final y = snap(start.dy, screen.origin.dy);
      (start, end) = (Offset(start.dx, y), Offset(end.dx, y));
    } else {
      return (start, end, width);
    }
    return (start, end, pixels / scale);
  }

  /// The radius of a dot drawn [width] wide.
  static double dotRadius(double width) => width * 4 / 3;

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

    final background = backgroundColor.withInversion(invert);
    final screen = onScreen?.call();
    final pixels = screen?.scale ?? pixelsPerUnit;
    // Millimetre paper's fine and medium lines, how far apart.
    final fine =
        patternLayout.spacingFor(lineHeight) *
        patternLayout.printMagnify /
        millimetreDivisions;
    final shownFine = backgroundPattern == .millimetre
        ? _shownApart(fine, pixels)
        : 1.0;
    final shownMedium = backgroundPattern == .millimetre
        ? _shownApart(fine * millimetreMediumEvery, pixels)
        : 1.0;
    for (var (:element, :color, :width) in styledElements(size)) {
      final shown = element.isFine
          ? shownFine
          : element.isMedium
          ? shownMedium
          : 1.0;
      if (shown == 0) continue;
      // At least a pixel wide, as pale as it's thinner.
      if (pixels != null) {
        final widened = atLeast(
          1 / pixels,
          color: color,
          width: width,
          background: background,
        );
        // Too faint to see (e.g. zoomed far out): not drawn.
        if (widened == null) continue;
        (:color, :width) = widened;
      }
      if (shown < 1) {
        // Millimetre paper's lines are solid (see [styledElements]): faded
        // into the paper, so crossings stay even.
        color = background.a == 1
            ? Color.lerp(background, color, shown)!
            : color.withValues(alpha: color.a * shown);
      }
      var (start, end) = (element.start, element.end);
      if (screen != null && element.isLine) {
        (start, end, width) = _onWholePixels(start, end, width, screen);
      }
      paint
        ..color = color
        ..strokeWidth = width;
      if (element.isLine) {
        canvas.drawLine(start, end, paint);
      } else {
        canvas.drawCircle(element.start, dotRadius(width), paint);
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
      oldDelegate.secondaryColor != secondaryColor ||
      _zoomStep(oldDelegate.pixelsPerUnit) != _zoomStep(pixelsPerUnit);

  /// [pixelsPerUnit] in steps of [_zoomStepRatio], so the pattern is only
  /// drawn again (e.g. while pinching) when that changes enough to show.
  static int? _zoomStep(double? pixelsPerUnit) => pixelsPerUnit == null
      ? null
      : (log(pixelsPerUnit) / log(_zoomStepRatio)).round();
  static const _zoomStepRatio = 1.1;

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
      max(layout.padding.left, margins.left),
      max(layout.padding.top, margins.top),
      size.width - max(layout.padding.right, margins.right),
      size.height - max(layout.padding.bottom, margins.bottom),
    );
    if (area.isEmpty) return;
    var fromTopLeft = layout.startFor(spacing);
    if (pattern == .millimetre) {
      // Whole big squares (the spacing), centred, like the printed paper.
      area = _millimetreGrid(area, size, layout, spacing);
      if (area.isEmpty) return;
      fromTopLeft = Offset.zero;
    }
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
      case .millimetre:
        yield* _millimetreElements(
          area,
          spacing: spacing,
          start: start,
          alignedFrom: alignedFrom,
        );
    }
  }

  /// How many fine squares [CanvasBackgroundPattern.millimetre] paper has
  /// across a big one, and every how many a medium line is.
  static const millimetreDivisions = 10, millimetreMediumEvery = 5;

  /// How thick [CanvasBackgroundPattern.millimetre] paper's fine, medium
  /// and bold lines are, as [PatternElement.weight]s: each kind clearly
  /// thicker than the one below, like the printed paper.
  static const millimetreFineWeight = 0.5,
      millimetreMediumWeight = 1.25,
      millimetreBoldWeight = 2.5;

  /// The space [CanvasBackgroundPattern.millimetre] paper leaves along each
  /// edge of the page, in millimetres, on top of the pattern's own margins
  /// ([PatternLayout.padding]).
  static const millimetreMarginMm = 10.0;

  /// The biggest grid of whole [square]s inside [area], at least
  /// [millimetreMarginMm] more than the pattern's own margins from the
  /// edges of a page of [size], centred in it.
  static Rect _millimetreGrid(
    Rect area,
    Size size,
    PatternLayout layout,
    double square,
  ) {
    final margin = EditorPage.mmToExactUnits(millimetreMarginMm);
    final padding = layout.padding;
    area = Rect.fromLTRB(
      max(area.left, padding.left + margin),
      max(area.top, padding.top + margin),
      min(area.right, size.width - padding.right - margin),
      min(area.bottom, size.height - padding.bottom - margin),
    );
    // A little slack, so a square that fits exactly isn't lost to rounding.
    int across(double length) => ((length + _edgeSlack) / square).floor();
    return Rect.fromCenter(
      center: area.center,
      width: max(0, across(area.width)) * square,
      height: max(0, across(area.height)) * square,
    );
  }

  /// [CanvasBackgroundPattern.millimetre] paper in [area]: big squares
  /// [spacing] wide from [start] ([PatternElement.isMajor]), divided into
  /// [millimetreDivisions] fine ones ([PatternElement.isFine]), with a
  /// medium line every [millimetreMediumEvery].
  static Iterable<PatternElement> _millimetreElements(
    Rect area, {
    required double spacing,
    required Offset start,
    required double Function(double at, double min) alignedFrom,
  }) sync* {
    final fine = spacing / millimetreDivisions;
    // Counted from a big square's line, so the bold ones fall on [start].
    PatternElement line(Offset from, Offset to, int index) {
      final i = index % millimetreDivisions;
      return PatternElement(
        from,
        to,
        isMajor: i == 0,
        isFine: i % millimetreMediumEvery != 0,
        isMedium: i != 0 && i % millimetreMediumEvery == 0,
        weight: i == 0
            ? millimetreBoldWeight
            : i % millimetreMediumEvery == 0
            ? millimetreMediumWeight
            : millimetreFineWeight,
      );
    }

    // From the first fine line inside the area, numbered from [start].
    Iterable<(double, int)> lines(
      double startAt,
      double from,
      double to,
    ) sync* {
      final first = ((from - startAt) / fine).ceil();
      for (var i = first; ; i++) {
        final at = startAt + i * fine;
        // A little slack, so the edge's line isn't lost to rounding.
        if (at > to + _edgeSlack) return;
        yield ((at - to).abs() <= _edgeSlack ? to : at, i);
      }
    }

    final startX = alignedFrom(start.dx, area.left);
    final elements = [
      for (final (y, i) in lines(start.dy, area.top, area.bottom))
        line(Offset(area.left, y), Offset(area.right, y), i),
      for (final (x, i) in lines(startX, area.left, area.right))
        line(Offset(x, area.top), Offset(x, area.bottom), i),
    ];
    // Thickest last, so thin lines don't cut through them.
    elements.sort((a, b) => a.widthFactor.compareTo(b.widthFactor));
    yield* elements;
  }

  /// [CanvasBackgroundPattern.log] paper in [area]: logarithmic axes (see
  /// [PatternLayout.logAxes]) with lines at 1 to 9 of each decade, the
  /// decades [PatternElement.isMajor], counted from the left and from the
  /// bottom (or the other side, see [PatternLayout.reverseX]). Each step
  /// between them is divided by [PatternElement.isFine] lines into as many
  /// of [logDivisions] parts as keeps them all at least a
  /// [logFineFraction] of [spacing] wide, and no more than printed log
  /// paper has there ([logMostParts]); none without
  /// [PatternLayout.logFineLines]. Linear
  /// axes: [spacing] apart from [start], like a grid.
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

    double at(int d, double value, double decade) =>
        (d + log(value) / ln10) * decade;

    /// Positions from 0 up to [length], at log10(1..9) of each [decade]
    /// (the decades major) and the fine lines between them.
    Iterable<(double, _LogLine)> logSteps(double length, double decade) sync* {
      for (var d = 0; ; d++) {
        for (var k = 1; k <= 9; k++) {
          final from = at(d, k.toDouble(), decade);
          // A little slack, so the last decade's edge isn't lost to rounding.
          if (from > length + _edgeSlack) return;
          yield (min(from, length), k == 1 ? .major : .step);
          // The narrowest part is the last one.
          final parts = logDivisions.firstWhere(
            (parts) =>
                layout.logFineLines &&
                parts <= logMostParts[k - 1] &&
                at(d, k + 1.0, decade) - at(d, k + 1 - 1 / parts, decade) >=
                    spacing * logFineFraction,
            orElse: () => 1,
          );
          for (var i = 1; i < parts; i++) {
            final fine = at(d, k + i / parts, decade);
            if (fine > length + _edgeSlack) return;
            yield (min(fine, length), .fine);
          }
        }
      }
    }

    /// Positions [spacing] apart from [from] to [to], counted from [from].
    Iterable<(double, _LogLine)> linearSteps(double from, double to) sync* {
      for (var i = 0; from + i * spacing <= to; i++) {
        yield (from + i * spacing, .step);
      }
    }

    final columns = axes.logX
        ? [
            for (final (x, kind) in logSteps(area.width, decadeX))
              (layout.reverseX ? area.right - x : area.left + x, kind),
          ]
        : [...linearSteps(area.left + start.dx % spacing, area.right)];
    final rows = axes.logY
        ? [
            for (final (y, kind) in logSteps(area.height, decadeY))
              (layout.reverseY ? area.top + y : area.bottom - y, kind),
          ]
        : [...linearSteps(area.top + start.dy % spacing, area.bottom)];

    // Thinnest first, so they don't cut through thicker ones.
    for (final kind in _LogLine.values.reversed) {
      for (final (x, of) in columns) {
        if (of != kind) continue;
        yield PatternElement(
          Offset(x, area.top),
          Offset(x, area.bottom),
          isMajor: kind == .major,
          isFine: kind == .fine,
        );
      }
      for (final (y, of) in rows) {
        if (of != kind) continue;
        yield PatternElement(
          Offset(area.left, y),
          Offset(area.right, y),
          isMajor: kind == .major,
          isFine: kind == .fine,
        );
      }
    }
  }

  /// How many parts a step of log paper (e.g. from 2 to 3) can be divided
  /// into, most first (see [_logElements]).
  static const logDivisions = [10, 5, 2];

  /// The most parts each step of log paper (from 1 to 2, … 9 to 10) is
  /// divided into: as on printed log paper, tenths from 1 to 2, fifths up
  /// to 5, halves after that.
  static const logMostParts = [10, 5, 5, 5, 2, 2, 2, 2, 2];

  /// How close fine lines of log paper may be, as a part of the spacing: at
  /// the usual spacing, three decades across a page get [logMostParts]
  /// nearly everywhere (up to 9 to 10), and a bigger spacing fewer.
  static const logFineFraction = 1 / 6;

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

  /// Whether this is one of many fine lines between the main ones (e.g. on
  /// millimetre paper), drawn [fineWidthFactor] times as thick.
  final bool isFine;

  /// Whether this is a line between the main ones and the fine ones (e.g.
  /// every 5 mm on millimetre paper).
  final bool isMedium;

  /// How much thicker than the pattern's line thickness it's drawn, if not
  /// as its kind says (see [widthFactor]).
  final double? weight;

  static const majorWidthFactor = 2.0, fineWidthFactor = 0.5;

  const new(
    this.start,
    this.end, {
    this.isLine = true,
    this.secondaryColor = false,
    this.isMajor = false,
    this.isFine = false,
    this.isMedium = false,
    this.weight,
  });

  /// How much thicker than the pattern's line thickness it's drawn.
  double get widthFactor =>
      weight ??
      (isMajor
          ? majorWidthFactor
          : isFine
          ? fineWidthFactor
          : 1);
}

/// A line of log paper, thickest first: a decade, one of 2 to 9, or one
/// between those.
enum _LogLine { major, step, fine }

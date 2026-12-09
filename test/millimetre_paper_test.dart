import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_canvas_background_painter.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:sbn/canvas_background_pattern.dart';

void main() {
  const divisions = CanvasBackgroundPainter.millimetreDivisions;
  const mediumEvery = CanvasBackgroundPainter.millimetreMediumEvery;

  /// The spacing: 10 mm, so lines are 1, 5 and 10 mm apart.
  final square = EditorPage.mmToExactUnits(10);
  final fine = square / divisions;
  final margin = EditorPage.mmToExactUnits(
    CanvasBackgroundPainter.millimetreMarginMm,
  );

  List<PatternElement> paper(Size size, {PatternLayout? layout}) =>
      CanvasBackgroundPainter.getPatternElements(
        pattern: .millimetre,
        size: size,
        lineHeight: square.round(),
        layout: layout ?? PatternLayout(spacing: square),
      ).toList();

  /// Where the grid is: around all its lines.
  Rect gridOf(List<PatternElement> elements) => elements
      .map((e) => Rect.fromPoints(e.start, e.end))
      .reduce((a, b) => a.expandToInclude(b));

  /// How many whole squares fit in [length] (allowing for rounding).
  int fits(double length) => ((length + 1e-6) / square).floor();

  String kindOf(PatternElement e) =>
      e.isMajor ? 'bold' : (e.isMedium ? 'medium' : 'fine');

  /// Horizontal lines by height, with their kind.
  Map<double, String> rows(List<PatternElement> elements) => {
    for (final e in elements)
      if (e.start.dy == e.end.dy) e.start.dy: kindOf(e),
  };

  for (final size in [
    EditorPage.defaultSize,
    const Size(1400, 1000),
    const Size(300, 5000),
  ]) {
    test('$size: fine, medium and bold lines in whole squares, centred, '
        'with a margin', () {
      final elements = paper(size);
      final grid = gridOf(elements);
      // Whole squares, as many as fit inside the margin, in the middle.
      for (final (length, page) in [
        (grid.width, size.width),
        (grid.height, size.height),
      ]) {
        final squares = length / square;
        expect(squares, moreOrLessEquals(squares.roundToDouble()));
        expect(squares.round(), fits(page - 2 * margin));
      }
      expect(grid.center.dx, moreOrLessEquals(size.width / 2));
      expect(grid.center.dy, moreOrLessEquals(size.height / 2));
      expect(grid.left, greaterThanOrEqualTo(margin - 1e-6));
      expect(grid.top, greaterThanOrEqualTo(margin - 1e-6));

      // Every millimetre, bold on whole centimetres (and the edges).
      final byY = rows(elements);
      expect(byY.length, (grid.height / fine).round() + 1);
      for (final MapEntry(key: y, value: kind) in byY.entries) {
        final i = ((y - grid.top) / fine).round() % divisions;
        expect(
          kind,
          i == 0 ? 'bold' : (i % mediumEvery == 0 ? 'medium' : 'fine'),
          reason: 'at $y',
        );
      }
      expect(byY[grid.top], 'bold');
      expect(byY[grid.bottom], 'bold');

      // Each kind clearly thicker than the one below.
      double widthOf(String kind) =>
          elements.firstWhere((e) => kindOf(e) == kind).widthFactor;
      expect(widthOf('medium'), greaterThan(widthOf('fine') * 2));
      expect(widthOf('bold'), greaterThanOrEqualTo(widthOf('medium') * 2));

      // The thickest lines drawn last.
      final factors = elements.map((e) => e.widthFactor).toList();
      expect(factors, orderedEquals([...factors]..sort()));
    });
  }

  test('the spacing sets the squares', () {
    for (final spacing in [square / 2, square * 2]) {
      final elements = paper(
        EditorPage.defaultSize,
        layout: PatternLayout(spacing: spacing),
      );
      final bold =
          rows(elements).entries
              .where((e) => e.value == 'bold')
              .map((e) => e.key)
              .toList()
            ..sort();
      expect(bold[1] - bold[0], moreOrLessEquals(spacing));
    }
  });

  test('the pattern\'s own margins add to the default one', () {
    const padding = EdgeInsets.fromLTRB(40, 10, 0, 25);
    final grid = gridOf(
      paper(
        EditorPage.defaultSize,
        layout: PatternLayout(spacing: square, padding: padding),
      ),
    );
    final inside = EdgeInsets.fromLTRB(
      padding.left + margin,
      padding.top + margin,
      padding.right + margin,
      padding.bottom + margin,
    ).deflateRect(Offset.zero & EditorPage.defaultSize);
    expect((grid.width / square).round(), fits(inside.width));
    expect((grid.height / square).round(), fits(inside.height));
    expect(grid.center.dx, moreOrLessEquals(inside.center.dx));
    expect(grid.center.dy, moreOrLessEquals(inside.center.dy));
  });

  test('a page too small for a centimetre: nothing drawn', () {
    final tiny = Size.square(2 * margin + square / 2);
    expect(paper(tiny), isEmpty);
    expect(paper(const Size(5, 5)), isEmpty);
  });

  test('saved by name, after all older patterns', () {
    expect(
      CanvasBackgroundPattern.values.last,
      CanvasBackgroundPattern.millimetre,
    );
    expect(CanvasBackgroundPattern.millimetre.name, 'millimetre');
  });

  group('on screen', () {
    /// The lines [CanvasBackgroundPainter.paint] draws on a page of
    /// [EditorPage.defaultSize] at [pixelsPerUnit], by the kind of line.
    Map<String, List<({Color color, double width})>> drawn(
      double? pixelsPerUnit,
    ) {
      final canvas = _LinesCanvas();
      final painter = CanvasBackgroundPainter(
        invert: false,
        backgroundColor: Colors.white,
        backgroundPattern: .millimetre,
        lineHeight: square.round(),
        lineThickness: 3,
        patternLayout: PatternLayout(spacing: square),
        pixelsPerUnit: pixelsPerUnit,
      );
      painter.paint(canvas, EditorPage.defaultSize);
      final elements = {
        for (final e in painter.styledElements(EditorPage.defaultSize))
          (e.element.start, e.element.end): kindOf(e.element),
      };
      final byKind = <String, List<({Color color, double width})>>{};
      for (final line in canvas.lines) {
        byKind.putIfAbsent(elements[(line.from, line.to)]!, () => []).add((
          color: line.color,
          width: line.width,
        ));
      }
      return byKind;
    }

    for (final pixelsApart in [3.0, 4.3, 6.4, 12.7])
      for (final origin in const [Offset.zero, Offset(0.37, 0.81)])
        test('on whole pixels: $pixelsApart px apart, page at $origin', () {
          final scale = pixelsApart / fine;
          final canvas = _LinesCanvas();
          CanvasBackgroundPainter(
            invert: false,
            backgroundColor: Colors.white,
            backgroundPattern: .millimetre,
            lineHeight: square.round(),
            lineThickness: 3,
            patternLayout: PatternLayout(spacing: square),
            onScreen: () => (scale: scale, origin: origin),
          ).paint(canvas, EditorPage.defaultSize);
          expect(canvas.lines, isNotEmpty);
          for (final line in canvas.lines) {
            // A whole number of pixels wide…
            final pixels = line.width * scale;
            expect(pixels, closeTo(pixels.roundToDouble(), 1e-3));
            expect(pixels.round(), greaterThanOrEqualTo(1));
            // …with its edges on the pixels' edges.
            final across = line.from.dx == line.to.dx
                ? origin.dx + line.from.dx * scale
                : origin.dy + line.from.dy * scale;
            final edge = across - pixels / 2;
            expect(edge, closeTo(edge.roundToDouble(), 1e-3));
          }
        });

    const fadeFrom = CanvasBackgroundPainter.fadeFromPixels;
    const hideBelow = CanvasBackgroundPainter.hideBelowPixels;
    // How many device pixels a unit is for fine lines [pixelsApart] apart.
    double at(double pixelsApart) => pixelsApart / fine;

    test('exactly as in exports without a screen scale', () {
      final exact = drawn(null);
      final styled = drawn(at(fadeFrom * 10));
      expect(exact.keys, containsAll(['fine', 'medium', 'bold']));
      expect(styled['fine']!.length, exact['fine']!.length);
    });

    for (final pixelsApart in [
      hideBelow / 2,
      hideBelow,
      (hideBelow + fadeFrom) / 2,
      fadeFrom,
      fadeFrom * 4,
    ]) {
      test('fine lines $pixelsApart px apart', () {
        final lines = drawn(at(pixelsApart));
        final pixels = at(pixelsApart);
        final fineLines = lines['fine'] ?? const [];
        if (pixelsApart <= hideBelow) {
          expect(fineLines, isEmpty, reason: 'hidden when crowded');
        } else {
          expect(fineLines, isNotEmpty);
        }
        // All at least a pixel wide, and the same: none come and go.
        for (final kind in lines.values) {
          for (final line in kind) {
            // (Paint keeps widths as 32-bit floats.)
            expect(line.width * pixels, greaterThanOrEqualTo(1 - 1e-6));
          }
          expect(kind.map((l) => (l.color, l.width)).toSet(), hasLength(1));
        }
        // Fainter (closer to the paper) while fading.
        if (fineLines.isNotEmpty && pixelsApart < fadeFrom) {
          final full = drawn(at(fadeFrom))['fine']!.first.color;
          expect(
            fineLines.first.color.computeLuminance(),
            greaterThan(full.computeLuminance()),
          );
        }
        // The bold lines are always there.
        expect(lines['bold'], isNotEmpty);
      });
    }
  });

  group('exports: thin lines widened', () {
    const paper = Colors.white;
    const ink = CanvasBackgroundPainter.millimetreColor;
    test('a thin line: as wide as the thinnest, as much paler', () {
      final widened = CanvasBackgroundPainter.atLeast(
        2,
        color: ink,
        width: 0.5,
        background: paper,
      )!;
      expect(widened.width, 2);
      expect(widened.color, Color.lerp(paper, ink, 0.25));
    });
    test('a wide enough line: as it is', () {
      expect(
        CanvasBackgroundPainter.atLeast(
          2,
          color: ink,
          width: 3,
          background: paper,
        ),
        (color: ink, width: 3.0),
      );
    });
    test('translucent: fainter instead', () {
      final widened = CanvasBackgroundPainter.atLeast(
        2,
        color: ink.withValues(alpha: 0.5),
        width: 1,
        background: paper,
      )!;
      expect(widened.color.a, closeTo(0.25, 1e-3));
    });
    test('too faint to see: left out', () {
      expect(
        CanvasBackgroundPainter.atLeast(
          1,
          color: ink.withValues(alpha: 0.5),
          width: 1e-4,
          background: paper,
        ),
        isNull,
      );
    });
  });
}

/// Records the lines drawn on it.
class _LinesCanvas implements Canvas {
  final lines = <({Offset from, Offset to, Color color, double width})>[];

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) => lines.add((
    from: p1,
    to: p2,
    color: paint.color,
    width: paint.strokeWidth,
  ));

  @override
  void noSuchMethod(Invocation invocation) {}
}

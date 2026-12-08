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
}

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_canvas_background_painter.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:sbn/canvas_background_pattern.dart';

void main() {
  const divisions = CanvasBackgroundPainter.millimetreDivisions;
  const mediumEvery = CanvasBackgroundPainter.millimetreMediumEvery;

  List<PatternElement> paper(Size size, PatternLayout layout) =>
      CanvasBackgroundPainter.getPatternElements(
        pattern: .millimetre,
        size: size,
        lineHeight: 40,
        layout: layout,
      ).toList();

  /// Horizontal lines (not the frame) by height, with their kind.
  Map<double, String> rows(List<PatternElement> elements, Rect area) => {
    for (final e in elements)
      if (e.start.dy == e.end.dy &&
          e.start.dy != area.top &&
          e.start.dy != area.bottom &&
          e.start.dx == area.left &&
          e.end.dx == area.right)
        e.start.dy: e.isMajor ? 'bold' : (e.isFine ? 'fine' : 'medium'),
  };

  for (final spacing in [20.0, 47.6, 200.0]) {
    test('bold every $spacing from the start, fine and medium between', () {
      const size = Size(1000, 1400);
      final layout = PatternLayout(
        spacing: spacing,
        start: Offset(spacing, spacing * 1.3),
        padding: const EdgeInsets.fromLTRB(30, 40, 50, 60),
      );
      final area = layout.padding.deflateRect(Offset.zero & size);
      final elements = paper(size, layout);
      final byY = rows(elements, area);
      final fine = spacing / divisions;
      // [PatternLayout.start] is from the area's top left.
      final firstBold = area.top + spacing * 1.3;
      for (final MapEntry(key: y, value: kind) in byY.entries) {
        final steps = ((y - firstBold) / fine).round();
        expect(y, moreOrLessEquals(firstBold + steps * fine, epsilon: 1e-6));
        final i = steps % divisions;
        expect(
          kind,
          i == 0 ? 'bold' : (i % mediumEvery == 0 ? 'medium' : 'fine'),
          reason: 'line $steps at $y',
        );
        expect(y, inInclusiveRange(area.top, area.bottom));
      }
      // Every fine step strictly inside the area is there (the ones on its
      // edges are under the frame).
      var inside = 0;
      for (var i = ((area.top - firstBold) / fine).floor(); ; i++) {
        final y = firstBold + i * fine;
        if (y >= area.bottom - 1e-6) break;
        if (y > area.top + 1e-6) inside++;
      }
      expect(byY.length, inside);
      expect(byY[firstBold], 'bold');

      // A bold frame, and the thickest lines drawn last.
      expect(
        elements.where(
          (e) => e.isMajor && e.start == area.topLeft && e.end == area.topRight,
        ),
        isNotEmpty,
      );
      final factors = elements.map((e) => e.widthFactor).toList();
      expect(factors, orderedEquals([...factors]..sort()));
      expect(
        const PatternElement(Offset.zero, Offset.zero, isFine: true).widthFactor,
        lessThan(const PatternElement(Offset.zero, Offset.zero).widthFactor),
      );
    });
  }

  test('a tiny and a huge page: still a frame, nothing outside', () {
    for (final size in [const Size(5, 5), const Size(4000, 300)]) {
      const layout = const PatternLayout(
        spacing: 40,
        start: Offset.zero,
        padding: EdgeInsets.zero,
      );
      final elements = paper(size, layout);
      expect(elements.where((e) => e.isMajor), isNotEmpty);
      for (final e in elements) {
        for (final p in [e.start, e.end]) {
          expect(p.dx, inInclusiveRange(0, size.width));
          expect(p.dy, inInclusiveRange(0, size.height));
        }
      }
    }
  });

  test('saved by name, after all older patterns', () {
    expect(
      CanvasBackgroundPattern.values.last,
      CanvasBackgroundPattern.millimetre,
    );
    expect(CanvasBackgroundPattern.millimetre.name, 'millimetre');
  });
}

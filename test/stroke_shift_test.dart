import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/tools/line_style.dart';
import 'package:sbn/has_size.dart';

void main() {
  test('Stroke.shift(offset)', () {
    final stroke = Stroke(
      color: Stroke.defaultColor,
      pressureEnabled: Stroke.defaultPressureEnabled,
      options: StrokeOptions(size: double.minPositive),
      pageIndex: 0,
      page: const HasSize(Size(100, 100)),
      toolId: .fountainPen,
    )..addPoint(const Offset(5, 5));
    expect(stroke.points, [const Offset(5, 5)]);

    var polygon = stroke.highQualityPolygon;
    var path = stroke.highQualityPath;
    expect(polygon.first.dx, moreOrLessEquals(5, epsilon: 0.01));
    expect(path.getBounds().top, moreOrLessEquals(5, epsilon: 0.01));

    stroke.shift(const Offset(-5, -5));
    polygon = stroke.highQualityPolygon;
    path = stroke.highQualityPath;
    expect(stroke.points, [Offset.zero]);
    expect(polygon.first.dx, moreOrLessEquals(0, epsilon: 0.01));
    expect(path.getBounds().top, moreOrLessEquals(0, epsilon: 0.01));
  });

  test('a copy keeps the outline, and moves on its own', () {
    for (final lineStyle in [LineStyle.solid, LineStyle.dashed]) {
      final stroke = Stroke(
        color: Stroke.defaultColor,
        pressureEnabled: false,
        options: StrokeOptions(size: 4),
        pageIndex: 0,
        page: const HasSize(Size(100, 100)),
        toolId: .fountainPen,
        lineStyle: lineStyle,
      );
      for (var x = 0.0; x <= 60; x += 3) {
        stroke.addPoint(Offset(x, 10 + x / 4));
      }
      final polygon = List.of(stroke.highQualityPolygon);
      final bounds = stroke.highQualityPath.getBounds();
      const by = Offset(7, 9);
      final copy = stroke.copy()..shift(by);
      // Moved as if worked out again, and the original stays.
      expect(copy.highQualityPolygon, [for (final p in polygon) p + by]);
      expect(
        copy.highQualityPath.getBounds().topLeft - bounds.shift(by).topLeft,
        within(distance: 1e-6, from: Offset.zero),
      );
      expect(stroke.highQualityPolygon, polygon);
      expect(stroke.highQualityPath.getBounds(), bounds);
      final fresh = stroke.copy()
        ..shift(by)
        ..markPolygonNeedsUpdating();
      expect(fresh.highQualityPolygon, hasLength(polygon.length));
      for (final (i, p) in fresh.highQualityPolygon.indexed) {
        expect(p.dx, moreOrLessEquals(copy.highQualityPolygon[i].dx));
        expect(p.dy, moreOrLessEquals(copy.highQualityPolygon[i].dy));
      }
    }
  });
}

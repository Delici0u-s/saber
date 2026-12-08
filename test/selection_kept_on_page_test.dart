import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_image.dart';
import 'package:saber/pages/editor/editor.dart';

void main() {
  const page = Size(1000, 1400);
  final kept = page.shortestSide * CanvasImage.keptOnPageFraction;
  const bounds = Rect.fromLTWH(100, 100, 200, 100);

  Offset move(Offset by, {bool above = false, bool below = false}) =>
      EditorState.keptOnPage(
        bounds,
        by,
        page,
        pageAbove: above,
        pageBelow: below,
      );

  test('a short move is kept as it is', () {
    expect(move(const Offset(30, -40)), const Offset(30, -40));
  });

  test('some of a selection stays on the page, every way', () {
    for (final by in const [
      Offset(-5000, 0),
      Offset(5000, 0),
      Offset(0, -5000),
      Offset(0, 5000),
    ]) {
      final moved = bounds.shift(move(by));
      expect(moved.right, greaterThanOrEqualTo(kept - 1e-9));
      expect(moved.left, lessThanOrEqualTo(page.width - kept + 1e-9));
      expect(moved.bottom, greaterThanOrEqualTo(kept - 1e-9));
      expect(moved.top, lessThanOrEqualTo(page.height - kept + 1e-9));
    }
  });

  test('free to go up or down onto a page there', () {
    expect(move(const Offset(0, -5000), above: true).dy, -5000);
    expect(move(const Offset(0, 5000), below: true).dy, 5000);
    // Not sideways, and not the other way.
    expect(
      move(const Offset(-5000, 0), above: true, below: true).dx,
      isNot(-5000),
    );
    expect(move(const Offset(0, -5000), below: true).dy, isNot(-5000));
  });
}

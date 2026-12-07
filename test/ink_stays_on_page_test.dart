import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_canvas_painter.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/editor/page.dart';
import 'package:sbn/has_size.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// The alpha of each pixel of [page] painted with a stroke from [from]
  /// to [to], in an image [border] bigger than the page on each side.
  Future<(ByteData, int width)> paint(
    Size page,
    Offset from,
    Offset to,
    double border,
  ) async {
    final editorPage = EditorPage(size: page);
    Stroke stroke(Offset a, Offset b) {
      final stroke = Stroke(
        color: Colors.black,
        pressureEnabled: false,
        options: StrokeOptions(size: border / 2),
        pageIndex: 0,
        page: HasSize(page),
        toolId: .ballpointPen,
      );
      const steps = 20;
      for (var i = 0; i <= steps; i++) {
        stroke.addPoint(Offset.lerp(a, b, i / steps)!);
      }
      return stroke;
    }

    final painter = CanvasPainter(
      strokes: [stroke(from, to)],
      laserStrokes: const [],
      // One being drawn, too.
      currentStroke: stroke(to, from),
      currentSelection: null,
      primaryColor: Colors.blue,
      page: editorPage,
      showPageIndicator: false,
      pageIndex: 0,
      totalPages: 1,
      currentScale: 1,
      defaultTextStyle: const TextStyle(),
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..translate(border, border);
    painter.paint(canvas, page);
    final width = (page.width + 2 * border).ceil();
    final height = (page.height + 2 * border).ceil();
    final image = await recorder.endRecording().toImage(width, height);
    return ((await image.toByteData(format: .rawRgba))!, width);
  }

  for (final page in const [Size(100, 140), Size(400, 50), Size(30, 30)]) {
    testWidgets('ink past the edge of a $page page is cut off', (tester) async {
      final border = page.shortestSide / 2;
      // Across the whole page and well past both ends.
      final from = Offset(-border, page.height / 2);
      final to = Offset(page.width + border, page.height / 2);
      final (bytes, width) = await tester.runAsync(
        () => paint(page, from, to, border),
      ) as (ByteData, int);
      final pageRect = Rect.fromLTWH(border, border, page.width, page.height);
      var inside = 0, outside = 0;
      for (var i = 0; i < bytes.lengthInBytes ~/ 4; i++) {
        if (bytes.getUint8(i * 4 + 3) == 0) continue;
        final pixel = Offset((i % width) + 0.5, (i ~/ width) + 0.5);
        if (pageRect.contains(pixel)) {
          inside++;
        } else {
          outside++;
        }
      }
      expect(inside, greaterThan(0));
      expect(outside, 0);
    });
  }
}

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_canvas_painter.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/printer_setup.dart';

/// Where the page number is drawn and how big it is.
class _ParagraphCanvas implements Canvas {
  Rect? drawn;

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) =>
      drawn = offset & Size(paragraph.width, paragraph.height);

  @override
  void noSuchMethod(Invocation invocation) {}
}

Rect _pageNumber(Size size, Rect? printedPart) {
  final canvas = _ParagraphCanvas();
  CanvasPainter(
    strokes: const [],
    laserStrokes: const [],
    currentStroke: null,
    currentSelection: null,
    primaryColor: Colors.blue,
    page: EditorPage(size: size),
    showPageIndicator: true,
    printedPart: printedPart,
    pageIndex: 0,
    totalPages: 1,
    currentScale: 1,
    defaultTextStyle: const TextStyle(),
  ).paint(canvas, size);
  return canvas.drawn!;
}

void main() {
  for (final size in [EditorPage.defaultSize, EditorPage.defaultSize.flipped])
    group('page $size', () {
      test('without a printer: in the page', () {
        final page = Offset.zero & size;
        final number = _pageNumber(size, null);
        expect(page.intersect(number), number);
        // In its bottom half.
        expect(number.top, greaterThan(page.center.dy));
      });

      for (final printer in const [
        // Shrinks, printing the middle true to size: the edges are lost.
        PrinterSetup(paper: Size(210, 297), margins: EdgeInsets.all(3.56)),
        PrinterSetup(paper: Size(210, 297), margins: EdgeInsets.all(25)),
        // Leaves out its margins.
        PrinterSetup(
          paper: Size(210, 297),
          margins: EdgeInsets.fromLTRB(5, 5, 30, 40),
          mode: .cut,
        ),
      ])
        test('printed by $printer: in the printed part', () {
          final printed = printer.printedPart(size, EditorPage.mmToExactUnits)!;
          final number = _pageNumber(size, printed);
          expect(printed.intersect(number), number);
          // Next to the printed part's bottom corner, not the page's.
          expect(printed.bottom - number.bottom, lessThan(number.height));
        });
    });
}

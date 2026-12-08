import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/printer_strip.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/editor_exporter.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/printer_setup.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:sbn/has_size.dart';

void main() {
  FlavorConfig.setup();
  const page = Size(1000, 1400);
  double units(double mm) => mm;

  group('what prints', () {
    const shrinks = PrinterSetup(
      paper: Size(1000, 1400),
      margins: EdgeInsets.all(25),
    );

    test('shrinking: the middle, true to size once exports magnify it', () {
      final printed = shrinks.printedPart(page, units)!;
      expect(printed.center, (Offset.zero & page).center);
      expect(printed.width, moreOrLessEquals(page.width * shrinks.scale));
      expect(shrinks.pageMagnify, moreOrLessEquals(1 / shrinks.scale));
      // Magnified, then shrunk by the printer: true to size.
      expect(shrinks.pageMagnify * shrinks.scale, moreOrLessEquals(1));
      expect(shrinks.patternScale, 1);
    });

    test('fitting everything: all of it, only the pattern adjusted', () {
      final fits = shrinks.copyWith(fitEverything: true);
      expect(fits.printedPart(page, units), isNull);
      expect(fits.pageMagnify, 1);
      expect(fits.patternScale, shrinks.scale);
      expect(PrinterSetup.decode(fits.encode()), fits);
      expect(PrinterSetup.decode(shrinks.encode()).fitEverything, isFalse);
    });

    test('cutting: inside the margins, nothing magnified', () {
      const cuts = PrinterSetup(
        paper: Size(1000, 1400),
        margins: EdgeInsets.fromLTRB(10, 20, 30, 40),
        mode: .cut,
      );
      expect(
        cuts.printedPart(page, units),
        const Rect.fromLTRB(10, 20, 970, 1360),
      );
      expect(cuts.pageMagnify, 1);
    });

    test('nothing set up: all of it', () {
      expect(PrinterSetup.none.printedPart(page, units), isNull);
      expect(PrinterSetup.none.pageMagnify, 1);
    });
  });

  test('pages with something where it won\'t print', () {
    Stroke dot(Offset at) => Stroke(
      color: Stroke.defaultColor,
      pressureEnabled: false,
      options: StrokeOptions(size: 4),
      pageIndex: 0,
      page: const HasSize(EditorPage.defaultSize),
      toolId: .fountainPen,
    )..addPoint(at);
    final note = EditorCoreInfo(filePath: '/strip')
      ..pages.addAll([
        EditorPage(strokes: [dot(const Offset(500, 700))]),
        EditorPage(strokes: [dot(const Offset(3, 700))]),
        EditorPage(),
        // Off the page altogether: never shows, so never missed.
        EditorPage(strokes: [dot(const Offset(-500, 700))]),
      ]);
    final cuts = PrinterSetup(
      paper: Size(
        EditorPage.unitsToMm(page.width),
        EditorPage.unitsToMm(page.height),
      ),
      margins: const EdgeInsets.all(5),
      mode: .cut,
    );
    expect(EditorExporter.pagesWithUnprinted(note, cuts), [1]);
    expect(EditorExporter.pagesWithUnprinted(note, PrinterSetup.none), isEmpty);
  });

  testWidgets('the strip shows with a printer set up, unless turned off', (
    tester,
  ) async {
    addTearDown(() {
      stows.printerSetup.value = PrinterSetup.none.encode();
      stows.showPrinterStrip.value = true;
    });
    await tester.pumpWidget(
      const MaterialApp(home: PrinterStrip(pageSize: EditorPage.defaultSize)),
    );
    Finder strip() => find.descendant(
      of: find.byType(PrinterStrip),
      matching: find.byType(CustomPaint),
    );
    expect(strip(), findsNothing);

    stows.printerSetup.value = const PrinterSetup(
      paper: Size(210, 297),
      margins: EdgeInsets.all(5),
      mode: .cut,
    ).encode();
    await tester.pump();
    expect(strip(), findsOneWidget);

    stows.showPrinterStrip.value = false;
    await tester.pump();
    expect(strip(), findsNothing);
  });
}

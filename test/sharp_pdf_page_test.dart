import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:saber/components/canvas/image/sharp_pdf_page.dart';

void main() {
  group('what to render', () {
    const size = Size(600, 800);
    final page = Offset.zero & size;
    const budget = 2000.0 * 1000;

    test('as sharp as shown, the whole page when it fits the budget', () {
      final plan = SharpPdfPage.plan(
        size: size,
        scale: 2,
        visible: page,
        budget: budget,
      );
      expect(plan.wholeScale, 2);
      expect(plan.tile, isNull);
    });

    test('zoomed in: the whole page capped, the part shown sharp', () {
      const visible = Rect.fromLTWH(100, 100, 50, 40);
      final plan = SharpPdfPage.plan(
        size: size,
        scale: 40,
        visible: visible,
        budget: budget,
      );
      final wholePixels =
          size.width * size.height * plan.wholeScale * plan.wholeScale;
      expect(wholePixels, lessThanOrEqualTo(budget * (1 + 1e-9)));
      expect(plan.tileScale, 40);
      expect(plan.tile!.contains(visible.topLeft), isTrue);
      expect(plan.tile!.contains(visible.bottomRight), isTrue);
      // With a margin, but about a screenful, not the whole page.
      expect(
        plan.tile!.width * plan.tile!.height,
        lessThan(page.width * page.height / 10),
      );
    });

    test('a tile stays on the page', () {
      final plan = SharpPdfPage.plan(
        size: size,
        scale: 40,
        visible: const Rect.fromLTWH(-30, 780, 50, 50),
        budget: budget,
      );
      expect(page.contains(plan.tile!.topLeft), isTrue);
      expect(plan.tile!.right, lessThanOrEqualTo(page.right));
      expect(plan.tile!.bottom, lessThanOrEqualTo(page.bottom));
    });

    test('off screen, empty or nothing to spend: no tile, nothing odd', () {
      expect(
        SharpPdfPage.plan(
          size: size,
          scale: 40,
          visible: const Rect.fromLTWH(5000, 5000, 10, 10),
          budget: budget,
        ).tile,
        isNull,
      );
      for (final plan in [
        SharpPdfPage.plan(
          size: Size.zero,
          scale: 2,
          visible: page,
          budget: budget,
        ),
        SharpPdfPage.plan(size: size, scale: 0, visible: page, budget: budget),
        SharpPdfPage.plan(size: size, scale: 2, visible: page, budget: 0),
      ]) {
        expect(plan.wholeScale, 0);
        expect(plan.tile, isNull);
      }
    });
  });

  testWidgets('renders at the zoom it is shown at', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final pdfPage = _RecordingPage();
    Future<void> show(double zoom) async {
      await tester.pumpWidget(
        Center(
          child: Transform.scale(
            scale: zoom,
            child: SizedBox(
              width: 150,
              height: 200,
              child: SharpPdfPage(document: _Pdf(pdfPage), pageIndex: 0),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(SharpPdfPage.settleDelay * 2);
    }

    await show(1);
    // 2 device pixels per unit.
    expect(pdfPage.renders.last.fullWidth, moreOrLessEquals(150 * 2));
    expect(pdfPage.renders.last.width, isNull, reason: 'the whole page');

    // Zoomed in 20 times: the part on screen, at 40 device pixels per unit.
    pdfPage.renders.clear();
    await show(20);
    final tile = pdfPage.renders.where((r) => r.width != null).last;
    expect(tile.fullWidth, moreOrLessEquals(150 * 40));
    const screenPixels = 800 * 600;
    expect(tile.width! * tile.height!, lessThan(screenPixels * 4));
    // And the whole page no bigger than a screenful.
    final whole = pdfPage.renders.where((r) => r.width == null).last;
    expect(
      whole.fullWidth! * whole.fullHeight!,
      lessThanOrEqualTo(screenPixels * (1 + 1e-6)),
    );
  });
}

typedef _Render = ({
  int x,
  int y,
  int? width,
  int? height,
  double? fullWidth,
  double? fullHeight,
});

class _Pdf implements PdfDocument {
  new(PdfPage page) : pages = [page];

  @override
  final List<PdfPage> pages;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Token implements PdfPageRenderCancellationToken {
  @override
  var isCanceled = false;

  @override
  void cancel() => isCanceled = true;
}

class _RecordingPage implements PdfPage {
  final renders = <_Render>[];

  @override
  double get width => 595;
  @override
  double get height => 842;
  @override
  PdfPageRotation get rotation => PdfPageRotation.none;

  @override
  PdfPageRenderCancellationToken createCancellationToken() => _Token();

  @override
  Future<PdfImage?> render({
    int x = 0,
    int y = 0,
    int? width,
    int? height,
    double? fullWidth,
    double? fullHeight,
    int? backgroundColor,
    PdfPageRotation? rotationOverride,
    PdfAnnotationRenderingMode annotationRenderingMode =
        PdfAnnotationRenderingMode.annotationAndForms,
    int flags = PdfPageRenderFlags.none,
    PdfPageRenderCancellationToken? cancellationToken,
    PdfPageRenderPriority? priority,
  }) async {
    renders.add((
      x: x,
      y: y,
      width: width,
      height: height,
      fullWidth: fullWidth,
      fullHeight: fullHeight,
    ));
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/export_bar.dart';
import 'package:saber/data/editor/pdf_quality.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';

void main() {
  FlavorConfig.setup();

  /// The export bar, recording what PDF+ exports with.
  Future<List<PdfQuality>> pumpBar(WidgetTester tester) async {
    final exported = <PdfQuality>[];
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: ExportBar(
              axis: .horizontal,
              toggleExportBar: () {},
              exportAsSba: null,
              exportAsPdf: (_) async {},
              exportAsPdfWith: (_, quality) async => exported.add(quality),
              exportAsPng: null,
            ),
          ),
        ),
      ),
    );
    return exported;
  }

  Future<void> openDialog(WidgetTester tester) async {
    await tester.tap(find.text('PDF+'));
    await tester.pumpAndSettle();
  }

  Future<void> export(WidgetTester tester) async {
    await tester.tap(find.text(t.editor.pdfQuality.export));
    await tester.pumpAndSettle();
  }

  testWidgets('starts as the default; a preset exports as it is', (
    tester,
  ) async {
    final exported = await pumpBar(tester);
    stows.pdfQuality.value = 'smallest';
    addTearDown(() => stows.pdfQuality.value = PdfQuality.defaultName);

    await openDialog(tester);
    await export(tester);
    expect(exported.last, PdfQuality.smallest);

    await openDialog(tester);
    await tester.tap(find.text(t.editor.pdfQuality.best));
    await tester.pumpAndSettle();
    await export(tester);
    expect(exported.last, PdfQuality.best);
  });

  testWidgets('custom values; the JPEG slider ends in lossless; cancel', (
    tester,
  ) async {
    final exported = await pumpBar(tester);
    await openDialog(tester);
    final sliders = find.byType(Slider);
    expect(sliders, findsNWidgets(2));
    // Both to their right ends: sharpest, and lossless.
    for (final slider in [sliders.first, sliders.last]) {
      final track = tester.getRect(slider);
      await tester.dragFrom(
        track.centerLeft + const Offset(24, 0),
        Offset(track.width, 0),
      );
      await tester.pumpAndSettle();
    }
    expect(find.textContaining(t.editor.pdfQuality.lossless), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await export(tester);
    expect(
      exported.single,
      PdfQuality(
        pixelRatio: PdfQuality.pixelRatioRange.max,
        jpegQuality: null,
        keepPictures: !PdfQuality.named(stows.pdfQuality.value).keepPictures,
      ),
    );

    await openDialog(tester);
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();
    expect(exported, hasLength(1));
  });
}

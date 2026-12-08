import 'package:material_ui/material_ui.dart';
import 'package:saber/components/number_field.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:saber/data/editor/printer_setup.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';

/// Edits the printer set up for exports ([Stows.printerSetup]): its paper,
/// margins and what it does with them.
class PrinterSetupDialog extends StatefulWidget {
  const new({super.key, required this.paper});

  /// The paper (in mm) to start from if no printer is set up yet, e.g. the
  /// page's size.
  final Size paper;

  /// Decimals a print scale is shown with.
  static const scaleDecimals = 4;

  /// Shows the dialog.
  static Future<void> show(BuildContext context, {required Size paper}) =>
      showDialog(
        context: context,
        builder: (context) => PrinterSetupDialog(paper: paper),
      );

  /// A line saying how [printer] is set up.
  static String summary(PrinterSetup printer) {
    final strings = t.editor.menu.patternLayout.printableArea;
    if (!printer.isValid) return strings.summaryNone;
    return switch (printer.mode) {
      .shrink => strings.summaryShrink(
        scale: formatNumber(printer.scale, scaleDecimals),
      ),
      .cut => strings.summaryCut,
    };
  }

  @override
  State<PrinterSetupDialog> createState() => _PrinterSetupDialogState();
}

class _PrinterSetupDialogState extends State<PrinterSetupDialog> {
  late var printer = switch (PrinterSetup.decode(stows.printerSetup.value)) {
    final saved when saved.isValid => saved,
    _ => PrinterSetup(paper: widget.paper),
  };

  /// Two fields side by side.
  static Widget _pair(Widget first, Widget second) => Row(
    spacing: 8,
    children: [
      Expanded(child: first),
      Expanded(child: second),
    ],
  );

  Widget _mm(String label, double value, ValueChanged<double> onChanged) =>
      NumberField(
        label: label,
        suffix: t.editor.rulerOptions.mm,
        step: PatternLayout.mmStep,
        fineStep: PatternLayout.mmFineStep,
        min: 0,
        value: value,
        onChanged: (value) {
          if (value >= 0) setState(() => onChanged(value));
        },
      );

  @override
  Widget build(BuildContext context) {
    final strings = t.editor.menu.patternLayout.printableArea;
    final paper = printer.paper, margins = printer.margins;
    return AlertDialog(
      title: Text(strings.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            Text(strings.description),
            _pair(
              _mm(
                strings.paperWidth,
                paper.width,
                (value) => printer = printer.copyWith(
                  paper: Size(value, paper.height),
                ),
              ),
              _mm(
                strings.paperHeight,
                paper.height,
                (value) =>
                    printer = printer.copyWith(paper: Size(paper.width, value)),
              ),
            ),
            _pair(
              _mm(
                strings.marginLeft,
                margins.left,
                (value) => printer = printer.copyWith(
                  margins: margins.copyWith(left: value),
                ),
              ),
              _mm(
                strings.marginRight,
                margins.right,
                (value) => printer = printer.copyWith(
                  margins: margins.copyWith(right: value),
                ),
              ),
            ),
            _pair(
              _mm(
                strings.marginTop,
                margins.top,
                (value) => printer = printer.copyWith(
                  margins: margins.copyWith(top: value),
                ),
              ),
              _mm(
                strings.marginBottom,
                margins.bottom,
                (value) => printer = printer.copyWith(
                  margins: margins.copyWith(bottom: value),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(strings.modeDescription),
            const SizedBox(height: 4),
            SegmentedButton<PrinterMarginMode>(
              segments: [
                ButtonSegment(value: .shrink, label: Text(strings.shrink)),
                ButtonSegment(value: .cut, label: Text(strings.cut)),
              ],
              selected: {printer.mode},
              onSelectionChanged: (selected) => setState(
                () => printer = printer.copyWith(mode: selected.single),
              ),
            ),
            if (printer.mode == .shrink)
              CheckboxListTile(
                contentPadding: .zero,
                value: printer.fitEverything,
                title: Text(strings.fitEverything),
                onChanged: (value) => setState(
                  () => printer = printer.copyWith(fitEverything: value),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              !printer.isValid
                  ? strings.invalid
                  : switch (printer.mode) {
                      .shrink when printer.fitEverything =>
                        strings.resultFitEverything(
                          scale: formatNumber(
                            printer.scale,
                            PrinterSetupDialog.scaleDecimals,
                          ),
                        ),
                      .shrink => strings.resultShrink(
                        scale: formatNumber(
                          printer.scale,
                          PrinterSetupDialog.scaleDecimals,
                        ),
                      ),
                      .cut => strings.resultCut,
                    },
              style: TextTheme.of(context).titleSmall,
            ),
            // Takes effect straight away, like other display settings.
            ValueListenableBuilder(
              valueListenable: stows.showPrinterStrip,
              builder: (context, show, _) => CheckboxListTile(
                contentPadding: .zero,
                value: show,
                title: Text(strings.showStrip),
                onChanged: (value) => stows.showPrinterStrip.value = value!,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            stows.printerSetup.value = PrinterSetup.none.encode();
            Navigator.pop(context);
          },
          child: Text(strings.clear),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.common.cancel),
        ),
        TextButton(
          onPressed: printer.isValid
              ? () {
                  stows.printerSetup.value = printer.encode();
                  Navigator.pop(context);
                }
              : null,
          child: Text(strings.apply),
        ),
      ],
    );
  }
}

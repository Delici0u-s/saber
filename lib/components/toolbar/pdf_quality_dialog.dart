import 'package:material_ui/material_ui.dart';
import 'package:saber/data/editor/pdf_quality.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';

/// Chooses how sharp and how big one PDF export is: a preset, or custom
/// values (the export bar's *PDF+*).
class PdfQualityDialog extends StatefulWidget {
  const new({super.key});

  /// The quality chosen, or null if cancelled.
  static Future<PdfQuality?> show(BuildContext context) => showDialog(
    context: context,
    builder: (context) => const PdfQualityDialog(),
  );

  /// The shown name of the preset saved as [name].
  static String presetName(String name) {
    final strings = t.editor.pdfQuality;
    return switch (name) {
      'smallest' => strings.smallest,
      'best' => strings.best,
      _ => strings.small,
    };
  }

  @override
  State<PdfQualityDialog> createState() => _PdfQualityDialogState();
}

class _PdfQualityDialogState extends State<PdfQualityDialog> {
  /// Starts as the default (see [Stows.pdfQuality]).
  late var _quality = PdfQuality.named(stows.pdfQuality.value);

  @override
  Widget build(BuildContext context) {
    final strings = t.editor.pdfQuality;
    const ratio = PdfQuality.pixelRatioRange;
    const jpeg = PdfQuality.jpegQualityRange;
    // Lossless is one step past the best JPEG quality.
    final jpegValue = _quality.jpegQuality ?? jpeg.max + jpeg.step;
    return AlertDialog(
      title: Text(strings.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final MapEntry(key: name, value: preset)
                    in PdfQuality.presets.entries)
                  ChoiceChip(
                    label: Text(PdfQualityDialog.presetName(name)),
                    selected: _quality == preset,
                    onSelected: (_) => setState(() => _quality = preset),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '${strings.resolution}: '
              '${strings.dpi(dpi: _quality.dpi.round())}',
            ),
            Slider(
              value: _quality.pixelRatio.clamp(ratio.min, ratio.max),
              min: ratio.min,
              max: ratio.max,
              divisions: ((ratio.max - ratio.min) / ratio.step).round(),
              onChanged: (value) => setState(
                () => _quality = _quality.copyWith(pixelRatio: value),
              ),
            ),
            Text(
              '${strings.jpegQuality}: '
              '${_quality.jpegQuality?.toString() ?? strings.lossless}',
            ),
            Slider(
              value: jpegValue.toDouble(),
              min: jpeg.min.toDouble(),
              max: (jpeg.max + jpeg.step).toDouble(),
              divisions: (jpeg.max - jpeg.min) ~/ jpeg.step + 1,
              onChanged: (value) => setState(() {
                final quality = value.round();
                _quality = _quality.copyWith(
                  jpegQuality: () => quality > jpeg.max ? null : quality,
                );
              }),
            ),
            SwitchListTile(
              contentPadding: .zero,
              title: Text(strings.keepPictures),
              value: _quality.keepPictures,
              onChanged: (value) => setState(
                () => _quality = _quality.copyWith(keepPictures: value),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.common.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _quality),
          child: Text(strings.export),
        ),
      ],
    );
  }
}

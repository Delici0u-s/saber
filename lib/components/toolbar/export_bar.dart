import 'package:material_ui/material_ui.dart';
import 'package:saber/components/theming/adaptive_circular_progress_indicator.dart';
import 'package:saber/components/toolbar/pdf_quality_dialog.dart';
import 'package:saber/data/editor/pdf_quality.dart';
import 'package:saber/i18n/strings.g.dart';

class ExportBar extends StatefulWidget {
  const new({
    super.key,
    required this.axis,
    required this.toggleExportBar,
    required this.exportAsSba,
    required this.exportAsPdf,
    this.exportAsPdfWith,
    required this.exportAsPng,
  });

  final Axis axis;

  final VoidCallback toggleExportBar;

  final Future Function(BuildContext)? exportAsSba;
  final Future Function(BuildContext)? exportAsPdf;

  /// Exports a PDF as sharp as a [PdfQuality] chosen for it (*PDF+*).
  final Future Function(BuildContext, PdfQuality)? exportAsPdfWith;
  final Future Function(BuildContext)? exportAsPng;

  @override
  State<ExportBar> createState() => _ExportBarState();
}

class _ExportBarState extends State<ExportBar> {
  /// The current export function being executed.
  /// If this is null, no export is being executed.
  Future Function(BuildContext)? _currentlyExporting;

  /// What *PDF+* exports with, once chosen (see [_choosePdfQuality]).
  PdfQuality? _chosenQuality;

  /// *PDF+*'s export. (Tear-offs of it are equal, so its button shows it's
  /// exporting, see [_buttonChild].)
  Future _exportAsPdfChosen(BuildContext context) async {
    if (_chosenQuality case final quality?) {
      await widget.exportAsPdfWith?.call(context, quality);
    }
  }

  /// *PDF+*: asks how sharp, then exports (only then showing it's busy).
  VoidCallback? _choosePdfQuality(BuildContext context) {
    final export = _onPressed(_exportAsPdfChosen, context);
    if (export == null) return null;
    return () async {
      final quality = await PdfQualityDialog.show(context);
      if (quality == null || !mounted || !context.mounted) return;
      _chosenQuality = quality;
      export();
    };
  }

  void Function()? _onPressed(
    Future Function(BuildContext)? exportFunction,
    BuildContext context,
  ) {
    if (_currentlyExporting != null) return null;
    if (exportFunction == null) return null;
    return () {
      setState(() => _currentlyExporting = exportFunction);
      exportFunction(context).then((_) {
        widget.toggleExportBar();
        setState(() => _currentlyExporting = null);
      });
    };
  }

  Widget _buttonChild(
    Future Function(BuildContext)? exportFunction,
    String text,
  ) {
    if (exportFunction == null || _currentlyExporting != exportFunction) {
      return Text(text);
    } else {
      // if this is currently exporting, show a loading icon
      return AdaptiveCircularProgressIndicator.textStyled(alpha: 0.4);
    }
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      Text(t.editor.toolbar.exportAs),
      const SizedBox.square(dimension: 8),
      Builder(
        builder: (context) {
          return TextButton(
            onPressed: _onPressed(widget.exportAsSba, context),
            child: _buttonChild(widget.exportAsSba, 'SBA'),
          );
        },
      ),
      Builder(
        builder: (context) {
          return TextButton(
            onPressed: _onPressed(widget.exportAsPdf, context),
            child: _buttonChild(widget.exportAsPdf, 'PDF'),
          );
        },
      ),
      if (widget.exportAsPdfWith != null)
        Builder(
          builder: (context) {
            return TextButton(
              onPressed: _choosePdfQuality(context),
              child: _buttonChild(_exportAsPdfChosen, 'PDF+'),
            );
          },
        ),
      Builder(
        builder: (context) {
          return TextButton(
            onPressed: _onPressed(widget.exportAsPng, context),
            child: _buttonChild(widget.exportAsPng, 'PNG'),
          );
        },
      ),
    ];

    return Center(
      child: Padding(
        padding: const .all(8),
        child: SingleChildScrollView(
          scrollDirection: widget.axis,
          child: Flex(direction: widget.axis, children: children),
        ),
      ),
    );
  }
}

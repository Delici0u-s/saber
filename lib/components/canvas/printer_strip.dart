import 'package:material_ui/material_ui.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/printer_setup.dart';
import 'package:saber/data/prefs.dart';

/// Shades the part of a page of [pageSize] the printer set up won't print
/// (see [PrinterSetup.printedPart]), unless turned off
/// ([Stows.showPrinterStrip]). Only on screen: never exported.
class PrinterStrip extends StatelessWidget {
  const new({super.key, required this.pageSize});

  final Size pageSize;

  /// How dark the strip is over the page.
  static const opacity = 0.12;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([stows.printerSetup, stows.showPrinterStrip]),
    builder: (context, _) {
      final printed = stows.showPrinterStrip.value
          ? PrinterSetup.decode(stows.printerSetup.value)
                .printedPart(pageSize, EditorPage.mmToExactUnits)
          : null;
      if (printed == null) return const SizedBox.shrink();
      return IgnorePointer(
        child: CustomPaint(
          size: pageSize,
          painter: _StripPainter(
            printed: printed,
            color: ColorScheme.of(context).onSurface.withValues(alpha: opacity),
          ),
        ),
      );
    },
  );
}

class _StripPainter extends CustomPainter {
  const new({required this.printed, required this.color});

  final Rect printed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path.combine(
        .difference,
        Path()..addRect(Offset.zero & size),
        Path()..addRect(printed),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_StripPainter oldDelegate) =>
      oldDelegate.printed != printed || oldDelegate.color != color;
}

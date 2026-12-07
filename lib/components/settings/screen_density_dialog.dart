import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/number_field.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/screen_density.dart';
import 'package:saber/i18n/strings.g.dart';

/// Finds the screen's density ([Stows.screenDpi]) with a real ruler: it
/// shows a ruler at the density being tried, which a slider scales until
/// its marks match the real one; or the line can be measured and its
/// length typed in.
class ScreenDensityDialog extends StatefulWidget {
  const new({super.key});

  /// How far the slider goes either side of the density it starts from, as
  /// a fraction of it.
  static const slideRange = 0.25;

  /// The longest line shown, and the length it's a whole number of.
  static const maxLengthMm = 100.0, lengthStepMm = 10.0;

  /// How much − and + change the measured length.
  static const measuredStepMm = 0.5;

  /// Decimals a density is shown with.
  static const decimals = 1;

  @override
  State<ScreenDensityDialog> createState() => _ScreenDensityDialogState();
}

class _ScreenDensityDialogState extends State<ScreenDensityDialog> {
  /// The density the dialog started with, which the slider goes around.
  final start = ScreenDensity.logicalPixelsPerInch;

  /// The density the ruler is drawn at.
  late var dpi = start;

  /// What the line was measured as, in mm, or null if not (yet) measured.
  double? measured;

  /// The line's length in mm, as last laid out (see [lengthFor]).
  double lengthMm = ScreenDensityDialog.maxLengthMm;

  /// The line's length in mm at [dpi]: whole [lengthStepMm]s that fit in
  /// [width] logical pixels, at most [maxLengthMm].
  static double lengthFor(double dpi, double width) {
    final fits = width / (dpi / ScreenDensity.mmPerInch);
    const step = ScreenDensityDialog.lengthStepMm;
    return max(
      step,
      min(ScreenDensityDialog.maxLengthMm, (fits / step).floor() * step),
    );
  }

  /// The density to save: [dpi], corrected by [measured] for a line of
  /// [lengthMm] (longer than it should be means fewer pixels per mm).
  double result(double lengthMm) =>
      measured == null ? dpi : dpi * lengthMm / measured!;

  @override
  Widget build(BuildContext context) {
    final strings = t.settings.screenDensity;
    const range = ScreenDensityDialog.slideRange;
    // A plain [Dialog], as the ruler's length depends on the width there
    // is (an [AlertDialog] sizes itself to its content instead).
    return Dialog(
      child: Padding(
        padding: const .all(24),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final lengthMm = this.lengthMm = lengthFor(
              dpi,
              constraints.maxWidth,
            );
            // Scrolls on a short screen.
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                children: [
                  Text(
                    strings.measure,
                    style: TextTheme.of(context).headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  Text(strings.help),
                  const SizedBox(height: 16),
                  Align(
                    alignment: .centerLeft,
                    child: MmRuler(
                      lengthMm: lengthMm,
                      pixelsPerMm: dpi / ScreenDensity.mmPerInch,
                      color: ColorScheme.of(context).onSurface,
                      textStyle: TextTheme.of(context).labelSmall!,
                    ),
                  ),
                  Slider(
                    value: dpi,
                    min: start * (1 - range),
                    max: start * (1 + range),
                    label: formatNumber(dpi, ScreenDensityDialog.decimals),
                    onChanged: (value) => setState(() {
                      dpi = value;
                      measured = null;
                    }),
                  ),
                  NumberField(
                    label: strings.measured,
                    suffix: t.editor.rulerOptions.mm,
                    value: measured ?? lengthMm,
                    step: ScreenDensityDialog.measuredStepMm,
                    min: ScreenDensityDialog.measuredStepMm,
                    onChanged: (value) => setState(
                      () => measured = value > 0 && value != lengthMm
                          ? value
                          : null,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    strings.result(
                      dpi: formatNumber(
                        result(lengthMm),
                        ScreenDensityDialog.decimals,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  OverflowBar(
                    alignment: .end,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(t.common.cancel),
                      ),
                      TextButton(
                        onPressed: () {
                          stows.screenDpi.value = double.parse(
                            result(lengthMm)
                                .toStringAsFixed(ScreenDensityDialog.decimals),
                          );
                          Navigator.pop(context);
                        },
                        child: Text(t.common.done),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A ruler [lengthMm] long, marked every mm (longer every 5 and 10 mm,
/// labelled every 10).
class MmRuler extends StatelessWidget {
  const new({
    super.key,
    required this.lengthMm,
    required this.pixelsPerMm,
    required this.color,
    required this.textStyle,
  });

  final double lengthMm, pixelsPerMm;
  final Color color;
  final TextStyle textStyle;

  /// The longest mark, as a multiple of the label's height.
  static const _height = 1.5;

  @override
  Widget build(BuildContext context) {
    final labelHeight = (TextPainter(
      text: TextSpan(text: '0', style: textStyle),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout()).height;
    return CustomPaint(
      size: Size(lengthMm * pixelsPerMm, labelHeight * (1 + _height)),
      painter: _MmRulerPainter(
        lengthMm: lengthMm,
        pixelsPerMm: pixelsPerMm,
        color: color,
        textStyle: textStyle,
        textScaler: MediaQuery.textScalerOf(context),
        markHeight: labelHeight * _height,
      ),
    );
  }
}

class _MmRulerPainter extends CustomPainter {
  const new({
    required this.lengthMm,
    required this.pixelsPerMm,
    required this.color,
    required this.textStyle,
    required this.textScaler,
    required this.markHeight,
  });

  final double lengthMm, pixelsPerMm, markHeight;
  final Color color;
  final TextStyle textStyle;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    // The baseline the marks hang from.
    canvas.drawLine(.zero, Offset(size.width, 0), paint);
    for (var mm = 0; mm <= lengthMm; mm++) {
      final x = mm * pixelsPerMm;
      final length = mm % 10 == 0
          ? markHeight
          : mm % 5 == 0
          ? markHeight * 2 / 3
          : markHeight / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, length), paint);
      if (mm % 10 == 0) {
        final label = TextPainter(
          text: TextSpan(
            text: '${mm ~/ 10}',
            style: textStyle.copyWith(color: color),
          ),
          textDirection: TextDirection.ltr,
          textScaler: textScaler,
        )..layout();
        // Inside the ruler at its ends.
        final left = (x - label.width / 2).clamp(0.0, size.width - label.width);
        label.paint(canvas, Offset(left, markHeight));
      }
    }
  }

  @override
  bool shouldRepaint(_MmRulerPainter oldDelegate) =>
      lengthMm != oldDelegate.lengthMm ||
      pixelsPerMm != oldDelegate.pixelsPerMm ||
      markHeight != oldDelegate.markHeight ||
      color != oldDelegate.color ||
      textStyle != oldDelegate.textStyle ||
      textScaler != oldDelegate.textScaler;
}

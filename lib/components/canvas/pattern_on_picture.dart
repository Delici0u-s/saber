import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_canvas_background_painter.dart';
import 'package:saber/components/canvas/image/editor_image.dart';

/// The page's [pattern] drawn on top of a picture ([EditorImage.patternAbove])
/// [strength] strongly, where it lies on the page, inside the picture's box:
/// a box centred at [center] on a page of [pageSize], turned by [rotation].
class PatternOnPicture extends CustomPainter {
  const new({
    required this.pattern,
    required this.strength,
    required this.center,
    required this.rotation,
    required this.pageSize,
  });

  /// Draws the pattern alone, on nothing (see [InnerCanvas.patternPainter]).
  final CanvasBackgroundPainter pattern;
  final double strength;
  final Offset center;
  final double rotation;
  final Size pageSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0) return;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      // From the box onto the page.
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-rotation)
      ..translate(-center.dx, -center.dy)
      ..saveLayer(
        null,
        Paint()..color = Colors.black.withValues(alpha: strength),
      );
    pattern.paint(canvas, pageSize);
    canvas
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(PatternOnPicture oldDelegate) =>
      oldDelegate.strength != strength ||
      oldDelegate.center != center ||
      oldDelegate.rotation != rotation ||
      oldDelegate.pageSize != pageSize ||
      pattern.shouldRepaint(oldDelegate.pattern);
}

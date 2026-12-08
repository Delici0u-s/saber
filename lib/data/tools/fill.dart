import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:sbn/tool_id.dart';

/// Fills closed shapes (see [Stroke.fill]) with [color], [opacity] see-
/// through: tapping inside one fills it, tapping it again with the same
/// colour takes the fill away (see [filled]).
class Fill extends Tool {
  new _();

  static final currentFill = Fill._();

  @override
  ToolId get toolId => .fill;

  static const icon = Icons.format_color_fill;

  /// The colour shapes are filled with, as picked in the colour bar.
  Color get color => Color(stows.lastFillColor.value);
  set color(Color color) => stows.lastFillColor.value = color.toARGB32();

  /// How opaque the fill is, from 0 to 1, on top of [color]'s own opacity.
  double get opacity => stows.lastFillOpacity.value;
  set opacity(double opacity) => stows.lastFillOpacity.value = opacity;

  /// [color] with [opacity], as saved in [Stroke.fill].
  Color get fillColor => color.withValues(alpha: color.a * opacity);

  /// The shape on [page] filled by tapping [point]: the smallest closed one
  /// around it, or null if there's none. Tape isn't filled.
  static Stroke? shapeAt(EditorPage page, Offset point) {
    Stroke? smallest;
    var smallestArea = double.infinity;
    for (final stroke in page.strokes) {
      if (stroke.isTape) continue;
      final path = stroke.fillPath;
      if (path == null || !path.contains(point)) continue;
      final area = _area(StrokeShape.of(stroke)!.outline(stroke.options.size));
      if (area < smallestArea) {
        smallest = stroke;
        smallestArea = area;
      }
    }
    return smallest;
  }

  /// [stroke] filled with [fillColor], or without its fill if it already
  /// has that one: a new stroke, to swap for [stroke] (so it can be undone).
  Stroke filled(Stroke stroke) {
    final fill = stroke.fill == fillColor ? null : fillColor;
    // A rectangle or circle from before shapes could be edited becomes one
    // that can be, which saves its fill.
    final copy = stroke.shape == null
        ? Pen.shapeStroke(stroke, StrokeShape.of(stroke)!)
        : stroke.copy();
    return copy..fill = fill;
  }

  /// The area inside [polygon].
  static double _area(List<Offset> polygon) {
    var twice = 0.0;
    for (var i = 0; i < polygon.length; i++) {
      final a = polygon[i], b = polygon[(i + 1) % polygon.length];
      twice += a.dx * b.dy - b.dx * a.dy;
    }
    return max(twice, -twice) / 2;
  }
}

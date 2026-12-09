import 'dart:async';

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/line_style.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/data/tools/scribble_erase.dart';
import 'package:saber/data/tools/tool_tabs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:sbn/tool_id.dart';
import 'package:stow_plain/stow_plain.dart';

/// Called when a pen's option is changed in its options (e.g. by
/// [SizePicker]), [done] once the change is finished (e.g. a slider let go).
typedef PenChanged = void Function({required bool done});

class Pen extends Tool {
  @protected
  @visibleForTesting
  new({
    required this.name,
    required this.sizeMin,
    required this.sizeMax,
    required this.sizeStep,
    required this.icon,
    required this.options,
    required this.pressureEnabled,
    required this.color,
    required this.toolId,
    this.lineStyleStow,
    this.lineGapStow,
    this.opacityStow,
  });

  new fountainPen()
    : name = t.editor.pens.fountainPen,
      sizeMin = 1,
      sizeMax = 25,
      sizeStep = 1,
      icon = fountainPenIcon,
      options = stows.lastFountainPenOptions.value,
      pressureEnabled = true,
      color = Color(stows.lastFountainPenColor.value),
      toolId = .fountainPen,
      lineStyleStow = stows.lastFountainPenLineStyle,
      lineGapStow = stows.lastFountainPenLineGap,
      opacityStow = stows.lastFountainPenOpacity;

  new ballpointPen()
    : name = t.editor.pens.ballpointPen,
      sizeMin = 1,
      sizeMax = 25,
      sizeStep = 1,
      icon = ballpointPenIcon,
      options = stows.lastBallpointPenOptions.value,
      pressureEnabled = false,
      color = Color(stows.lastBallpointPenColor.value),
      toolId = .ballpointPen,
      lineStyleStow = stows.lastBallpointPenLineStyle,
      lineGapStow = stows.lastBallpointPenLineGap,
      opacityStow = stows.lastBallpointPenOpacity;

  final String name;
  final double sizeMin, sizeMax, sizeStep;
  late final int sizeStepsBetweenMinAndMax = ((sizeMax - sizeMin) / sizeStep)
      .round();
  final Object icon;

  @override
  final ToolId toolId;

  static const fountainPenIcon = FontAwesomeIcons.penFancy;
  static const ballpointPenIcon = FontAwesomeIcons.pen;

  static Stroke? currentStroke;
  Color color;
  bool pressureEnabled;
  StrokeOptions options;

  /// Where this pen's [lineStyle] is saved,
  /// or null if this pen only draws solid lines.
  final PlainStow<String>? lineStyleStow;

  /// How this pen's strokes are drawn along their length.
  LineStyle get lineStyle => .fromJson(lineStyleStow?.value);
  set lineStyle(LineStyle lineStyle) => lineStyleStow?.value = lineStyle.name;

  /// Where this pen's [lineGap] is saved, or null if it only draws solid
  /// lines (or always with the usual gaps).
  final PlainStow<double>? lineGapStow;

  /// How much longer than usual the gaps in [lineStyle] are (see
  /// [Stroke.lineGap]).
  double get lineGap => lineGapStow?.value ?? LineStyle.defaultGap;
  set lineGap(double lineGap) => lineGapStow?.value = lineGap;

  /// Where this pen's [opacity] is saved,
  /// or null if this pen's strokes are as opaque as its [color].
  final PlainStow<double>? opacityStow;

  /// How opaque this pen's strokes are, from 0 to 1, on top of [color]'s
  /// own opacity (e.g. the highlighter's).
  double get opacity => opacityStow?.value ?? 1;
  set opacity(double opacity) => opacityStow?.value = opacity;

  static var _currentPen = Pen.fountainPen();
  static Pen get currentPen => _currentPen;
  static set currentPen(Pen currentPen) {
    assert(
      currentPen is! Highlighter,
      'Use Highlighter.currentHighlighter instead',
    );
    assert(currentPen is! Pencil, 'Use Pencil.currentPencil instead');
    _currentPen = currentPen;
  }

  static final log = Logger('Pen');

  /// The shape recognized in [currentStroke], previewed while drawing and
  /// applied when the stroke ends. Set by the shape pen, or by holding any
  /// other pen still for [Stows.holdToShapeDelay] ("hold to shape").
  static StrokeShape? detectedShape;

  /// The stroke as drawn, when [onDragEnd] made it into a shape (so undo can
  /// go back to it), or null.
  static Stroke? drawnStroke;

  /// The shape recognized by holding still, and where the pen was held:
  /// moving on before lifting the pen adjusts it (see [_adjustHeldShape]).
  static (StrokeShape, Offset)? _heldShape;

  /// Called when [detectedShape] changes while the pen isn't moving,
  /// so the preview can be redrawn.
  static VoidCallback? onDetectedShapeChanged;

  /// Whether holding this pen still turns the stroke into a shape.
  @protected
  bool get holdsToShape => true;

  /// Whether scribbling over strokes with this pen erases them (see
  /// [ScribbleErase] and [Stows.scribbleToErase]): only writing pens, not
  /// ones that cover things up (highlighter, tape) or draw shapes.
  bool get erasesByScribbling => true;

  /// Whether the stroke being drawn is a scribble that will erase (see
  /// [erasesByScribbling]): holding it still keeps it as ink rather than
  /// turning it into a shape.
  bool _isScribbling(Stroke stroke) =>
      erasesByScribbling &&
      stows.scribbleToErase.value &&
      ScribbleErase.isScribble(stroke.pointVectors, stroke.options.size);

  /// The tool the strokes drawn are saved as, usually this one.
  ToolId get strokeToolId => toolId;

  /// Whether the stroke being drawn (or the last one, once lifted) was held
  /// still for [holdDelay] without becoming a shape: it's kept as ink, not
  /// taken as a scribble to erase (see [ScribbleErase]).
  static var heldStill = false;

  /// Called when the pen has been [heldStill].
  static VoidCallback? onHeldStill;

  /// How long the pen is held still for [detectedShape] or [heldStill]:
  /// [Stows.holdToShapeDelay], or its default if hold to shape is off.
  static Duration get holdDelay {
    final delay = stows.holdToShapeDelay.value;
    return Duration(
      milliseconds: delay >= 0 ? delay : stows.holdToShapeDelay.defaultValue,
    );
  }

  static Timer? _holdTimer;

  /// Where the pen has been held since the hold timer started.
  static Offset? _holdPosition;

  /// Restarts the hold-to-shape timer unless the pen stayed within the stroke
  /// width of where it's held. Moving again cancels a recognized shape.
  void _watchForHold(Offset position) {
    if (heldStill) return;
    if (_heldShape != null) return _adjustHeldShape(position);

    final holdPosition = _holdPosition;
    if (holdPosition != null &&
        (position - holdPosition).distance <= options.size) {
      return;
    }

    if (detectedShape != null) {
      detectedShape = null;
      onDetectedShapeChanged?.call();
    }
    _holdPosition = position;
    _holdTimer?.cancel();
    _holdTimer = Timer(holdDelay, () {
      final stroke = currentStroke;
      if (stroke == null) return;
      if (holdsToShape &&
          stows.holdToShapeDelay.value >= 0 &&
          !_isScribbling(stroke)) {
        final shape = stroke.detectShape();
        if (shape != null) {
          detectedShape = shape;
          _heldShape = (shape, position);
          onDetectedShapeChanged?.call();
          return;
        }
      }
      heldStill = true;
      onHeldStill?.call();
    });
  }

  static void _stopWatchingForHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _holdPosition = null;
    _heldShape = null;
  }

  /// Stretches and turns the shape recognized by holding still so the point
  /// where the pen was held follows it to [position], around the shape's
  /// anchor furthest from there (like dragging a corner).
  static void _adjustHeldShape(Offset position) {
    final (shape, heldAt) = _heldShape!;
    final pivot = shape.anchors.reduce(
      (a, b) => (a - heldAt).distance >= (b - heldAt).distance ? a : b,
    );
    final from = heldAt - pivot, to = position - pivot;
    final lengthSquared = from.dx * from.dx + from.dy * from.dy;
    if (lengthSquared == 0) return;
    // Multiplying by to / from, as complex numbers.
    final real = (to.dx * from.dx + to.dy * from.dy) / lengthSquared;
    final imaginary = (to.dy * from.dx - to.dx * from.dy) / lengthSquared;
    detectedShape = shape.map((point) {
      final d = point - pivot;
      return pivot +
          Offset(
            d.dx * real - d.dy * imaginary,
            d.dx * imaginary + d.dy * real,
          );
    });
    onDetectedShapeChanged?.call();
  }

  void onDragStart(
    Offset position,
    EditorPage page,
    int pageIndex,
    double? pressure,
  ) {
    _stopWatchingForHold();
    detectedShape = null;
    heldStill = false;
    currentStroke = Stroke(
      color: color.withValues(alpha: color.a * opacity),
      pressureEnabled: pressureEnabled,
      options: options.copyWith(isComplete: false),
      pageIndex: pageIndex,
      page: page,
      toolId: strokeToolId,
      lineStyle: lineStyle,
      lineGap: lineGap,
    );
    onDragUpdate(position, pressure);
  }

  void onDragUpdate(Offset position, double? pressure) {
    // A shape held into shape follows the pen instead of the ink.
    if (_heldShape == null) currentStroke?.addPoint(position, pressure);
    _watchForHold(position);
  }

  Stroke? onDragEnd() {
    _stopWatchingForHold();
    // As a shape pen: the shape it's recognised as, unless held into one
    // already or scribbled out.
    if (detectedShape == null && ToolTabs.drawsShapes(this)) {
      if (currentStroke case final stroke? when !_isScribbling(stroke)) {
        detectedShape = stroke.detectShape();
      }
    }
    final shape = detectedShape;
    detectedShape = null;

    final stroke = currentStroke;
    currentStroke = null;
    drawnStroke = shape == null ? null : stroke;
    if (stroke == null) return null;

    stroke
      ..options.isComplete = true
      ..markPolygonNeedsUpdating();
    return shape == null ? stroke : toShape(stroke, shape);
  }

  /// Replaces [rawStroke] with the recognized [shape] (one that can be
  /// edited as a shape, see [StrokeShape]), keeping the stroke's color,
  /// options, tool and line style.
  static Stroke toShape(Stroke rawStroke, StrokeShape shape) {
    log.info('Detected ${shape.runtimeType}');
    return shapeStroke(rawStroke, shape);
  }

  /// Whether [restyle] makes strokes look drawn with this pen. Not with
  /// tape, which covers things up, or shape tools, which draw differently.
  bool get restylesStrokes => true;

  /// [stroke] as if drawn with this pen: its kind (e.g. pencil), size, line
  /// style and opacity, keeping its colour, points and shape. Null if this
  /// pen doesn't restyle strokes (see [restylesStrokes]).
  Stroke? restyle(Stroke stroke) {
    if (!restylesStrokes) return null;
    return stroke.restyled(
      toolId: strokeToolId,
      pressureEnabled: pressureEnabled,
      options: options.copyWith(isComplete: true),
      color: stroke.color.withValues(alpha: color.a * opacity),
      lineStyle: lineStyle,
      lineGap: lineGap,
    );
  }

  /// A stroke along [shape], like [stroke] (its colour, options, tool, line
  /// style and tape), e.g. [stroke] reshaped.
  static Stroke shapeStroke(Stroke stroke, StrokeShape shape) =>
      Stroke(
          color: stroke.color,
          pressureEnabled: stroke.pressureEnabled,
          options: stroke.options.copyWith(),
          pageIndex: stroke.pageIndex,
          page: stroke.page,
          toolId: stroke.toolId,
          lineStyle: stroke.lineStyle,
          lineGap: stroke.lineGap,
          isTape: stroke.isTape,
        )
        ..fill = stroke.fill
        ..setShape(shape);

  /// The default stroke options.
  ///
  /// Note that these are different to the default options in [StrokeOptions]
  /// e.g. [StrokeOptions.defaultSize] for historical reasons
  /// (i.e. [StrokeOptions.toJson] does not include default values.)
  static final defaultOptions = StrokeOptions(size: 5);

  static StrokeOptions get fountainPenOptions => defaultOptions.copyWith();
  static StrokeOptions get ballpointPenOptions => defaultOptions.copyWith();
  static StrokeOptions get highlighterOptions =>
      defaultOptions.copyWith(size: 50);
  static StrokeOptions get pencilOptions => defaultOptions.copyWith(
    streamline: 0.1,
    start: StrokeEndOptions.start(taperEnabled: true, customTaper: 1),
    end: StrokeEndOptions.end(taperEnabled: true, customTaper: 1),
  );
}

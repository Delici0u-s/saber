import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onyxsdk_pen/onyxsdk_pen.dart';
import 'package:saber/components/canvas/_canvas_painter.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/components/canvas/printer_strip.dart';
import 'package:saber/components/canvas/select_result.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:sbn/tool_id.dart';

class Canvas extends StatelessWidget {
  const new({
    super.key,
    required this.path,
    required this.page,
    required this.pageIndex,
    required this.textEditing,
    required this.coreInfo,
    required this.currentStroke,
    required this.currentStrokeDetectedShape,
    required this.currentSelection,
    required this.setAsBackground,
    required this.currentTool,
    required this.currentScale,
    this.view,
    this.placeholder = false,
    this.overlay,
  });

  final String path;
  final EditorPage page;
  final int pageIndex;

  final bool textEditing;
  final EditorCoreInfo coreInfo;
  final Stroke? currentStroke;
  final StrokeShape? currentStrokeDetectedShape;
  final SelectResult? currentSelection;

  final void Function(EditorImage image)? setAsBackground;

  final Tool currentTool;
  final double currentScale;

  /// See [InnerCanvas.view].
  final Listenable? view;
  final bool placeholder;

  /// Builds what's shown over the page, in its coordinates (e.g. a
  /// [Positioned]), given how many screen pixels a page unit takes up.
  final Widget Function(double screenScale)? overlay;

  OnyxStrokeStyle _getOnyxTool(Tool currentTool) {
    if (placeholder) return OnyxStrokeStyle.pen;
    switch (currentTool.toolId) {
      case ToolId.fountainPen:
        return OnyxStrokeStyle.brush;
      case ToolId.ballpointPen:
        return OnyxStrokeStyle.pen;
      case ToolId.highlighter:
        return OnyxStrokeStyle.marker;
      case ToolId.pencil:
        return OnyxStrokeStyle.pencil;
      case ToolId.shapePen:
        return OnyxStrokeStyle.disabled;
      case ToolId.eraser:
        return OnyxStrokeStyle.disabled;
      case ToolId.select:
        return OnyxStrokeStyle.pen;
      case ToolId.laserPointer:
        return OnyxStrokeStyle.pen;
      default:
        return OnyxStrokeStyle.disabled;
    }
  }

  Color _getOnyxColor() {
    if (currentTool is Pen) {
      return (currentTool as Pen).color;
    } else {
      return Colors.black;
    }
  }

  double _getOnyxWidth() {
    if (currentTool is Pen) {
      final baseSize = (currentTool as Pen).options.size * currentScale;
      if ((currentTool as Pen).pressureEnabled) {
        return baseSize;
      } else {
        return baseSize * 2;
      }
    } else {
      return 3;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          _build(context, screenScale: currentScale * _fitScale(constraints)),
    );
  }

  /// How much the page is scaled to fit [constraints] (see [FittedBox]).
  double _fitScale(BoxConstraints constraints) {
    final fits = [
      constraints.maxWidth / page.size.width,
      constraints.maxHeight / page.size.height,
    ].where((fit) => fit.isFinite);
    return fits.isEmpty ? 1 : fits.reduce(min);
  }

  Widget _build(BuildContext context, {required double screenScale}) {
    return Center(
      child: FittedBox(
        child: DecoratedBox(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: 0.1,
                ), // dark regardless of theme
                blurRadius: 10,
                spreadRadius: 2,
              ),
            ],
          ),
          child: !placeholder
              ? SizedBox(
                  width: page.size.width,
                  height: page.size.height,
                  child: OnyxSdkPenArea(
                    refreshDelay: const Duration(seconds: 1),
                    strokeStyle: _getOnyxTool(currentTool),
                    strokeColor: _getOnyxColor(),
                    strokeWidth: _getOnyxWidth(),
                    child: Stack(
                      children: [
                        InnerCanvas(
                          key: page.innerCanvasKey,
                          pageIndex: pageIndex,
                          redrawPageListenable: page,
                          width: page.size.width,
                          height: page.size.height,
                          textEditing: textEditing,
                          coreInfo: coreInfo,
                          currentStroke: currentStroke,
                          currentStrokeDetectedShape:
                              currentStrokeDetectedShape,
                          currentSelection: currentSelection,
                          setAsBackground: setAsBackground,
                          currentToolIsSelect:
                              currentTool.toolId == ToolId.select,
                          currentScale: currentScale,
                          screenScale: screenScale,
                          view: view,
                        ),
                        Positioned.fill(
                          child: PrinterStrip(pageSize: page.size),
                        ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _HoverOutlinePainter(
                                  page.hoverOutline,
                                  color: InnerCanvas.pageColorIn(
                                    context,
                                    ColorScheme.of(context).primary,
                                  ),
                                  screenScale: screenScale,
                                ),
                              ),
                            ),
                          ),
                        ),
                        ?overlay?.call(screenScale),
                      ],
                    ),
                  ),
                )
              : SizedBox(width: page.size.width, height: page.size.height),
        ),
      ),
    );
  }
}

/// Paints [EditorPage.hoverOutline], repainting only when it changes.
class _HoverOutlinePainter extends CustomPainter {
  new(this.outline, {required this.color, required this.screenScale})
    : super(repaint: outline);

  final ValueListenable<({Offset center, double radius})?> outline;
  final Color color;
  final double screenScale;

  @override
  void paint(ui.Canvas canvas, Size size) {
    final outline = this.outline.value;
    if (outline == null) return;
    CanvasPainter.paintToolOutline(
      canvas,
      outline,
      color: color,
      screenScale: screenScale,
    );
  }

  @override
  bool shouldRepaint(_HoverOutlinePainter oldDelegate) =>
      outline != oldDelegate.outline ||
      color != oldDelegate.color ||
      screenScale != oldDelegate.screenScale;
}

import 'dart:math';

import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_canvas_background_painter.dart';
import 'package:saber/components/canvas/canvas_image_dialog.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/pattern_on_picture.dart';
import 'package:saber/components/theming/adaptive_alert_dialog.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';

class CanvasImage extends StatefulHookWidget {
  new({
    required this.filePath,
    required this.image,
    this.overrideBoxFit,
    required this.pageSize,
    required this.setAsBackground,
    this.isBackground = false,
    this.pattern,
    this.readOnly = false,
    this.selected = false,
  }) : super(key: Key('CanvasImage$filePath/${image.id}'));

  /// The path to the note that this image is in.
  final String filePath;
  final EditorImage image;
  final BoxFit? overrideBoxFit;
  final Size pageSize;
  final void Function(EditorImage image)? setAsBackground;
  final bool isBackground;

  /// The page's pattern alone, drawn on top as strongly as
  /// [EditorImage.patternAbove] says (see [PatternOnPicture]).
  final CanvasBackgroundPainter? pattern;
  final bool readOnly;
  final bool selected;

  /// Shows [image]'s options (e.g. to crop it, or make it the page's
  /// background with [setAsBackground]), redrawing it with [redraw] when
  /// they change it.
  static Future<void> showOptions(
    BuildContext context, {
    required String filePath,
    required EditorImage image,
    required VoidCallback redraw,
    required void Function(EditorImage image)? setAsBackground,
  }) => showDialog(
    context: context,
    builder: (context) => AdaptiveAlertDialog(
      title: Text(t.editor.imageOptions.title),
      content: CanvasImageDialog(
        filePath: filePath,
        image: image,
        redrawImage: redraw,
        isBackground: false,
        toggleAsBackground: () => setAsBackground?.call(image),
      ),
      actions: const [],
    ),
  );

  /// The minimum size of the interactive area for the image.
  static double minInteractiveSize = 50;

  /// The minimum size of the image itself, inside of the interactive area.
  static double minImageSize = 10;

  /// How much of a picture stays on its page when it's dragged: this
  /// fraction of the page's shorter side.
  static const keptOnPageFraction = 0.05;

  static double _keptOnPage(Size pageSize) =>
      min(pageSize.width, pageSize.height) * keptOnPageFraction;

  /// Where a picture at [rect] may be dragged to on a page of [pageSize]:
  /// at least [keptOnPageFraction] of it stays on the page, and up and
  /// down its middle may also go that far past the edge, so dropping it
  /// there moves it onto the page above or below (see
  /// [EditorImage.onMoveImage]).
  static Rect dragBounds(Rect rect, Size pageSize) {
    final kept = _keptOnPage(pageSize);
    return Rect.fromLTWH(
      rect.left.clamp(kept - rect.width, pageSize.width - kept).toDouble(),
      rect.top
          .clamp(
            min(kept - rect.height, -rect.height / 2 - kept),
            max(
              pageSize.height - kept,
              pageSize.height - rect.height / 2 + kept,
            ),
          )
          .toDouble(),
      rect.width,
      rect.height,
    );
  }

  /// [rect] moved back so at least [keptOnPageFraction] of it is on a page
  /// of [pageSize], e.g. when there's no page to drop it onto.
  static Rect keptOnPage(Rect rect, Size pageSize) {
    final kept = _keptOnPage(pageSize);
    return Rect.fromLTWH(
      rect.left.clamp(kept - rect.width, pageSize.width - kept).toDouble(),
      rect.top.clamp(kept - rect.height, pageSize.height - kept).toDouble(),
      rect.width,
      rect.height,
    );
  }

  @override
  State<CanvasImage> createState() => _CanvasImageState();
}

class _CanvasImageState extends State<CanvasImage> {
  Brightness imageBrightness = .light;

  @override
  void initState() {
    widget.image.loadIn();
    // Moved and resized as a selection, like ink (see [SelectionBox]).
    widget.image.newImage = false;
    super.initState();
  }

  @override
  void didUpdateWidget(CanvasImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // e.g. the note was reloaded and this is the same image's new version
    if (widget.image != oldWidget.image) {
      oldWidget.image.loadOut();
      widget.image.loadIn();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);

    useListenable(widget.image);

    final currentBrightness = widget.image.invertible
        ? Theme.brightnessOf(context)
        : Brightness.light;

    if (stows.editorAutoInvert.value && currentBrightness != imageBrightness) {
      imageBrightness = currentBrightness;
    }

    final Widget unpositioned = IgnorePointer(
      ignoring: widget.readOnly,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            // A tap selects it (see [Select.selectAt]).
            onLongPress: showModal,
            onSecondaryTap: showModal,
            child: Center(
              // Turned around its middle (a background never is).
              child: Transform.rotate(
                angle: widget.isBackground ? 0 : widget.image.rotation,
                child: CustomPaint(
                  foregroundPainter: switch (widget.pattern) {
                    final pattern? when widget.image.patternAbove > 0 =>
                      PatternOnPicture(
                        pattern: pattern,
                        strength: widget.image.patternAbove,
                        center: widget.isBackground
                            ? (Offset.zero & widget.pageSize).center
                            : widget.image.dstRect.center,
                        rotation: widget.isBackground
                            ? 0
                            : widget.image.rotation,
                        pageSize: widget.pageSize,
                      ),
                    _ => null,
                  },
                  child: Opacity(
                    opacity: widget.image.opacity,
                    child: SizedBox(
                      width: widget.isBackground
                          ? widget.pageSize.width
                          : max(
                              widget.image.dstRect.width,
                              CanvasImage.minImageSize,
                            ),
                      height: widget.isBackground
                          ? widget.pageSize.height
                          : max(
                              widget.image.dstRect.height,
                              CanvasImage.minImageSize,
                            ),
                      child: RotatedBox(
                        quarterTurns: widget.image.quarterTurns,
                        child: SizedOverflowBox(
                          size: widget.image.srcRect.size,
                          child: Transform.translate(
                            offset: -widget.image.srcRect.topLeft,
                            child: widget.image.buildImageWidget(
                              context: context,
                              overrideBoxFit: widget.overrideBoxFit,
                              isBackground: widget.isBackground,
                              invert: imageBrightness == .dark,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.selected) // tint image if selected
            // Not in the way of a long press for its options.
            IgnorePointer(
              child: ColoredBox(
                color: colorScheme.primary.withValues(alpha: 0.5),
              ),
            ),
        ],
      ),
    );

    if (widget.isBackground) {
      return AnimatedPositioned(
        duration: const Duration(milliseconds: 300),
        curve: Curves.fastLinearToSlowEaseIn,
        left: 0,
        top: 0,
        right: 0,
        bottom: 0,
        child: unpositioned,
      );
    }
    return AnimatedPositioned(
      // no animation if it's selected (and so being moved)
      duration: widget.selected
          ? Duration.zero
          : const Duration(milliseconds: 300),
      curve: Curves.fastLinearToSlowEaseIn,

      left: widget.image.dstRect.left,
      top: widget.image.dstRect.top,
      width: max(widget.image.dstRect.width, CanvasImage.minInteractiveSize),
      height: max(widget.image.dstRect.height, CanvasImage.minInteractiveSize),

      child: unpositioned,
    );
  }

  @override
  void dispose() {
    widget.image.loadOut();
    super.dispose();
  }

  void showModal() => CanvasImage.showOptions(
    context,
    filePath: widget.filePath,
    image: widget.image,
    redraw: () => setState(() {}),
    setAsBackground: widget.setAsBackground,
  );
}

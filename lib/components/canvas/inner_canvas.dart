import 'package:defer_pointer/defer_pointer.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_canvas_background_painter.dart';
import 'package:saber/components/canvas/_canvas_painter.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/canvas_image.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/select_result.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/printer_setup.dart';
import 'package:saber/data/extensions/color_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:sbn/canvas_background_pattern.dart';
import 'package:sbn/quill_styles.dart';

class InnerCanvas extends StatefulWidget {
  const new({
    super.key,
    required this.pageIndex,
    this.redrawPageListenable,
    required this.width,
    required this.height,
    this.showPageIndicator = true,
    this.textEditing = false,
    required this.coreInfo,
    required this.currentStroke,
    required this.currentStrokeDetectedShape,
    required this.currentSelection,
    this.setAsBackground,
    this.onRenderObjectChange,
    required this.currentToolIsSelect,
    required this.currentScale,
    this.screenScale,
    this.view,
  });

  final int pageIndex;
  final Listenable? redrawPageListenable;
  final double width;
  final double height;
  final bool showPageIndicator;
  final bool textEditing;
  final EditorCoreInfo coreInfo;
  final Stroke? currentStroke;
  final StrokeShape? currentStrokeDetectedShape;
  final SelectResult? currentSelection;
  final void Function(EditorImage image)? setAsBackground;
  final ValueChanged<RenderObject>? onRenderObjectChange;

  final bool currentToolIsSelect;

  final double currentScale;

  /// See [CanvasPainter.screenScale].
  final double? screenScale;

  /// Notifies when the page moves or zooms on screen (e.g. the view's
  /// transformation), so the pattern is lined up with the screen's pixels
  /// again (see [CanvasBackgroundPainter.onScreen]); null to draw it as is.
  final Listenable? view;

  static const defaultBackgroundColor = Color(0xFFFCFCFC);

  /// Whether pages are drawn inverted (dark) in [context].
  static bool invertIn(BuildContext context) =>
      stows.editorAutoInvert.value && Theme.of(context).brightness == .dark;

  /// Paints [page]'s background: its colour and [coreInfo]'s pattern, or
  /// white under a background image.
  /// With [screenScale] (how many logical pixels a page unit is shown as),
  /// the pattern is drawn for the screen (see
  /// [CanvasBackgroundPainter.pixelsPerUnit]).
  static CanvasBackgroundPainter backgroundPainter(
    BuildContext context,
    EditorCoreInfo coreInfo,
    EditorPage page, {
    double? screenScale,
    ({double scale, Offset origin})? Function()? onScreen,
    Listenable? repaint,
  }) {
    final colorScheme = ColorScheme.of(context);
    return backgroundPainterWith(
      coreInfo,
      page,
      invert: invertIn(context),
      primaryColor: pageColorIn(context, colorScheme.primary),
      secondaryColor: pageColorIn(context, colorScheme.secondary),
      pixelsPerUnit: screenScale == null
          ? null
          : screenScale * MediaQuery.devicePixelRatioOf(context),
      onScreen: onScreen,
      repaint: repaint,
    );
  }

  /// [backgroundPainter] with its colours given (e.g. for exports). With
  /// [patternOnly], just the pattern, on nothing, even under a background
  /// image (to draw on top of pictures, see [EditorImage.patternAbove]).
  static CanvasBackgroundPainter backgroundPainterWith(
    EditorCoreInfo coreInfo,
    EditorPage page, {
    required bool invert,
    required Color primaryColor,
    required Color secondaryColor,
    bool patternOnly = false,
    double? pixelsPerUnit,
    ({double scale, Offset origin})? Function()? onScreen,
    Listenable? repaint,
  }) {
    final hasImage = page.backgroundImage != null;
    final pattern = coreInfo.patternOf(page);
    return CanvasBackgroundPainter(
      invert: invert,
      backgroundColor: patternOnly
          ? Colors.transparent
          : hasImage
          ? Colors.white
          : coreInfo.backgroundColor ?? defaultBackgroundColor,
      backgroundPattern: hasImage && !patternOnly
          ? CanvasBackgroundPattern.none
          : pattern.pattern,
      lineHeight: pattern.lineHeight,
      lineThickness: pattern.lineThickness,
      patternLayout: pattern.layout,
      primaryColor: primaryColor,
      secondaryColor: secondaryColor,
      pixelsPerUnit: pixelsPerUnit,
      onScreen: onScreen,
      repaint: repaint,
    );
  }

  /// Where [box] is on screen in device pixels (see
  /// [CanvasBackgroundPainter.onScreen]): null if it isn't laid out, or is
  /// turned or stretched.
  static ({double scale, Offset origin})? onScreenOf(
    RenderBox? box,
    double devicePixelRatio,
  ) {
    if (box == null || !box.attached || !box.hasSize) return null;
    final transform = box.getTransformTo(null);
    final scale = transform.entry(0, 0);
    if (transform.entry(0, 1) != 0 ||
        transform.entry(1, 0) != 0 ||
        transform.entry(1, 1) != scale) {
      return null;
    }
    return (
      scale: scale * devicePixelRatio,
      origin:
          Offset(transform.entry(0, 3), transform.entry(1, 3)) *
          devicePixelRatio,
    );
  }

  /// [backgroundPainter]'s pattern alone (see [backgroundPainterWith]).
  static CanvasBackgroundPainter patternPainter(
    BuildContext context,
    EditorCoreInfo coreInfo,
    EditorPage page,
  ) {
    final colorScheme = ColorScheme.of(context);
    return backgroundPainterWith(
      coreInfo,
      page,
      invert: invertIn(context),
      primaryColor: pageColorIn(context, colorScheme.primary),
      secondaryColor: pageColorIn(context, colorScheme.secondary),
      patternOnly: true,
    );
  }

  /// [color] (from the theme) as drawn on a page: in dark mode, a page that
  /// isn't inverted stays light, so the colour is inverted to stand out on it.
  static Color pageColorIn(BuildContext context, Color color) =>
      color.withInversion(
        !stows.editorAutoInvert.value && Theme.of(context).brightness == .dark,
      );

  @override
  State<InnerCanvas> createState() => _InnerCanvasState();
}

class _InnerCanvasState extends State<InnerCanvas> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final invert = InnerCanvas.invertIn(context);
    final primaryColor = InnerCanvas.pageColorIn(context, colorScheme.primary);

    if (widget.coreInfo.pages.isEmpty) {
      return SizedBox(width: widget.width, height: widget.height);
    }

    final page = widget.coreInfo.pages[widget.pageIndex];
    // Drawn on top of pictures that ask for it.
    final pattern = InnerCanvas.patternPainter(context, widget.coreInfo, page);
    // Typed text lines up with this page's pattern.
    final lineHeight = widget.coreInfo.patternOf(page).lineHeight;

    final quillEditor = widget.coreInfo.pages.isNotEmpty
        ? QuillEditor(
            controller:
                widget.coreInfo.pages[widget.pageIndex].quill.controller,
            config: QuillEditorConfig(
              customStyles: SaberQuillStyles.get(
                invert: invert,
                secondary: colorScheme.secondary,
                lineHeight: lineHeight,
              ),
              scrollable: false,
              autoFocus: false,
              expands: true,
              placeholder: widget.textEditing
                  ? t.editor.quill.typeSomething
                  : null,
              showCursor: true,
              keyboardAppearance: invert ? .dark : .light,
              padding: .only(
                top: lineHeight * 1.2,
                left: lineHeight * 0.5,
                right: lineHeight * 0.5,
                bottom: lineHeight * 0.5,
              ),
              showCodeBlockLineNumbers: false,
            ),
            scrollController: ScrollController(),
            focusNode: widget.coreInfo.pages[widget.pageIndex].quill.focusNode,
          )
        : null;

    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    return RepaintBoundary(
      child: CustomPaint(
        foregroundPainter: CanvasPainter(
          repaint: widget.redrawPageListenable,
          invert: invert,
          strokes: page.strokes,
          laserStrokes: page.laserStrokes,
          currentStroke: widget.currentStroke,
          currentSelection: widget.currentSelection,
          primaryColor: primaryColor,
          page: page,
          showPageIndicator: widget.showPageIndicator,
          printedPart:
              (widget.coreInfo.printingOn ??
                      PrinterSetup.decode(stows.printerSetup.value))
                  .printedPart(page.size, EditorPage.mmToExactUnits),
          pageIndex: widget.pageIndex,
          totalPages: widget.coreInfo.pages.length,
          currentScale: widget.currentScale,
          screenScale: widget.screenScale,
          defaultTextStyle: theme.textTheme.bodyMedium!,
        ),
        isComplex: true,
        willChange: true,
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: DeferredPointerHandler(
            child: Stack(
              children: [
                // The paper and pattern, on their own layer: drawn again
                // as the view moves (to stay on whole pixels) without
                // drawing the ink again.
                Positioned.fill(
                  child: RepaintBoundary(
                    child: Builder(
                      builder: (paper) => CustomPaint(
                        painter: InnerCanvas.backgroundPainter(
                          context,
                          widget.coreInfo,
                          page,
                          screenScale: widget.screenScale,
                          onScreen: widget.view == null
                              ? null
                              : () => InnerCanvas.onScreenOf(
                                  paper.findRenderObject() as RenderBox?,
                                  devicePixelRatio,
                                ),
                          repaint: widget.view,
                        ),
                      ),
                    ),
                  ),
                ),
                if (page.backgroundImage != null)
                  CanvasImage(
                    filePath: widget.coreInfo.filePath,
                    image: page.backgroundImage!,
                    pageSize: Size(widget.width, widget.height),
                    setAsBackground: null,
                    isBackground: true,
                    pattern: pattern,
                    readOnly: true,
                  ),
                Positioned(
                  top: 0,
                  left: 0,
                  width: widget.width,
                  height: widget.height,
                  child: IgnorePointer(
                    ignoring: widget.coreInfo.readOnly || !widget.textEditing,
                    child: quillEditor,
                  ),
                ),
                for (int i = 0; i < page.images.length; i++)
                  CanvasImage(
                    filePath: widget.coreInfo.filePath,
                    image: page.images[i],
                    pageSize: Size(widget.width, widget.height),
                    setAsBackground: widget.setAsBackground,
                    pattern: pattern,
                    readOnly:
                        widget.coreInfo.readOnly || !widget.currentToolIsSelect,
                    selected:
                        widget.currentSelection?.images.contains(
                          page.images[i],
                        ) ??
                        false,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

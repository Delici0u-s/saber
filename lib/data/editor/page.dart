import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show FragmentShader;

import 'package:flutter_quill/flutter_quill.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/components/canvas/pencil_shader.dart';
import 'package:saber/data/editor/editor_exporter.dart';
import 'package:saber/data/editor/page_pattern.dart';
import 'package:saber/data/tools/laser_pointer.dart';
import 'package:sbn/has_size.dart';

typedef CanvasKey = GlobalKey<State<InnerCanvas>>;

class EditorPage extends ChangeNotifier implements HasSize {
  static const double defaultWidth = 1000;
  static const double defaultHeight = defaultWidth * 1.4;
  static const defaultSize = Size(defaultWidth, defaultHeight);
  static const _defaultArea = defaultWidth * defaultHeight;

  /// Adjusts the given dimensions to have roughly the same area as [defaultSize].
  static Size normalizePageSize(double width, double height) {
    final prospectiveArea = width * height;
    if (prospectiveArea <= 0 || !prospectiveArea.isFinite) return defaultSize;

    final sf = sqrt(_defaultArea / prospectiveArea);
    return Size(width * sf, height * sf);
  }

  /// The physical width that [defaultWidth] stands for: an A4 page.
  static const defaultWidthMm = 210.0;

  /// Paper widths in mm that "real size" zoom can show a default page at,
  /// see [Stows.realSizeWidthMm].
  static const paperWidthsMm = {
    'A5': 148.0,
    'B5': 176.0,
    'A4': defaultWidthMm,
    'Letter': 215.9,
    'A3': 297.0,
  };

  /// The name of [widthMm] in [paperWidthsMm], or the width in mm.
  static String paperName(double widthMm) =>
      paperWidthsMm.entries
          .where((paper) => paper.value == widthMm)
          .firstOrNull
          ?.key ??
      '${widthMm.toStringAsFixed(0)} mm';

  /// Converts page units to millimetres on a default-sized page.
  static double unitsToMm(num units) => units * defaultWidthMm / defaultWidth;

  /// Converts millimetres to whole page units on a default-sized page.
  static int mmToUnits(double mm) => mmToExactUnits(mm).round();

  /// Converts millimetres to page units on a default-sized page.
  static double mmToExactUnits(double mm) => mm * defaultWidth / defaultWidthMm;

  /// Changes when the page is turned (see [EditorState.rotatePage]).
  @override
  Size size;

  /// The area the eraser covers while erasing on this page,
  /// so the canvas can outline it. Null when not erasing.
  ({Offset center, double radius})? eraserOutline;

  /// The size of the tool where the pen or mouse hovers over this page, so
  /// the canvas can outline it (on its own layer, without redrawing the
  /// page). Null when not hovering here.
  final hoverOutline = ValueNotifier<({Offset center, double radius})?>(null);

  /// The key of this page's canvas, see [takeOverCanvasOf].
  CanvasKey get innerCanvasKey => _innerCanvasKey;
  var _innerCanvasKey = CanvasKey();

  /// Shows this page in [other]'s canvas instead of a new one, so a reloaded
  /// page updates what's on screen (e.g. a rendered PDF) instead of drawing
  /// it again from scratch. [other] must no longer be shown.
  void takeOverCanvasOf(EditorPage other) {
    _innerCanvasKey = other._innerCanvasKey;
    _renderBox = null;
  }

  RenderBox? _renderBox;
  RenderBox? get renderBox {
    return _renderBox ??=
        innerCanvasKey.currentState?.context.findRenderObject() as RenderBox?;
  }

  var _isRendered = false;
  bool get isRendered => _isRendered;
  set isRendered(bool isRendered) {
    if (isRendered == _isRendered) return;
    _isRendered = isRendered;

    // reset renderBox as renderObject has changed
    _renderBox = null;
  }

  FragmentShader get pencilShader => _pencilShader ??= PencilShader.create();
  FragmentShader? _pencilShader;

  final List<Stroke> strokes;
  final List<LaserStroke> laserStrokes;

  /// The strokes the stroke being drawn would erase if lifted now (see
  /// [ScribbleErase]), shown faded while it's drawn. Not saved.
  Set<Stroke> strokesToBeErased = const {};
  final List<EditorImage> images;
  final QuillStruct quill;

  EditorImage? backgroundImage;

  /// This page's own pattern, or null for the note's (see
  /// [EditorCoreInfo.patternOf]). Older versions show the note's.
  PagePattern? pattern;

  bool get isEmpty =>
      strokes.isEmpty &&
      images.isEmpty &&
      quill.controller.document.isEmpty() &&
      backgroundImage == null;
  bool get isNotEmpty => !isEmpty;

  /// The height of the canvas cropped to the content.
  double previewHeight({required int lineHeight}) {
    // avoid dividing by zero (this should never happen)
    assert(size.height != 0);
    assert(size.width != 0);
    if (size.height == 0 || size.width == 0) {
      return 0;
    }

    // if we have a background image, show full height
    if (backgroundImage != null) {
      return size.height;
    }

    /// The maximum y value of any stroke, image, or text.
    double maxY = 0;
    for (final stroke in strokes) {
      maxY = max(maxY, stroke.maxY);
    }
    for (final image in images) {
      maxY = max(maxY, image.dstRect.bottom);
    }
    if (!quill.controller.document.isEmpty()) {
      // this does not account for text that wraps to the next line
      final int linesOfText = quill.controller.document
          .toPlainText()
          .split('\n')
          .length;
      maxY = max(maxY, linesOfText * lineHeight * 1.5); // ×1.5 fudge factor
    }

    /// The uncropped height of the page.
    /// In lots of cases, this is [Editor.defaultHeight].
    final fullHeight = size.height;

    /// The height of the canvas (cropped),
    /// adjusted to be between 10% and 100% of the full height.
    final croppedHeight = min(fullHeight, max(maxY, 0) + (0.1 * fullHeight));

    return croppedHeight;
  }

  new({
    Size? size,
    double? width,
    double? height,
    List<Stroke>? strokes,
    List<EditorImage>? images,
    QuillStruct? quill,
    this.backgroundImage,
    this.pattern,
  }) : assert(
         (size == null) || (width == null && height == null),
         "size and width/height shouldn't both be specified",
       ),
       size = size ?? Size(width ?? defaultWidth, height ?? defaultHeight),
       strokes = strokes ?? [],
       laserStrokes = [],
       images = images ?? [],
       quill =
           quill ??
           QuillStruct(
             controller: QuillController.basic(),
             focusNode: FocusNode(debugLabel: 'Quill Focus Node'),
           );

  factory fromJson(
    Map<String, dynamic> json, {
    required List<Uint8List>? inlineAssets,
    required bool readOnly,
    required int fileVersion,
    required String sbnPath,
    required AssetCache assetCache,
    required PagePattern notePattern,
  }) {
    final size = Size(json['w'] ?? defaultWidth, json['h'] ?? defaultHeight);
    return EditorPage(
      size: size,
      strokes: parseStrokesJson(
        json['s'] as List?,
        page: HasSize(size),
        onlyFirstPage: false,
        fileVersion: fileVersion,
      ),
      images: parseImagesJson(
        json['i'] as List?,
        inlineAssets: inlineAssets,
        isThumbnail: readOnly,
        onlyFirstPage: false,
        sbnPath: sbnPath,
        assetCache: assetCache,
      ),
      quill: QuillStruct(
        controller: json['q'] != null
            ? QuillController(
                document: Document.fromJson(json['q'] as List),
                selection: const TextSelection.collapsed(offset: 0),
              )
            : QuillController.basic(),
        focusNode: FocusNode(debugLabel: 'Quill Focus Node'),
      ),
      backgroundImage: json['b'] != null
          ? parseImageJson(
              json['b'],
              inlineAssets: inlineAssets,
              isThumbnail: false,
              sbnPath: sbnPath,
              assetCache: assetCache,
            )
          : null,
      pattern: switch (json[patternKey]) {
        final Map pattern => PagePattern.fromJson(
          Map<String, dynamic>.from(pattern),
          fallback: notePattern,
        ),
        _ => null,
      },
    );
  }

  /// Where [pattern] is saved in the page's JSON.
  static const patternKey = 'pt';

  Map<String, dynamic> toJson(OrderedAssetCache assets) => {
    'w': size.width,
    'h': size.height,
    if (strokes.isNotEmpty)
      's': strokes.map((stroke) => stroke.toJson()).toList(),
    if (images.isNotEmpty)
      'i': images.map((image) => image.toJson(assets)).toList(),
    if (!quill.controller.document.isEmpty())
      'q': quill.controller.document.toDelta().toJson(),
    if (backgroundImage != null) 'b': backgroundImage?.toJson(assets),
    if (pattern case final pattern?) patternKey: pattern.toJson(),
  };

  /// Compares two strokes by pen type, then highlighter color.
  static int compareStrokes(Stroke a, Stroke b) {
    final penTypeComparison = a.toolId.id.compareTo(b.toolId.id);
    if (penTypeComparison != 0) return penTypeComparison;
    if (a.toolId != .highlighter) return 0;
    return a.color.toARGB32().compareTo(b.color.toARGB32());
  }

  /// Inserts a stroke, while keeping the strokes sorted by
  /// [compareStrokes].
  void insertStroke(Stroke newStroke) {
    int index = 0;
    for (final stroke in strokes) {
      if (compareStrokes(stroke, newStroke) > 0) {
        break; // this stroke comes after the new stroke
      }
      index++;
    }
    strokes.insert(index, newStroke);
  }

  /// Sorts the strokes by [compareStrokes].
  void sortStrokes() => strokes.sort(compareStrokes);

  static List<Stroke> parseStrokesJson(
    List<dynamic>? strokes, {
    required HasSize page,
    required bool onlyFirstPage,
    required int fileVersion,
  }) => (strokes ?? [])
      .map((dynamic stroke) {
        final map = stroke as Map<String, dynamic>;
        final pageIndex = map['i'] ?? 0;
        if (onlyFirstPage && pageIndex > 0) return null;
        return Stroke.fromJson(
          map,
          fileVersion: fileVersion,
          pageIndex: pageIndex,
          page: page,
        );
      })
      .where((element) => element != null)
      .cast<Stroke>()
      .toList();

  static List<EditorImage> parseImagesJson(
    List<dynamic>? images, {
    required List<Uint8List>? inlineAssets,
    required bool isThumbnail,
    required bool onlyFirstPage,
    required String sbnPath,
    required AssetCache assetCache,
  }) =>
      images
          ?.cast<Map<String, dynamic>>()
          .map((Map<String, dynamic> image) {
            if (onlyFirstPage && image['i'] > 0) return null;
            return parseImageJson(
              image,
              inlineAssets: inlineAssets,
              isThumbnail: isThumbnail,
              sbnPath: sbnPath,
              assetCache: assetCache,
            );
          })
          .where((element) => element != null)
          .cast<EditorImage>()
          .toList() ??
      [];

  static EditorImage parseImageJson(
    Map<String, dynamic> json, {
    required List<Uint8List>? inlineAssets,
    required bool isThumbnail,
    required String sbnPath,
    required AssetCache assetCache,
  }) => EditorImage.fromJson(
    json,
    inlineAssets: inlineAssets,
    isThumbnail: isThumbnail,
    sbnPath: sbnPath,
    assetCache: assetCache,
  );

  /// Triggers a redraw of the strokes. If you need to redraw images,
  /// call [setState] instead.
  void redrawStrokes() {
    notifyListeners();
  }

  /// Updates the `pageIndex` fields of this page's strokes/images.
  void updatePageIndex(int pageIndex) {
    for (final stroke in strokes) stroke.pageIndex = pageIndex;
    for (final stroke in laserStrokes) stroke.pageIndex = pageIndex;
    for (final image in images) image.pageIndex = pageIndex;
    backgroundImage?.pageIndex = pageIndex;
  }

  @override
  void dispose() {
    hoverOutline.dispose();
    quill.dispose();
    _pencilShader?.dispose();
    isRendered = false;
    for (final image in images) {
      image.dispose();
    }
    backgroundImage?.dispose();
    super.dispose();
  }

  /// [cloneForRasterization] creates some new resources that need to be
  /// disposed, but it also contains some resources from the original page
  /// that should not be disposed since they are still in use.
  ///
  /// Call this method instead of [dispose] to dispose only the resources
  /// exclusive to the cloned page.
  void disposeClonedData() {
    quill.dispose();
    _pencilShader?.dispose();
    isRendered = false;
    super.dispose();
  }

  EditorPage copyWith({
    Size? size,
    List<Stroke>? strokes,
    List<EditorImage>? images,
    QuillStruct? quill,
    EditorImage? backgroundImage,
  }) => EditorPage(
    size: size ?? this.size,
    strokes: strokes ?? this.strokes,
    images: images ?? this.images,
    quill: quill ?? this.quill,
    backgroundImage: backgroundImage ?? this.backgroundImage,
    pattern: pattern,
  );

  /// Clones this page for use in a screenshot.
  ///
  /// Avoids bugs caused by the quill editor being attached to multiple
  /// contexts, and filters out strokes that shouldn't be rasterized.
  ///
  /// Make sure to call [disposeClonedData] on the returned page when
  /// you're done with it.
  EditorPage cloneForRasterization({bool rasterizeAllStrokes = false}) {
    return copyWith(
      strokes: rasterizeAllStrokes
          ? strokes
          : strokes.where(EditorExporter.shouldRasterizeStroke).toList(),
      quill: quill.cloneForScreenshot(),
    );
  }
}

class QuillStruct {
  final QuillController controller;
  late final FocusNode focusNode;
  StreamSubscription? changeSubscription;

  new({required this.controller, required this.focusNode});

  void dispose() {
    changeSubscription?.cancel();
    focusNode.dispose();
    controller.dispose();
  }

  QuillStruct cloneForScreenshot() => QuillStruct(
    controller: QuillController(
      document: Document.fromDelta(controller.document.toDelta()),
      selection: const TextSelection.collapsed(offset: 0),
    ),
    focusNode: FocusNode(debugLabel: 'Screenshot Quill Focus Node'),
  );
}

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_quill/flutter_quill.dart';
import 'package:image/image.dart' as im;
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
// The PDF's own value types, to add a setting the package doesn't offer
// (see [_StrokeAdjusted]).
// ignore: implementation_imports
import 'package:pdf/src/priv.dart' show PdfBool, PdfDict, PdfIndirect;
import 'package:pdf/widgets.dart' as pw;
import 'package:pool/pool.dart';
import 'package:saber/components/canvas/_canvas_background_painter.dart';
import 'package:saber/components/canvas/_circle_stroke.dart';
import 'package:saber/components/canvas/_rectangle_stroke.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/canvas_preview.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/pdf_quality.dart';
import 'package:saber/data/editor/printer_setup.dart';
import 'package:saber/data/is_this_a_test.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:screenshot/screenshot.dart';

abstract class EditorExporter {
  static final log = Logger('EditorExporter');

  /// Most* strokes can be drawn to the PDF canvas as vector graphics.
  /// This function returns true if [stroke] is one of those strokes.
  ///
  /// Strokes that can't be drawn as vector graphics include:
  /// - Highlighter strokes, because PDFs don't support transparency
  /// - Pencil strokes, which need a special shader to look correct
  static bool shouldRasterizeStroke(Stroke stroke) {
    return stroke.toolId == .highlighter || stroke.toolId == .pencil;
  }

  /// The indices of [coreInfo]'s pages with ink or pictures (on the page)
  /// where [printer] won't print (see [PrinterSetup.printedPart]).
  static List<int> pagesWithUnprinted(
    EditorCoreInfo coreInfo,
    PrinterSetup printer,
  ) => [
    for (final (index, page) in coreInfo.pages.indexed)
      if (printer.printedPart(page.size, EditorPage.mmToExactUnits)
          case final printed?)
        if ([
          for (final stroke in page.strokes) stroke.lowQualityPath.getBounds(),
          for (final image in page.images) image.bounds,
        ].any((bounds) {
          // Only what's on the page shows at all.
          final shown = bounds.intersect(Offset.zero & page.size);
          if (shown.width < 0 || shown.height < 0) return false;
          return !printed.contains(shown.topLeft) ||
              !printed.contains(shown.bottomRight);
        }))
          index,
  ];

  /// A picture is kept as it is unless it has this much more resolution than
  /// [PdfQuality.pixelRatio] needs.
  static const _resizeSlack = 1.25;

  /// The note as a PDF: each page's background, pattern, highlighter and
  /// pens as shapes, its pictures as their own files, and only what can't
  /// be drawn as shapes (pencil, typed text, a background picture) as
  /// pixels, cut to where they are, as sharp as [quality] says (by default,
  /// as set in [Stows.pdfQuality]).
  static Future<pw.Document> generatePdf(
    EditorCoreInfo coreInfo,
    BuildContext context, {
    PdfQuality? quality,
  }) async {
    if (coreInfo.pages.isNotEmpty && coreInfo.pages.last.isEmpty) {
      // don't export the empty last page
      coreInfo = coreInfo.copyWith(
        pages: coreInfo.pages.toList()..removeLast(),
      );
    }

    // The pattern as it should print on the printer set up.
    coreInfo = coreInfo.copyWith(
      printingOn: PrinterSetup.decode(stows.printerSetup.value),
    );
    quality ??= PdfQuality.named(stows.pdfQuality.value);

    final pool = Pool((Platform.numberOfProcessors ~/ 2).clamp(1, 4));
    final parts = await Future.wait(
      List.generate(
        coreInfo.pages.length,
        (pageIndex) => pool.withResource(
          () => _pageParts(coreInfo, pageIndex, quality: quality!),
        ),
      ),
    );

    // Drawn bigger about its middle by as much as the printer shrinks it, so
    // what's printed prints true to size (see [PrinterSetup.pageMagnify]).
    final magnify = coreInfo.printingOn?.pageMagnify ?? 1;
    final theme = EditorExporterTheme.theme.colorScheme;
    final pdf = pw.Document();
    // Millimetre paper as pictures (see [_paperPicture]), each made once for
    // all the pages it's alike on.
    final paperPictures = <Object, Future<PdfImage>>{};

    for (final (pageIndex, part) in parts.indexed) {
      final page = coreInfo.pages[pageIndex];
      final pageSize = page.size;
      final backgroundColor = PdfColor.fromInt(
        (page.backgroundImage != null
                ? Colors.white
                : coreInfo.backgroundColor ??
                      InnerCanvas.defaultBackgroundColor)
            .toARGB32(),
      ).flatten();
      final background = InnerCanvas.backgroundPainterWith(
        coreInfo,
        page,
        invert: false,
        primaryColor: theme.primary,
        secondaryColor: theme.secondary,
      );
      final pattern = InnerCanvas.backgroundPainterWith(
        coreInfo,
        page,
        invert: false,
        primaryColor: theme.primary,
        secondaryColor: theme.secondary,
        patternOnly: true,
      );
      final patternOfPage = coreInfo.patternOf(page);
      final paper = background.backgroundPattern == .millimetre
          ? await paperPictures.putIfAbsent(
              (pageSize, patternOfPage, backgroundColor, 'paper'),
              () => _paperPicture(
                pdf.document,
                background,
                pageSize,
                quality!.pixelRatio,
                opaque: true,
              ),
            )
          : null;
      final patternAbovePictures =
          pattern.backgroundPattern == .millimetre &&
              [
                ?page.backgroundImage,
                ...page.images,
              ].any((image) => image.patternAbove > 0)
          ? await paperPictures.putIfAbsent(
              (pageSize, patternOfPage, 'pattern only'),
              () => _paperPicture(
                pdf.document,
                pattern,
                pageSize,
                quality!.pixelRatio,
                opaque: false,
              ),
            )
          : null;

      // The pattern on top of [images] that ask for it, each inside its box
      // ([wholePage] for a background).
      pw.Widget patternOn(
        Iterable<EditorImage> images, {
        bool wholePage = false,
      }) => pw.Positioned.fill(
        child: pw.CustomPaint(
          painter: (graphics, size) {
            for (final image in images) {
              if (image.patternAbove <= 0) continue;
              _paintPatternOn(
                graphics,
                pageSize,
                pattern,
                wholePage
                    ? [
                        Offset.zero,
                        pageSize.topRight(.zero),
                        pageSize.bottomRight(.zero),
                        pageSize.bottomLeft(.zero),
                      ]
                    : _corners(image.dstRect, image.rotation),
                image.patternAbove,
                picture: patternAbovePictures,
              );
            }
          },
        ),
      );

      pw.Widget placed(Rect rect, pw.Widget child, {double rotation = 0}) =>
          pw.Positioned(
            left: rect.left,
            top: rect.top,
            child: pw.SizedBox(
              width: rect.width,
              height: rect.height,
              // Clockwise on the page is the other way in PDF coordinates.
              child: rotation == 0
                  ? child
                  : pw.Transform.rotate(angle: -rotation, child: child),
            ),
          );
      pw.Widget layer(_Layer layer, PdfDocument document) => placed(
        layer.rect,
        pw.Image(switch (layer.pixels) {
          (image: final image?, jpegs: _) => pw.ImageImage(image),
          (image: null, jpegs: final jpegs!) => pw.ImageProxy(
            _withMask(document, jpegs),
          ),
        }, fit: .fill),
      );

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat(pageSize.width, pageSize.height),
          build: (pw.Context context) {
            final content = pw.SizedBox(
              width: pageSize.width,
              height: pageSize.height,
              child: pw.Stack(
                children: [
                  pw.Positioned.fill(
                    child: pw.CustomPaint(
                      painter: (graphics, size) => paper != null
                          ? graphics.drawImage(
                              paper,
                              0,
                              0,
                              pageSize.width,
                              pageSize.height,
                            )
                          : _paintBackground(
                              graphics,
                              pageSize,
                              background,
                              backgroundColor,
                            ),
                    ),
                  ),
                  if (part.under case final under?)
                    layer(under, context.document),
                  patternOn([?page.backgroundImage], wholePage: true),
                  patternOn(part.drawnPictures),
                  for (final picture in part.pictures) ...[
                    placed(
                      picture.rect,
                      picture.widget,
                      rotation: picture.rotation,
                    ),
                    patternOn([picture.image]),
                  ],
                  pw.Positioned.fill(
                    child: pw.CustomPaint(
                      painter: (graphics, size) => _paintFills(graphics, page),
                    ),
                  ),
                  pw.Positioned.fill(
                    child: pw.CustomPaint(
                      painter: (graphics, size) =>
                          _paintHighlighter(graphics, page),
                    ),
                  ),
                  if (part.pencil case final pencil?)
                    layer(pencil, context.document),
                  pw.Positioned.fill(
                    child: pw.CustomPaint(
                      painter: (graphics, size) =>
                          _paintPens(graphics, page, backgroundColor),
                    ),
                  ),
                ],
              ),
            );
            return pw.ClipRect(
              child: magnify == 1
                  ? content
                  : pw.Transform.scale(scale: magnify, child: content),
            );
          },
        ),
      );
    }

    return pdf;
  }

  /// What of page [pageIndex] goes in the PDF as pixels or as its own
  /// files (see [generatePdf]).
  static Future<_PageParts> _pageParts(
    EditorCoreInfo coreInfo,
    int pageIndex, {
    required PdfQuality quality,
  }) async {
    final pixelRatio = quality.pixelRatio;
    final page = coreInfo.pages[pageIndex];
    final pictures = <_Picture>[];
    final drawnPictures = <EditorImage>[];
    for (final image in page.images) {
      final picture = await _embedded(image, quality: quality);
      if (picture != null) {
        pictures.add(picture);
      } else {
        drawnPictures.add(image);
      }
    }
    final pencil = [
      for (final stroke in page.strokes)
        if (stroke.toolId == .pencil) stroke,
    ];
    final withText = !page.quill.controller.document.isEmpty();
    final indicator = stows.printPageIndicators.value;
    return (
      under:
          page.backgroundImage != null ||
              withText ||
              drawnPictures.isNotEmpty ||
              indicator
          ? await _layer(
              coreInfo,
              pageIndex,
              pixelRatio: pixelRatio,
              images: drawnPictures,
              withText: withText,
              withBackgroundImage: true,
              withIndicator: indicator,
            )
          : null,
      drawnPictures: drawnPictures,
      pictures: pictures,
      pencil: pencil.isNotEmpty
          ? await _layer(
              coreInfo,
              pageIndex,
              pixelRatio: pixelRatio,
              strokes: pencil,
              jpegQuality: quality.jpegQuality,
            )
          : null,
    );
  }

  /// [image] as its own file in the PDF, or null if it has to be drawn as
  /// pixels (e.g. cropped, turned a quarter, or a PDF page). Without
  /// [keepPictures], bigger than [pixelRatio] needs is made smaller.
  static Future<_Picture?> _embedded(
    EditorImage image, {
    required PdfQuality quality,
  }) async {
    final pixelRatio = quality.pixelRatio;
    final whole =
        image.srcRect.isEmpty ||
        image.srcRect == Offset.zero & image.naturalSize;
    if (!whole || image.quarterTurns != 0) return null;
    try {
      final pw.Widget widget;
      switch (image) {
        case final SvgEditorImage svg:
          widget = pw.SvgImage(svg: await svg.svgText(), fit: .fill);
        case final PngEditorImage png:
          final bytes = await png.fileBytes();
          if (bytes == null) return null;
          final pictureQuality =
              quality.jpegQuality ?? PdfQuality.losslessPictureQuality;
          final fitted = quality.keepPictures
              ? bytes
              : await Isolate.run(
                  () => _smallerPicture(
                    bytes,
                    Size(
                      image.dstRect.width * pixelRatio,
                      image.dstRect.height * pixelRatio,
                    ),
                    pictureQuality,
                  ),
                );
          widget = pw.Image(pw.MemoryImage(fitted), fit: .fill);
        default:
          return null;
      }
      return (
        widget: image.opacity == 1
            ? widget
            : pw.Opacity(opacity: image.opacity, child: widget),
        rect: image.dstRect,
        rotation: image.rotation,
        image: image,
      );
    } on Object catch (e) {
      log.warning('Picture drawn as pixels instead: $e');
      return null;
    }
  }

  /// [bytes] (a picture's file) as it is if it's a JPEG or PNG with no more
  /// than about [size] pixels, else made that size (a JPEG stays one).
  static Uint8List _smallerPicture(Uint8List bytes, Size size, int quality) {
    final isJpeg = bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8;
    final isPng = bytes.length > 4 && bytes[0] == 0x89 && bytes[1] == 0x50;
    final decoded = im.decodeImage(bytes);
    if (decoded == null) return bytes;
    final tooBig =
        decoded.width > size.width * _resizeSlack &&
        decoded.height > size.height * _resizeSlack;
    if (!tooBig && (isJpeg || isPng)) return bytes;
    final fitted = tooBig
        ? im.copyResize(
            decoded,
            width: size.width.ceil(),
            height: size.height.ceil(),
            interpolation: .average,
          )
        : decoded;
    return isJpeg
        ? im.encodeJpg(fitted, quality: quality)
        : im.encodePng(fitted);
  }

  /// Page [pageIndex] of [coreInfo] with only [strokes], [images], its typed
  /// text ([withText]), its background picture ([withBackgroundImage]) and
  /// its number ([withIndicator]), on nothing (no colour or pattern), as
  /// pixels cut to where something is; null if nothing is.
  static Future<_Layer?> _layer(
    EditorCoreInfo coreInfo,
    int pageIndex, {
    required double pixelRatio,
    List<Stroke> strokes = const [],
    List<EditorImage> images = const [],
    bool withText = false,
    bool withBackgroundImage = false,
    bool withIndicator = false,
    int? jpegQuality,
  }) async {
    final page = coreInfo.pages[pageIndex];
    final layerPage = EditorPage(
      size: page.size,
      strokes: strokes,
      images: images,
      quill: withText ? page.quill.cloneForScreenshot() : null,
      backgroundImage: withBackgroundImage ? page.backgroundImage : null,
      pattern: coreInfo.patternOf(page).copyWith(pattern: .none),
    );
    final ui.Image screenshot;
    try {
      screenshot = await _screenshot(
        coreInfo: coreInfo.copyWith(backgroundColor: Colors.transparent),
        pageIndex: pageIndex,
        page: layerPage,
        pixelRatio: pixelRatio,
        showPageIndicator: withIndicator,
      );
    } finally {
      layerPage.disposeClonedData();
    }
    final bytes = (await screenshot.toByteData(format: .rawStraightRgba))!;
    final width = screenshot.width, height = screenshot.height;
    screenshot.dispose();
    final cut = await Isolate.run(
      () => _cut(bytes, width, height, jpegQuality),
    );
    if (cut == null) return null;
    final (:pixels, :drawn) = cut;
    return (
      pixels: pixels,
      rect: Rect.fromLTWH(
        drawn.left * page.size.width / width,
        drawn.top * page.size.height / height,
        drawn.width * page.size.width / width,
        drawn.height * page.size.height / height,
      ),
    );
  }

  /// [jpegs]' colour, see-through as its mask says. (A mask must be grey,
  /// which JPEGs from `package:image` never are, so it's kept lossless.)
  static PdfImage _withMask(PdfDocument document, _Jpegs jpegs) {
    final color = PdfImage.jpeg(document, image: jpegs.color);
    // The see-through part of an image that's black where it isn't; the
    // black image itself is left out of the file.
    final masked = PdfImage.fromImage(document, image: jpegs.mask)
      ..inUse = false;
    return color..params['/SMask'] = masked.params['/SMask']!;
  }

  /// The [width]×[height] RGBA [bytes] cut to where something is (as
  /// [_Jpegs] at [jpegQuality], if given), or null if nothing is.
  static ({_Pixels pixels, _Area drawn})? _cut(
    ByteData bytes,
    int width,
    int height,
    int? jpegQuality,
  ) {
    final whole = im.Image.fromBytes(
      width: width,
      height: height,
      bytes: bytes.buffer,
      order: im.ChannelOrder.rgba,
    );
    final drawn = _drawnArea(whole);
    if (drawn == null) return null;
    final image = im.copyCrop(
      whole,
      x: drawn.left,
      y: drawn.top,
      width: drawn.width,
      height: drawn.height,
    );
    if (jpegQuality == null) {
      return (pixels: (image: image, jpegs: null), drawn: drawn);
    }
    // Where nothing is, the colour of what is, so the JPEG doesn't smear
    // a dark fringe round the strokes.
    var r = 0, g = 0, b = 0, count = 0;
    for (final pixel in image) {
      if (pixel.a == 0) continue;
      r += pixel.r.toInt();
      g += pixel.g.toInt();
      b += pixel.b.toInt();
      count++;
    }
    final color = im.Image(width: image.width, height: image.height);
    final mask = im.Image(
      width: image.width,
      height: image.height,
      numChannels: 4,
    );
    for (final pixel in image) {
      final a = pixel.a.toInt();
      if (a == 0) {
        color.setPixelRgb(pixel.x, pixel.y, r ~/ count, g ~/ count, b ~/ count);
      } else {
        color.setPixelRgb(pixel.x, pixel.y, pixel.r, pixel.g, pixel.b);
      }
      mask.setPixelRgba(pixel.x, pixel.y, 0, 0, 0, a);
    }
    return (
      pixels: (
        image: null,
        jpegs: (color: im.encodeJpg(color, quality: jpegQuality), mask: mask),
      ),
      drawn: drawn,
    );
  }

  /// The pixels of [image] that aren't see-through, or null if none.
  static _Area? _drawnArea(im.Image image) {
    var left = image.width, top = image.height, right = -1, bottom = -1;
    for (final pixel in image) {
      if (pixel.a == 0) continue;
      if (pixel.x < left) left = pixel.x;
      if (pixel.x > right) right = pixel.x;
      if (pixel.y < top) top = pixel.y;
      if (pixel.y > bottom) bottom = pixel.y;
    }
    if (right < 0) return null;
    return (
      left: left,
      top: top,
      width: right - left + 1,
      height: bottom - top + 1,
    );
  }

  /// [painter]'s paper (and pattern) on a page of [pageSize], as a picture
  /// of [pixelRatio] pixels per page unit: [opaque], or just the pattern,
  /// see-through. For millimetre paper, whose lines are thinner than a
  /// viewer's pixel or a printer's dot at most sizes: drawn as lines, each
  /// would be shown a whole pixel or dot wide, too heavy and unevenly
  /// placed; a picture keeps every line as strong as it is at any size.
  /// Smoothly scaled, so no viewer or printer leaves out a line.
  static Future<PdfImage> _paperPicture(
    PdfDocument document,
    CanvasBackgroundPainter painter,
    Size pageSize,
    double pixelRatio, {
    required bool opaque,
  }) async {
    final width = (pageSize.width * pixelRatio).ceil();
    final height = (pageSize.height * pixelRatio).ceil();
    final recorder = ui.PictureRecorder();
    painter.paint(
      Canvas(recorder)..scale(width / pageSize.width, height / pageSize.height),
      pageSize,
    );
    final picture = recorder.endRecording();
    final drawn = await picture.toImage(width, height);
    picture.dispose();
    final rgba = (await drawn.toByteData(format: .rawStraightRgba))!;
    drawn.dispose();
    final pixels = opaque
        ? await Isolate.run(() => _withoutAlpha(rgba))
        : rgba.buffer.asUint8List(rgba.offsetInBytes, rgba.lengthInBytes);
    final image = PdfImage(
      document,
      image: pixels,
      width: width,
      height: height,
      alpha: !opaque,
    );
    final mask = image.params['/SMask'];
    for (final object in [
      image,
      if (mask is PdfIndirect)
        ...document.objects.whereType<PdfImage>().where(
          (object) => object.objser == mask.ser,
        ),
    ]) {
      object.params['/Interpolate'] = const PdfBool(true);
    }
    return image;
  }

  /// [rgba]'s pixels without their alpha, as RGB.
  static Uint8List _withoutAlpha(ByteData rgba) {
    final pixels = rgba.lengthInBytes ~/ 4;
    final rgb = Uint8List(pixels * 3);
    for (var i = 0; i < pixels; ++i) {
      rgb[i * 3] = rgba.getUint8(i * 4);
      rgb[i * 3 + 1] = rgba.getUint8(i * 4 + 1);
      rgb[i * 3 + 2] = rgba.getUint8(i * 4 + 2);
    }
    return rgb;
  }

  /// [background]'s colour and pattern on a page of [pageSize], as shapes.
  static void _paintBackground(
    PdfGraphics graphics,
    Size pageSize,
    CanvasBackgroundPainter background,
    PdfColor backgroundColor,
  ) {
    graphics
      ..setFillColor(backgroundColor)
      ..drawRect(0, 0, pageSize.width, pageSize.height)
      ..fillPath();
    double y(double onPage) => pageSize.height - onPage;
    graphics.saveContext();
    // The pattern stays on the page, as on screen.
    graphics
      ..drawRect(0, 0, pageSize.width, pageSize.height)
      ..clipPath();
    // Each line kind printed equally wide wherever it falls on the
    // printer's dots (see [_StrokeAdjusted]).
    graphics.setGraphicState(const _StrokeAdjusted());
    for (final (:element, :color, :width) in background.styledElements(
      pageSize,
    )) {
      final pdfColor = PdfColor.fromInt(color.toARGB32())
          .flatten(background: backgroundColor);
      if (element.isLine) {
        graphics
          ..setStrokeColor(pdfColor)
          ..setLineWidth(width)
          ..moveTo(element.start.dx, y(element.start.dy))
          ..lineTo(element.end.dx, y(element.end.dy))
          ..strokePath();
      } else {
        final radius = CanvasBackgroundPainter.dotRadius(width);
        graphics
          ..setFillColor(pdfColor)
          ..drawEllipse(element.start.dx, y(element.start.dy), radius, radius)
          ..fillPath();
      }
    }
    graphics.restoreContext();
  }

  /// The corners of [rect] turned by [rotation] (clockwise) around its
  /// middle.
  static List<Offset> _corners(Rect rect, double rotation) {
    final (c, s) = (cos(rotation), sin(rotation));
    return [
      for (final corner in [
        rect.topLeft,
        rect.topRight,
        rect.bottomRight,
        rect.bottomLeft,
      ])
        rect.center +
            Offset(
              (corner - rect.center).dx * c - (corner - rect.center).dy * s,
              (corner - rect.center).dx * s + (corner - rect.center).dy * c,
            ),
    ];
  }

  /// [pattern]'s lines and dots on a page of [pageSize] inside [area] (a
  /// polygon on the page), [strength] strongly (see
  /// [EditorImage.patternAbove]).
  static void _paintPatternOn(
    PdfGraphics graphics,
    Size pageSize,
    CanvasBackgroundPainter pattern,
    List<Offset> area,
    double strength, {
    PdfImage? picture,
  }) {
    double y(double onPage) => pageSize.height - onPage;
    graphics
      ..saveContext()
      ..moveTo(area.first.dx, y(area.first.dy));
    for (final corner in area.skip(1)) {
      graphics.lineTo(corner.dx, y(corner.dy));
    }
    graphics
      ..closePath()
      ..clipPath();
    // As a picture (see [_paperPicture]), as strongly as asked.
    if (picture != null) {
      graphics
        ..setGraphicState(PdfGraphicState(fillOpacity: strength))
        ..drawImage(picture, 0, 0, pageSize.width, pageSize.height)
        ..restoreContext();
      return;
    }
    for (final (:element, :color, :width) in pattern.styledElements(pageSize)) {
      final pdfColor = PdfColor.fromInt(color.withValues(alpha: 1).toARGB32());
      final opacity = color.a * strength;
      graphics.setGraphicState(
        PdfGraphicState(strokeOpacity: opacity, fillOpacity: opacity),
      );
      if (element.isLine) {
        graphics
          ..setStrokeColor(pdfColor)
          ..setLineWidth(width)
          ..moveTo(element.start.dx, y(element.start.dy))
          ..lineTo(element.end.dx, y(element.end.dy))
          ..strokePath();
      } else {
        final radius = CanvasBackgroundPainter.dotRadius(width);
        graphics
          ..setFillColor(pdfColor)
          ..drawEllipse(element.start.dx, y(element.start.dy), radius, radius)
          ..fillPath();
      }
    }
    graphics.restoreContext();
  }

  /// The insides of [page]'s filled shapes (see [Stroke.fill]), under all
  /// ink, as on screen.
  static void _paintFills(PdfGraphics graphics, EditorPage page) {
    for (final stroke in page.strokes) {
      final fill = stroke.fill;
      if (fill == null || stroke.fillPath == null) continue;
      final outline = StrokeShape.of(stroke)!.outline(stroke.options.size);
      graphics
        ..saveContext()
        ..setGraphicState(PdfGraphicState(fillOpacity: fill.a))
        ..setFillColor(PdfColor.fromInt(fill.withValues(alpha: 1).toARGB32()))
        ..drawShape(
          [
            for (final (i, point) in outline.indexed)
              '${i == 0 ? 'M' : 'L'}${point.dx},${point.dy}',
            'Z',
          ].join(' '),
        )
        ..fillPath()
        ..restoreContext();
    }
  }

  /// [page]'s highlighter strokes as shapes: each colour see-through and
  /// darkening what's under it, overlaps of a colour not darker (as on
  /// screen, see [CanvasPainter]).
  static void _paintHighlighter(PdfGraphics graphics, EditorPage page) {
    final byColor = <int, List<Stroke>>{};
    for (final stroke in page.strokes) {
      if (stroke.toolId != .highlighter) continue;
      (byColor[stroke.color.withValues(alpha: 1).toARGB32()] ??= []).add(
        stroke,
      );
    }
    for (final MapEntry(key: color, value: strokes) in byColor.entries) {
      graphics
        ..saveContext()
        ..setGraphicState(
          const PdfGraphicState(
            fillOpacity: Highlighter.alpha / 255,
            blendMode: .darken,
          ),
        )
        ..setFillColor(PdfColor.fromInt(color));
      for (final stroke in strokes) {
        graphics.drawShape(stroke.toSvgPath(sameWinding: true));
      }
      graphics
        ..fillPath()
        ..restoreContext();
    }
  }

  /// [page]'s strokes other than highlighter and pencil, as shapes.
  static void _paintPens(
    PdfGraphics pdfGraphics,
    EditorPage page,
    PdfColor backgroundColor,
  ) {
    final pageSize = page.size;
    final strokes = page.strokes.where(
      (stroke) => !shouldRasterizeStroke(stroke),
    );
    for (final stroke in strokes) {
      final strokeColor = PdfColor.fromInt(stroke.color.toARGB32())
          .flatten(background: backgroundColor);

      /// Whether we need to fill the shape, or draw its stroke
      final bool shouldFillShape;
      if (stroke is CircleStroke) {
        shouldFillShape = false;
        pdfGraphics.drawEllipse(
          stroke.center.dx,
          pageSize.height - stroke.center.dy,
          stroke.radius,
          stroke.radius,
          clockwise: false,
        );
      } else if (stroke is RectangleStroke) {
        shouldFillShape = false;
        final strokeSize = stroke.options.size;
        pdfGraphics.drawRRect(
          stroke.rect.left,
          pageSize.height - stroke.rect.bottom,
          stroke.rect.width,
          stroke.rect.height,
          strokeSize / 4,
          strokeSize / 4,
        );
      } else {
        shouldFillShape = true;
        pdfGraphics.drawShape(stroke.toSvgPath());
      }

      if (shouldFillShape) {
        // fill
        pdfGraphics.setFillColor(strokeColor);
        pdfGraphics.fillPath();
      } else {
        // stroke
        pdfGraphics.setStrokeColor(strokeColor);
        pdfGraphics.setLineWidth(stroke.options.size);
        pdfGraphics.strokePath();
      }
    }
  }

  /// Returns a screenshot of the page at [pageIndex] in [coreInfo].
  ///
  /// Note that screenshots do not include most* strokes
  /// because they're added separately to the PDF as vector graphics.
  /// See [shouldRasterizeStroke] for more details, or set
  /// [rasterizeAllStrokes] to true to include all strokes in the screenshot.
  ///
  /// You must dispose this image when you're done.
  static Future<ui.Image> screenshotPage({
    required EditorCoreInfo coreInfo,
    required int pageIndex,
    bool rasterizeAllStrokes = false,
    Size? targetSize,
    double? cropHeight,
    double pixelRatio = 2,
  }) async {
    final page = coreInfo.pages[pageIndex].cloneForRasterization(
      rasterizeAllStrokes: rasterizeAllStrokes,
    );
    try {
      return await _screenshot(
        coreInfo: coreInfo,
        pageIndex: pageIndex,
        page: page,
        targetSize: targetSize,
        cropHeight: cropHeight,
        pixelRatio: pixelRatio,
      );
    } finally {
      page.disposeClonedData();
    }
  }

  /// [page] drawn as page [pageIndex] of [coreInfo]. The caller disposes
  /// [page] and the returned image.
  static Future<ui.Image> _screenshot({
    required EditorCoreInfo coreInfo,
    required int pageIndex,
    required EditorPage page,
    Size? targetSize,
    double? cropHeight,
    required double pixelRatio,
    bool? showPageIndicator,
  }) async {
    final imagesToLoad = [
      ?page.backgroundImage,
      ...page.images,
    ].where((image) => !image.loadedIn).toList(growable: false);
    await Future.wait(imagesToLoad.map((image) => image.loadIn()))
        .timeout(const Duration(seconds: 10), onTimeout: () => const []);

    try {
      targetSize ??= page.size;
      coreInfo = coreInfo.copyWith(
        pages: [for (var i = 0; i < coreInfo.pages.length; ++i) page],
      );
      return await ScreenshotController.widgetToUiImage(
        EditorExporterTheme(
          targetSize: targetSize,
          child: CanvasPreview(
            pageIndex: pageIndex,
            height: cropHeight,
            coreInfo: coreInfo,
            showPageIndicator: showPageIndicator,
          ),
        ),
        pixelRatio: pixelRatio,
        targetSize: targetSize,
        delay: isThisATest ? .zero : const Duration(milliseconds: 200),
      );
    } finally {
      for (final image in imagesToLoad) unawaited(image.loadOut());
    }
  }
}

/// What of a page goes in a PDF other than as shapes (see
/// [EditorExporter.generatePdf]).
/// [drawnPictures]: the pictures in [under].
typedef _PageParts = ({
  _Layer? under,
  List<EditorImage> drawnPictures,
  List<_Picture> pictures,
  _Layer? pencil,
});

/// Pixels to put at [rect] on the page.
typedef _Layer = ({_Pixels pixels, Rect rect});

/// Pixels as an image, or as JPEGs to keep them small.
typedef _Pixels = ({im.Image? image, _Jpegs? jpegs});

/// A picture as a JPEG of its colours and, in [im.Image]'s alpha, how
/// see-through it is.
typedef _Jpegs = ({Uint8List color, im.Image mask});

/// Part of a picture, in its pixels.
typedef _Area = ({int left, int top, int width, int height});

/// A picture's own file, to put at [rect] turned by [rotation].
typedef _Picture = ({
  pw.Widget widget,
  Rect rect,
  double rotation,
  EditorImage image,
});

/// Applies a consistent theme to its [child] so that exports
/// look the same regardless of the user's current theme or device.
class EditorExporterTheme extends StatelessWidget {
  const new({super.key, required this.targetSize, required this.child});

  final Size targetSize;
  final Widget child;

  static final theme = ThemeData(
    brightness: .light,
    colorScheme: const ColorScheme.light(
      primary: Colors.blue,
      secondary: Colors.red,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQueryData(size: targetSize),
      child: Localizations(
        // needed to avoid errors with Quill, but not actually used
        locale: const Locale('en', 'US'),
        delegates: const [
          ...GlobalMaterialLocalizations.delegates,
          FlutterQuillLocalizations.delegate,
        ],
        child: Theme(
          data: theme,
          child: DefaultTextStyle(
            style: theme.textTheme.bodyMedium!,
            child: SizedBox(
              width: targetSize.width,
              height: targetSize.height,
              child: FittedBox(
                fit: BoxFit.cover,
                alignment: Alignment.topLeft,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A graphics state with automatic stroke adjustment (the PDF's `/SA`):
/// renderers that honour it (e.g. Ghostscript, which CUPS uses to turn a
/// PDF into a printer's dots) draw each line a whole number of dots wide,
/// the same for lines of the same width. Otherwise a 1 mm grid, not a whole
/// number of dots apart, prints its lines 1 dot wide here and 2 there.
class _StrokeAdjusted extends PdfGraphicState {
  const new();

  @override
  PdfDict output() => super.output()..['/SA'] = const PdfBool(true);

  @override
  bool operator ==(Object other) => other is _StrokeAdjusted;

  @override
  int get hashCode => runtimeType.hashCode;
}

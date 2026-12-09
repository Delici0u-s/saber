import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as im;
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/pencil_shader.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/editor_exporter.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/pdf_quality.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/stroke_properties.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:sbn/canvas_background_pattern.dart';
import 'package:sbn/has_size.dart';
import 'package:sbn/tool_id.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  FlavorConfig.setup();
  const pageSize = EditorPage.defaultSize;

  late BuildContext context;
  setUpAll(() async {
    setupMockPathProvider();
    await FileManager.init(shouldWatchRootDirectory: false);
    await PencilShader.init();
    StrokeOptionsExtension.setDefaults();
    FileManager.shouldUseRawFilePath = true;
  });

  Future<void> setUp(WidgetTester tester) async {
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
  }

  /// [note] exported, with the images it holds.
  Future<List<PdfImage>> imagesOf(
    WidgetTester tester,
    EditorCoreInfo note, {
    bool best = false,
    PdfQuality? quality,
  }) async {
    quality ??= best ? PdfQuality.best : PdfQuality.small;
    return (await tester.runAsync(() async {
      final pdf = await EditorExporter.generatePdf(
        note,
        context,
        quality: quality,
      );
      await pdf.save();
      return pdf.document.objects.whereType<PdfImage>().toList();
    }))!;
  }

  Stroke stroke(ToolId tool, Iterable<Offset> points, {double size = 6}) {
    final stroke = Stroke(
      color: Colors.black,
      pressureEnabled: false,
      options: StrokeOptions(size: size),
      pageIndex: 0,
      page: const HasSize(pageSize),
      toolId: tool,
    );
    for (final point in points) {
      stroke.addPoint(point);
    }
    return stroke;
  }

  final squiggle = [
    for (var i = 0; i < 20; i++) Offset(100 + i * 10.0, 200 + 30 * sin(i / 2)),
  ];

  /// A noisy (so it doesn't compress away) JPEG [width] by [height].
  Uint8List jpeg(int width, int height) {
    final image = im.Image(width: width, height: height);
    final random = Random(1);
    for (final pixel in image) {
      pixel
        ..r = random.nextInt(256)
        ..g = random.nextInt(256)
        ..b = random.nextInt(256);
    }
    return im.encodeJpg(image);
  }

  EditorImage picture(Uint8List bytes, Size natural, Rect at) => PngEditorImage(
    id: 1,
    extension: '.jpg',
    imageProvider: MemoryImage(bytes),
    pageIndex: 0,
    pageSize: pageSize,
    onMoveImage: null,
    onDeleteImage: null,
    onMiscChange: null,
    assetCache: AssetCache(),
    dstRect: at,
    naturalSize: natural,
  );

  EditorCoreInfo noteWith({
    List<Stroke> strokes = const [],
    List<EditorImage> images = const [],
    CanvasBackgroundPattern pattern = .grid,
  }) => EditorCoreInfo(filePath: '/pdf_export')
    ..backgroundPattern = pattern
    ..pages.addAll([
      EditorPage(strokes: [...strokes], images: [...images]),
      // The empty last page, which isn't exported.
      EditorPage(),
    ]);

  testWidgets('filled shapes as shapes, see-through as on screen', (
    tester,
  ) async {
    await setUp(tester);
    final filled = stroke(.fountainPen, const [Offset.zero])
      ..setShape(
        const EllipseShape(
          center: Offset(300, 300),
          u: Offset(100, 0),
          v: Offset(0, 60),
        ),
      )
      ..fill = Colors.blue.withValues(alpha: 0.4);
    final note = noteWith(strokes: [filled]);
    final (images, bytes) = (await tester.runAsync(() async {
      final pdf = await EditorExporter.generatePdf(note, context);
      final bytes = await pdf.save();
      return (pdf.document.objects.whereType<PdfImage>().toList(), bytes);
    }))!;
    expect(images, isEmpty, reason: 'no pixels');
    // The fill's opacity, as a graphic state.
    expect(String.fromCharCodes(bytes), contains('/ca 0.4'));
  });

  for (final pattern in CanvasBackgroundPattern.values) {
    testWidgets('$pattern, pens and highlighter as shapes', (tester) async {
      await setUp(tester);
      final note = noteWith(
        pattern: pattern,
        strokes: [
          stroke(.fountainPen, squiggle),
          stroke(.ballpointPen, squiggle.map((p) => p.translate(0, 100))),
          stroke(.highlighter, squiggle.map((p) => p.translate(0, 200))),
          stroke(.highlighter, squiggle.map((p) => p.translate(5, 205))),
        ],
      );
      // No pixels but millimetre paper's (see below).
      expect(
        (await imagesOf(
          tester,
          note,
        )).where((image) => image.params['/Interpolate'] == null),
        isEmpty,
      );
    });
  }

  testWidgets('pencil as pixels only where it is', (tester) async {
    await setUp(tester);
    final pencil = stroke(.pencil, squiggle);
    final bounds = pencil.lowQualityPath.getBounds();
    final note = noteWith(strokes: [pencil]);

    for (final best in [false, true]) {
      final ratio = (best ? PdfQuality.best : PdfQuality.small).pixelRatio;
      final images = await imagesOf(tester, note, best: best);
      // A JPEG or a lossless image, with its mask.
      final shown = [
        for (final image in images)
          if (image.inUse && image.params['/SMask'] != null) image,
      ];
      expect(shown, hasLength(1), reason: 'best: $best');
      final image = shown.single;
      expect(image.width, lessThan(pageSize.width * ratio / 2));
      expect(image.width, greaterThanOrEqualTo(bounds.width * ratio * 0.9));
      expect(
        image.params['/Filter'].toString(),
        best ? isNot(contains('DCT')) : contains('DCT'),
        reason: 'best: $best',
      );
    }
  });

  testWidgets('custom values: sharpness and lossless pencil', (tester) async {
    await setUp(tester);
    final pencil = stroke(.pencil, squiggle);
    final width = pencil.lowQualityPath.getBounds().width;
    final note = noteWith(strokes: [pencil]);
    for (final ratio in [1.0, 3.0]) {
      for (final jpegQuality in [40, null]) {
        final quality = PdfQuality.small.copyWith(
          pixelRatio: ratio,
          jpegQuality: () => jpegQuality,
        );
        final image = (await imagesOf(
          tester,
          note,
          quality: quality,
        )).where((i) => i.inUse && i.params['/SMask'] != null).single;
        final reason = 'ratio $ratio, jpeg $jpegQuality';
        expect(
          image.width,
          inInclusiveRange(width * ratio * 0.9, width * ratio * 1.5),
          reason: reason,
        );
        expect(
          image.params['/Filter'].toString(),
          jpegQuality == null ? isNot(contains('DCT')) : contains('DCT'),
          reason: reason,
        );
      }
    }
  });

  testWidgets('the pattern on top of a picture, as strongly as set', (
    tester,
  ) async {
    await setUp(tester);
    const natural = Size(300, 225);
    const at = Rect.fromLTWH(100, 100, 300, 225);
    final bytes = jpeg(natural.width.toInt(), natural.height.toInt());
    Future<String> pdfWith(double patternAbove) async {
      final note = noteWith(
        images: [picture(bytes, natural, at)..patternAbove = patternAbove],
      );
      final pdf = (await tester.runAsync(() async {
        final document = await EditorExporter.generatePdf(note, context);
        return document.save();
      }))!;
      return String.fromCharCodes(pdf);
    }

    // The grid's lines are a fifth opaque; on the picture, half that.
    expect(await pdfWith(0), isNot(contains('/CA 0.1')));
    expect(await pdfWith(0.5), contains('/CA 0.1'));
  });

  testWidgets('the pattern with stroke adjustment, so it prints evenly', (
    tester,
  ) async {
    await setUp(tester);
    final pdf = (await tester.runAsync(() async {
      final document = await EditorExporter.generatePdf(noteWith(), context);
      return document.save();
    }))!;
    expect(String.fromCharCodes(pdf), contains('/SA true'));
  });

  group('millimetre paper as a picture', () {
    testWidgets('smoothly scaled, at the quality\'s resolution, '
        'one for all pages alike', (tester) async {
      await setUp(tester);
      final note = noteWith(pattern: .millimetre)
        ..pages.insert(1, EditorPage());
      for (final quality in [PdfQuality.smallest, PdfQuality.best]) {
        final images = await imagesOf(tester, note, quality: quality);
        final paper = images.single;
        final size = note.pages.first.size;
        expect(paper.width, (size.width * quality.pixelRatio).ceil());
        expect(paper.height, (size.height * quality.pixelRatio).ceil());
        expect(paper.params['/Interpolate'].toString(), contains('true'));
      }
    });

    testWidgets('other patterns stay lines', (tester) async {
      await setUp(tester);
      expect(await imagesOf(tester, noteWith()), isEmpty);
    });

    testWidgets('on top of a picture: just the pattern, see-through', (
      tester,
    ) async {
      await setUp(tester);
      const natural = Size(300, 225);
      const at = Rect.fromLTWH(100, 100, 300, 225);
      final bytes = jpeg(natural.width.toInt(), natural.height.toInt());
      final note = noteWith(
        pattern: .millimetre,
        images: [picture(bytes, natural, at)..patternAbove = 0.5],
      );
      final images = await imagesOf(tester, note);
      // The paper, the picture, and the pattern on top with its mask.
      final patterns = images.where(
        (image) => image.params['/Interpolate'] != null,
      );
      expect(patterns, hasLength(3));
    });
  });

  testWidgets('a JPEG made smaller, or kept as it is for best quality', (
    tester,
  ) async {
    await setUp(tester);
    const natural = Size(2400, 1800);
    const at = Rect.fromLTWH(100, 100, 300, 225);
    final bytes = jpeg(natural.width.toInt(), natural.height.toInt());
    final note = noteWith(images: [picture(bytes, natural, at)]);

    final smaller = await imagesOf(tester, note);
    expect(
      smaller.single.width,
      (at.width * PdfQuality.small.pixelRatio).ceil(),
    );
    expect(smaller.single.params['/Filter'].toString(), contains('DCT'));

    final best = await imagesOf(tester, note, best: true);
    expect(best.single.width, natural.width);
    expect(best.single.params['/Filter'].toString(), contains('DCT'));
  });

  testWidgets('a picture with no more pixels than needed, as it is', (
    tester,
  ) async {
    await setUp(tester);
    const at = Rect.fromLTWH(100, 100, 300, 225);
    final natural = at.size * PdfQuality.small.pixelRatio;
    final bytes = jpeg(natural.width.toInt(), natural.height.toInt());
    final images = await imagesOf(
      tester,
      noteWith(images: [picture(bytes, natural, at)]),
    );
    expect(images.single.width, natural.width);
  });

  testWidgets('a turned picture is still its own file', (tester) async {
    await setUp(tester);
    const natural = Size(300, 200);
    final image = picture(
      jpeg(300, 200),
      natural,
      const Rect.fromLTWH(200, 300, 300, 200),
    )..rotation = 0.4;
    final images = await imagesOf(tester, noteWith(images: [image]));
    expect(images.single.width, natural.width);
  });

  testWidgets('many pages, each with only what it has', (tester) async {
    await setUp(tester);
    final note = EditorCoreInfo(filePath: '/pdf_export_many')
      ..pages.addAll([
        for (var i = 0; i < 12; i++)
          EditorPage(
            strokes: [stroke(i.isEven ? .fountainPen : .pencil, squiggle)],
          ),
      ]);
    final images = await imagesOf(tester, note, best: true);
    // Only the pencil pages have pixels.
    expect(
      images.where((i) => i.inUse && i.params['/SMask'] != null),
      hasLength(6),
    );
  });

  test('highlighter outlines all go the same way round', () {
    // A loop: its outline pieces turn both ways unless made the same.
    final loop = [
      for (var i = 0; i <= 40; i++)
        Offset(300 + 80 * cos(i / 3), 300 + 80 * sin(i / 3)),
    ];
    final highlight = Stroke(
      color: Colors.yellow,
      pressureEnabled: false,
      options: StrokeOptions(size: 20),
      pageIndex: 0,
      page: const HasSize(pageSize),
      toolId: .highlighter,
    );
    loop.forEach(highlight.addPoint);
    final path = highlight.toSvgPath(sameWinding: true);
    final turns = <bool>{};
    for (final outline in path.split('M').where((p) => p.trim().isNotEmpty)) {
      final points = [
        for (final pair in outline.trim().split('L'))
          if (pair.trim().split(' ') case [final x, final y])
            Offset(double.parse(x), double.parse(y)),
      ];
      var area = 0.0;
      for (var i = 0; i < points.length; i++) {
        final a = points[i], b = points[(i + 1) % points.length];
        area += a.dx * b.dy - b.dx * a.dy;
      }
      if (area != 0) turns.add(area > 0);
    }
    expect(turns, hasLength(1));
  });
}

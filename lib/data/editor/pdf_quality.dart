import 'package:saber/data/editor/page.dart';

/// How sharp and how big a PDF export is (see [EditorExporter.generatePdf]).
/// Shapes (patterns, pens, highlighter) are always sharp; this is about what
/// goes in as pixels (pencil, typed text) and pictures.
class PdfQuality {
  const new({
    required this.pixelRatio,
    required this.jpegQuality,
    required this.keepPictures,
  });

  /// Pixels per page unit for what's drawn as pixels.
  final double pixelRatio;

  /// The JPEG quality (1–100) pencil and made-smaller pictures are stored
  /// at, or null to store pencil losslessly.
  final int? jpegQuality;

  /// Whether pictures are kept as they are, rather than made smaller when
  /// they have more pixels than [pixelRatio] needs.
  final bool keepPictures;

  static const smallest = PdfQuality(
    pixelRatio: 1.25,
    jpegQuality: 70,
    keepPictures: false,
  );
  static const small = PdfQuality(
    pixelRatio: 2,
    jpegQuality: 85,
    keepPictures: false,
  );
  static const best = PdfQuality(
    pixelRatio: 4,
    jpegQuality: null,
    keepPictures: true,
  );

  /// The presets by the names they're saved under ([Stows.pdfQuality]).
  static const presets = {'smallest': smallest, 'small': small, 'best': best};

  static const defaultName = 'small';

  /// The preset saved as [name], or [small] if there's none.
  static PdfQuality named(String name) => presets[name] ?? small;

  /// What custom values can be (see [PdfQualityDialog]).
  static const pixelRatioRange = (min: 1.0, max: 6.0, step: 0.25);
  static const jpegQualityRange = (min: 30, max: 95, step: 5);

  /// The JPEG quality used for pictures made smaller when pencil is stored
  /// losslessly ([jpegQuality] null).
  static const losslessPictureQuality = 95;

  /// [pixelRatio] in dots per inch on a default-sized page.
  double get dpi => pixelRatio * EditorPage.mmToExactUnits(_mmPerInch);

  static const _mmPerInch = 25.4;

  PdfQuality copyWith({
    double? pixelRatio,
    int? Function()? jpegQuality,
    bool? keepPictures,
  }) => PdfQuality(
    pixelRatio: pixelRatio ?? this.pixelRatio,
    jpegQuality: jpegQuality != null ? jpegQuality() : this.jpegQuality,
    keepPictures: keepPictures ?? this.keepPictures,
  );

  @override
  bool operator ==(Object other) =>
      other is PdfQuality &&
      other.pixelRatio == pixelRatio &&
      other.jpegQuality == jpegQuality &&
      other.keepPictures == keepPictures;

  @override
  int get hashCode => Object.hash(pixelRatio, jpegQuality, keepPictures);
}

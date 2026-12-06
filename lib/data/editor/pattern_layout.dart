import 'dart:convert';
import 'dart:ui';

/// Where a note's background pattern (see [EditorCoreInfo.backgroundPattern])
/// is drawn, beyond its spacing ([EditorCoreInfo.lineHeight]): exactly, in
/// page units (see [EditorPage.unitsToMm]).
///
/// Saved in the note only where it differs from how older versions draw
/// the pattern, so they draw it as before.
class PatternLayout {
  const new({
    this.spacing,
    this.start,
    this.padding = Size.zero,
    this.printScale = 1,
  });

  /// The exact spacing between lines, or null for the note's whole-unit
  /// [EditorCoreInfo.lineHeight] (which older versions use).
  final double? spacing;

  /// Where the first line (and column, for grids and dots) is, from the top
  /// left of the area inside [padding]; null for the usual place: two
  /// spacings down, at the left edge.
  final Offset? start;

  /// The space left without pattern: [Size.width] on the left and on the
  /// right, [Size.height] at the top and at the bottom.
  final Size padding;

  /// How much the printer shrinks a page (e.g. 0.97 to fit its margins):
  /// exported pages get a pattern this much wider apart, so it prints at
  /// its size. 1 for none.
  final double printScale;

  static const none = PatternLayout();

  /// The smallest and largest [spacing]s accepted, in mm: closer than this
  /// is too many lines and dots to draw.
  static const spacingRangeMm = (min: 1.0, max: 100.0);

  /// The smallest and largest [printScale]s accepted.
  static const printScaleRange = (min: 0.5, max: 1.5);

  /// The spacing for a note whose whole-unit spacing is [lineHeight].
  double spacingFor(int lineHeight) => spacing ?? lineHeight.toDouble();

  /// [start] for [spacing]: two spacings down if not set.
  Offset startFor(double spacing) => start ?? Offset(0, spacing * 2);

  /// This layout for an export to print, with [printScale] applied to the
  /// spacing of a note whose whole-unit spacing is [lineHeight].
  PatternLayout forPrinting(int lineHeight) => printScale == 1
      ? this
      : copyWith(spacing: spacingFor(lineHeight) / printScale, printScale: 1);

  PatternLayout copyWith({
    double? spacing,
    Offset? start,
    Size? padding,
    double? printScale,
  }) => PatternLayout(
    spacing: spacing ?? this.spacing,
    start: start ?? this.start,
    padding: padding ?? this.padding,
    printScale: printScale ?? this.printScale,
  );

  /// The same, without an exact [spacing] (e.g. when a whole-unit spacing
  /// is picked).
  PatternLayout withoutSpacing() =>
      PatternLayout(start: start, padding: padding, printScale: printScale);

  /// The same, at the usual [start].
  PatternLayout withoutStart() =>
      PatternLayout(spacing: spacing, padding: padding, printScale: printScale);

  /// The note's JSON fields for this layout (none for [PatternLayout.none]).
  Map<String, Object> toJson() => {
    'lx': ?spacing,
    if (start case final start?) 'po': [start.dx, start.dy],
    if (padding != Size.zero) 'pp': [padding.width, padding.height],
    if (printScale != 1) 'ps': printScale,
  };

  /// The layout in a note's [json] (see [toJson]).
  factory fromJson(Map<String, dynamic> json) {
    Offset? offset(Object? value) => switch (value) {
      [final num x, final num y] => Offset(x.toDouble(), y.toDouble()),
      _ => null,
    };
    final padding = offset(json['pp']);
    return PatternLayout(
      spacing: (json['lx'] as num?)?.toDouble(),
      start: offset(json['po']),
      padding: padding == null ? Size.zero : Size(padding.dx, padding.dy),
      printScale: (json['ps'] as num?)?.toDouble() ?? 1,
    );
  }

  /// [toJson] as a string, e.g. for a setting.
  String encode() => jsonEncode(toJson());

  /// The layout [encode]d in [string], or [none] if it can't be read.
  factory decode(String string) {
    try {
      return PatternLayout.fromJson(jsonDecode(string) as Map<String, dynamic>);
    } on Object {
      return none;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is PatternLayout &&
      other.spacing == spacing &&
      other.start == start &&
      other.padding == padding &&
      other.printScale == printScale;

  @override
  int get hashCode => Object.hash(spacing, start, padding, printScale);
}

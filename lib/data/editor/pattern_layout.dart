import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:sbn/canvas_background_pattern.dart';

/// Where a note's background pattern (see [EditorCoreInfo.backgroundPattern])
/// is drawn, beyond its spacing ([EditorCoreInfo.lineHeight]): exactly, in
/// page units (see [EditorPage.unitsToMm]).
///
/// Saved in the note only where it differs from how older versions draw
/// the pattern, so they draw it as before.
/// Which axes of [CanvasBackgroundPattern.log] paper are logarithmic.
enum LogAxes {
  /// Logarithmic across, linear up (semi-log).
  x,

  /// Linear across, logarithmic up (semi-log).
  y,

  /// Both logarithmic (log-log).
  both;

  bool get logX => this != y;
  bool get logY => this != x;
}

class PatternLayout {
  const new({
    this.spacing,
    this.start,
    this.padding = Size.zero,
    this.printScale = 1,
    this.logAxes = .x,
    this.decades = defaultDecades,
    this.decadesUp,
    this.reverseX = false,
    this.reverseY = false,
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

  /// For [CanvasBackgroundPattern.log] paper: which axes are logarithmic.
  final LogAxes logAxes;

  /// For [CanvasBackgroundPattern.log] paper: how many decades (see [decadesRange])
  /// fit across the page, or up it if only that axis is logarithmic. With
  /// both, decades up the page are as tall as they are wide.
  final int decades;

  static const defaultDecades = 3;

  /// For log-log paper ([LogAxes.both]): how many decades fit up the page
  /// ([decades] being across), or null for decades as tall as they are
  /// wide.
  final double? decadesUp;

  /// For [CanvasBackgroundPattern.log] paper: whether a logarithmic axis
  /// counts from the right ([reverseX]) or from the top ([reverseY]),
  /// instead of from the left or the bottom.
  final bool reverseX, reverseY;

  /// The fewest and most [decades] accepted.
  static const decadesRange = (min: 1, max: 6);

  static const none = PatternLayout();

  /// The smallest and largest [spacing]s accepted, in mm: closer than this
  /// is too many lines and dots to draw.
  static const spacingRangeMm = (min: 1.0, max: 100.0);

  /// The smallest and largest [printScale]s accepted.
  /// How much − and + change a length in mm in the menus.
  static const mmStep = 0.5;

  /// How much − and + change [printScale].
  static const printScaleStep = 0.001;

  static const printScaleRange = (min: 0.5, max: 1.5);

  /// The [printScale] for a printer that prints [paper] (in mm) only
  /// within [printable], shrinking the page to fit: the smaller of the two
  /// ratios, as the page keeps its shape.
  static double printScaleFor({required Size paper, required Size printable}) =>
      min(printable.width / paper.width, printable.height / paper.height);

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
    LogAxes? logAxes,
    int? decades,
    double? decadesUp,
    bool? reverseX,
    bool? reverseY,
  }) => PatternLayout(
    spacing: spacing ?? this.spacing,
    start: start ?? this.start,
    padding: padding ?? this.padding,
    printScale: printScale ?? this.printScale,
    logAxes: logAxes ?? this.logAxes,
    decades: decades ?? this.decades,
    decadesUp: decadesUp ?? this.decadesUp,
    reverseX: reverseX ?? this.reverseX,
    reverseY: reverseY ?? this.reverseY,
  );

  /// The same, without an exact [spacing] (e.g. when a whole-unit spacing
  /// is picked).
  PatternLayout withoutSpacing() => PatternLayout(
    start: start,
    padding: padding,
    printScale: printScale,
    logAxes: logAxes,
    decades: decades,
    decadesUp: decadesUp,
    reverseX: reverseX,
    reverseY: reverseY,
  );

  /// The note's JSON fields for this layout (none for [PatternLayout.none]).
  Map<String, Object> toJson() => {
    'lx': ?spacing,
    if (start case final start?) 'po': [start.dx, start.dy],
    if (padding != Size.zero) 'pp': [padding.width, padding.height],
    if (printScale != 1) 'ps': printScale,
    if (logAxes != none.logAxes) 'la': logAxes.name,
    if (decades != none.decades) 'ld': decades,
    'lu': ?decadesUp,
    if (reverseX) 'lrx': true,
    if (reverseY) 'lry': true,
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
      logAxes: LogAxes.values.asNameMap()[json['la']] ?? none.logAxes,
      decades: switch (json['ld']) {
        final int decades
            when decades >= decadesRange.min && decades <= decadesRange.max =>
          decades,
        _ => none.decades,
      },
      decadesUp: switch (json['lu']) {
        final num decades
            when decades >= decadesRange.min && decades <= decadesRange.max =>
          decades.toDouble(),
        _ => null,
      },
      reverseX: json['lrx'] == true,
      reverseY: json['lry'] == true,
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
      other.printScale == printScale &&
      other.logAxes == logAxes &&
      other.decades == decades &&
      other.decadesUp == decadesUp &&
      other.reverseX == reverseX &&
      other.reverseY == reverseY;

  @override
  int get hashCode => Object.hash(
    spacing,
    start,
    padding,
    printScale,
    logAxes,
    decades,
    decadesUp,
    reverseX,
    reverseY,
  );
}

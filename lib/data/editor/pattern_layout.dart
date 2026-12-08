import 'dart:convert';
import 'dart:ui';

import 'package:material_ui/material_ui.dart' show EdgeInsets;
import 'package:saber/data/editor/printer_setup.dart';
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
    this.padding = EdgeInsets.zero,
    this.printScale = 1,
    this.logAxes = .x,
    this.decades = defaultDecades,
    this.decadesUp,
    this.reverseX = false,
    this.reverseY = false,
    this.logFineLines = true,
    this.printMagnify = 1,
    this.printMargins = EdgeInsets.zero,
  });

  /// The exact spacing between lines, or null for the note's whole-unit
  /// [EditorCoreInfo.lineHeight] (which older versions use).
  final double? spacing;

  /// Where the first line (and column, for grids and dots) is, from the top
  /// left of the area inside [padding]; null for the usual place: two
  /// spacings down, at the left edge.
  final Offset? start;

  /// The space left without pattern along each of the page's edges.
  final EdgeInsets padding;

  /// How much the printer shrinks a page (e.g. 0.97 to fit its margins),
  /// as set in notes from before the printer setting ([PrinterSetup]),
  /// which it then overrides. 1 for none.
  final double printScale;

  /// For an export only (see [forPrinting], never saved): how much bigger
  /// the pattern is drawn, about the page's middle, to make up for a
  /// printer shrinking the page. 1 for not.
  final double printMagnify;

  /// For an export only (see [forPrinting], never saved): the page's edges
  /// a printer leaves out, in page units, which the pattern keeps clear of.
  final EdgeInsets printMargins;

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

  /// For [CanvasBackgroundPattern.log] paper: whether each step between the
  /// lines at 1 to 9 is divided by thin lines (see
  /// [CanvasBackgroundPainter.logMostParts]).
  final bool logFineLines;

  /// The fewest and most [decades] accepted.
  static const decadesRange = (min: 1, max: 6);

  static const none = PatternLayout();

  /// The smallest and largest [spacing]s accepted, in mm: closer than this
  /// is too many lines and dots to draw.
  static const spacingRangeMm = (min: 1.0, max: 100.0);

  /// How much − and + change a length in mm in the menus.
  static const mmStep = 0.5;

  /// How much dragging across a length in mm changes it in the menus.
  static const mmFineStep = 0.1;

  /// The spacing for a note whose whole-unit spacing is [lineHeight].
  double spacingFor(int lineHeight) => spacing ?? lineHeight.toDouble();

  /// [start] for [spacing]: two spacings down if not set.
  Offset startFor(double spacing) => start ?? Offset(0, spacing * 2);

  /// This layout for an export to print on [printer] (with [mmToUnits]
  /// converting its margins to page units): drawn bigger by as much as the
  /// printer shrinks it when it fits everything (or by this note's own
  /// [printScale]), or kept clear of the margins it leaves out. (Otherwise
  /// the whole page is drawn bigger, see [PrinterSetup.pageMagnify].)
  PatternLayout forPrinting(
    PrinterSetup printer, {
    required double Function(double mm) mmToUnits,
  }) {
    // When the whole page is drawn bigger, the pattern already is.
    final scale = printer.pageMagnify != 1
        ? 1.0
        : printScale != 1
        ? printScale
        : printer.patternScale;
    final cut = printer.cutMargins;
    final margins = EdgeInsets.fromLTRB(
      mmToUnits(cut.left),
      mmToUnits(cut.top),
      mmToUnits(cut.right),
      mmToUnits(cut.bottom),
    );
    if (scale == 1 && margins == EdgeInsets.zero) {
      return printScale == 1 ? this : copyWith(printScale: 1);
    }
    return copyWith(
      printScale: 1,
      printMagnify: 1 / scale,
      printMargins: margins,
    );
  }

  PatternLayout copyWith({
    double? spacing,
    Offset? start,
    EdgeInsets? padding,
    double? printScale,
    LogAxes? logAxes,
    int? decades,
    double? decadesUp,
    bool? reverseX,
    bool? reverseY,
    bool? logFineLines,
    double? printMagnify,
    EdgeInsets? printMargins,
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
    logFineLines: logFineLines ?? this.logFineLines,
    printMagnify: printMagnify ?? this.printMagnify,
    printMargins: printMargins ?? this.printMargins,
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
    logFineLines: logFineLines,
  );

  /// The note's JSON fields for this layout (none for [PatternLayout.none]).
  Map<String, Object> toJson() => {
    'lx': ?spacing,
    if (start case final start?) 'po': [start.dx, start.dy],
    // Two lengths (sideways, up and down) if the sides match, as older
    // versions read them; otherwise all four.
    if (padding != EdgeInsets.zero)
      'pp': padding.left == padding.right && padding.top == padding.bottom
          ? [padding.left, padding.top]
          : [padding.left, padding.top, padding.right, padding.bottom],
    if (printScale != 1) 'ps': printScale,
    if (logAxes != none.logAxes) 'la': logAxes.name,
    if (decades != none.decades) 'ld': decades,
    'lu': ?decadesUp,
    if (reverseX) 'lrx': true,
    if (reverseY) 'lry': true,
    if (!logFineLines) 'lf': false,
  };

  /// The layout in a note's [json] (see [toJson]).
  factory fromJson(Map<String, dynamic> json) {
    Offset? offset(Object? value) => switch (value) {
      [final num x, final num y] => Offset(x.toDouble(), y.toDouble()),
      _ => null,
    };
    return PatternLayout(
      spacing: (json['lx'] as num?)?.toDouble(),
      start: offset(json['po']),
      padding: switch (json['pp']) {
        [final num x, final num y] => EdgeInsets.symmetric(
          horizontal: x.toDouble(),
          vertical: y.toDouble(),
        ),
        [final num left, final num top, final num right, final num bottom] =>
          EdgeInsets.fromLTRB(
            left.toDouble(),
            top.toDouble(),
            right.toDouble(),
            bottom.toDouble(),
          ),
        _ => EdgeInsets.zero,
      },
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
      logFineLines: json['lf'] != false,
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
      other.reverseY == reverseY &&
      other.logFineLines == logFineLines &&
      other.printMagnify == printMagnify &&
      other.printMargins == printMargins;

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
    logFineLines,
    printMagnify,
    printMargins,
  );
}

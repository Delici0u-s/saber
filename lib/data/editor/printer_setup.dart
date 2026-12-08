import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// What a printer does with a page's edges it can't print on.
enum PrinterMarginMode {
  /// It shrinks the page to fit inside its margins.
  shrink,

  /// It prints at 100 %, leaving out what's in its margins.
  cut,
}

/// The printer exported pages are for (see [Stows.printerSetup]): its paper
/// and the margins it can't print on, in mm, and what it does about them.
/// Exports are adjusted so the part of a page that's printed prints true to
/// size (see [printedPart]).
class PrinterSetup {
  const new({
    this.paper = Size.zero,
    this.margins = EdgeInsets.zero,
    this.mode = .shrink,
    this.fitEverything = false,
  });

  /// The paper, in mm.
  final Size paper;

  /// What the printer can't print on, in mm.
  final EdgeInsets margins;
  final PrinterMarginMode mode;

  /// For a printer that shrinks pages: whether all of a page is printed,
  /// a little smaller than it is (only the pattern is drawn bigger to make
  /// up for it), instead of the middle of it true to size, the edges lost.
  final bool fitEverything;

  /// No printer set up: patterns are exported as they are.
  static const none = PrinterSetup();

  /// The part of [paper] printed on, in mm.
  Size get printable => margins.deflateSize(paper);

  /// Whether this setup is usable: a paper with room left inside the
  /// margins.
  bool get isValid =>
      !paper.isEmpty && printable.width > 0 && printable.height > 0;

  /// How much the printer shrinks a page ([PrinterMarginMode.shrink]): the
  /// smaller of the two ratios, as the page keeps its shape. 1 if it
  /// doesn't (or isn't set up).
  double get scale => isValid && mode == .shrink
      ? min(printable.width / paper.width, printable.height / paper.height)
      : 1;

  /// How much exports draw a page bigger about its middle, so a printer
  /// shrinking it prints the middle true to size: 1 unless it shrinks and
  /// not [fitEverything].
  double get pageMagnify =>
      isValid && mode == .shrink && !fitEverything ? 1 / scale : 1;

  /// How much smaller patterns print (so exports draw them bigger), for a
  /// printer that shrinks pages and [fitEverything]: 1 otherwise, as the
  /// pattern then prints true to size with the rest (see [pageMagnify]).
  double get patternScale => fitEverything ? scale : 1;

  /// The part of a page of [pageSize] (in page units, [mmToUnits]
  /// converting mm to them) that's printed, or null if all of it is.
  Rect? printedPart(Size pageSize, double Function(double mm) mmToUnits) {
    if (!isValid) return null;
    final page = Offset.zero & pageSize;
    return switch (mode) {
      .cut => Rect.fromLTRB(
        mmToUnits(margins.left),
        mmToUnits(margins.top),
        pageSize.width - mmToUnits(margins.right),
        pageSize.height - mmToUnits(margins.bottom),
      ).intersect(page),
      .shrink when fitEverything || scale == 1 => null,
      .shrink => Rect.fromCenter(
        center: page.center,
        width: pageSize.width * scale,
        height: pageSize.height * scale,
      ),
    };
  }

  /// The margins a pattern keeps clear of ([PrinterMarginMode.cut]), in
  /// mm: none if the printer shrinks pages instead.
  EdgeInsets get cutMargins =>
      isValid && mode == .cut ? margins : EdgeInsets.zero;

  PrinterSetup copyWith({
    Size? paper,
    EdgeInsets? margins,
    PrinterMarginMode? mode,
    bool? fitEverything,
  }) => PrinterSetup(
    paper: paper ?? this.paper,
    margins: margins ?? this.margins,
    mode: mode ?? this.mode,
    fitEverything: fitEverything ?? this.fitEverything,
  );

  Map<String, Object> toJson() => {
    'paper': [paper.width, paper.height],
    'margins': [margins.left, margins.top, margins.right, margins.bottom],
    'mode': mode.name,
    if (fitEverything) 'fit': true,
  };

  /// [toJson] as a string, for [Stows.printerSetup]; empty for [none].
  String encode() => this == none ? '' : jsonEncode(toJson());

  /// The setup [encode]d in [string], or [none] if it can't be read.
  factory decode(String string) {
    try {
      final json = jsonDecode(string) as Map<String, dynamic>;
      final [num width, num height] = json['paper'] as List;
      final [num left, num top, num right, num bottom] =
          json['margins'] as List;
      return PrinterSetup(
        paper: Size(width.toDouble(), height.toDouble()),
        margins: EdgeInsets.fromLTRB(
          left.toDouble(),
          top.toDouble(),
          right.toDouble(),
          bottom.toDouble(),
        ),
        mode: PrinterMarginMode.values.asNameMap()[json['mode']] ?? .shrink,
        fitEverything: json['fit'] == true,
      );
    } on Object {
      return none;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is PrinterSetup &&
      other.paper == paper &&
      other.margins == margins &&
      other.mode == mode &&
      other.fitEverything == fitEverything;

  @override
  int get hashCode => Object.hash(paper, margins, mode, fitEverything);
}

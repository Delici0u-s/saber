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
/// Exports adjust the background pattern so it prints true to size.
class PrinterSetup {
  const new({
    this.paper = Size.zero,
    this.margins = EdgeInsets.zero,
    this.mode = .shrink,
  });

  /// The paper, in mm.
  final Size paper;

  /// What the printer can't print on, in mm.
  final EdgeInsets margins;
  final PrinterMarginMode mode;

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

  /// The margins a pattern keeps clear of ([PrinterMarginMode.cut]), in
  /// mm: none if the printer shrinks pages instead.
  EdgeInsets get cutMargins =>
      isValid && mode == .cut ? margins : EdgeInsets.zero;

  PrinterSetup copyWith({
    Size? paper,
    EdgeInsets? margins,
    PrinterMarginMode? mode,
  }) => PrinterSetup(
    paper: paper ?? this.paper,
    margins: margins ?? this.margins,
    mode: mode ?? this.mode,
  );

  Map<String, Object> toJson() => {
    'paper': [paper.width, paper.height],
    'margins': [margins.left, margins.top, margins.right, margins.bottom],
    'mode': mode.name,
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
      other.mode == mode;

  @override
  int get hashCode => Object.hash(paper, margins, mode);
}

import 'package:flutter/foundation.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:sbn/canvas_background_pattern.dart';

/// A background pattern with everything that says how it's drawn: the
/// note's (see [EditorCoreInfo.notePattern]), or a page's own (see
/// [EditorPage.pattern]).
@immutable
class PagePattern {
  const new({
    required this.pattern,
    required this.lineHeight,
    required this.lineThickness,
    this.layout = .none,
  });

  final CanvasBackgroundPattern pattern;

  /// The whole-unit spacing (see [PatternLayout.spacingFor]), also the
  /// height of typed text's lines.
  final int lineHeight;
  final int lineThickness;
  final PatternLayout layout;

  PagePattern copyWith({
    CanvasBackgroundPattern? pattern,
    int? lineHeight,
    int? lineThickness,
    PatternLayout? layout,
  }) => PagePattern(
    pattern: pattern ?? this.pattern,
    lineHeight: lineHeight ?? this.lineHeight,
    lineThickness: lineThickness ?? this.lineThickness,
    layout: layout ?? this.layout,
  );

  /// Saved with the same names as the note's pattern.
  Map<String, dynamic> toJson() => {
    'p': pattern.name,
    'l': lineHeight,
    'lt': lineThickness,
    ...layout.toJson(),
  };

  /// Read from [toJson], with what's missing taken from [fallback].
  factory fromJson(
    Map<String, dynamic> json, {
    required PagePattern fallback,
  }) => PagePattern(
    pattern: json.containsKey('p')
        ? CanvasBackgroundPattern.fromName(json['p'] as String?)
        : fallback.pattern,
    lineHeight: json['l'] as int? ?? fallback.lineHeight,
    lineThickness: json['lt'] as int? ?? fallback.lineThickness,
    layout: PatternLayout.fromJson(json),
  );

  @override
  bool operator ==(Object other) =>
      other is PagePattern &&
      other.pattern == pattern &&
      other.lineHeight == lineHeight &&
      other.lineThickness == lineThickness &&
      other.layout == layout;

  @override
  int get hashCode => Object.hash(pattern, lineHeight, lineThickness, layout);
}

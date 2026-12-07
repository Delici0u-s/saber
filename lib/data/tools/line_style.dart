/// How a stroke is drawn along its length.
///
/// Saved in notes by [name], so values can be reordered but not renamed.
enum LineStyle {
  solid([]),
  dashed([3, 2]),
  dotted([0, 2]),
  dashDot([3, 1.5, 0, 1.5]);

  new(this.pattern);

  /// Lengths that are alternately drawn and skipped, in multiples of the
  /// stroke's size, starting with a drawn one. A drawn length of 0 is a dot.
  /// Empty for [solid].
  final List<double> pattern;

  /// [pattern] with its skipped lengths [gapScale] times as long (see
  /// [Stroke.lineGap]).
  List<double> patternWithGaps(double gapScale) => [
    for (final (i, length) in pattern.indexed)
      if (i.isOdd) length * gapScale else length,
  ];

  /// The usual gap scale (see [patternWithGaps]), and the range and steps
  /// it can be set in.
  static const defaultGap = 1.0, gapStep = 0.25;
  static const gapRange = (min: 0.5, max: 10.0);

  /// The style saved as [json] (its [name]), or [solid] if unknown.
  static LineStyle fromJson(Object? json) => values.asNameMap()[json] ?? .solid;
}

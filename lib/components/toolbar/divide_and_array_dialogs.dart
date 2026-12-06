import 'package:material_ui/material_ui.dart';
import 'package:saber/components/number_field.dart';
import 'package:saber/data/editor/divide_and_array.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/i18n/strings.g.dart';

/// Asks how many parts to divide [divisible] into (see [Divisible]): the
/// new lines, or null if cancelled.
Future<List<(Offset, Offset)>?> showDivideDialog(
  BuildContext context,
  Divisible divisible,
) => showDialog(
  context: context,
  builder: (context) => _DivideDialog(divisible: divisible),
);

class _DivideDialog extends StatefulWidget {
  const new({required this.divisible});

  final Divisible divisible;

  @override
  State<_DivideDialog> createState() => _DivideDialogState();
}

class _DivideDialogState extends State<_DivideDialog> {
  /// Parts of a line, or columns of a box.
  var parts = _default;

  /// Rows of a box.
  var rows = Divisible.partsRange.min;

  static const _default = 2;

  static int? _parts(double value) {
    const range = Divisible.partsRange;
    final parts = value.round();
    return value == parts && parts >= range.min && parts <= range.max
        ? parts
        : null;
  }

  List<(Offset, Offset)> get lines => switch (widget.divisible) {
    final DivisibleLine line => line.marks(parts),
    final DivisibleBox box => box.lines(columns: parts, rows: rows),
  };

  @override
  Widget build(BuildContext context) {
    final strings = t.editor.selectionBar;
    final isBox = widget.divisible is DivisibleBox;
    return AlertDialog(
      title: Text(strings.divideTitle),
      content: Column(
        mainAxisSize: .min,
        children: [
          NumberField(
            label: isBox ? strings.columns : strings.parts,
            value: parts.toDouble(),
            decimals: 0,
            onChanged: (value) =>
                setState(() => parts = _parts(value) ?? parts),
          ),
          if (isBox)
            NumberField(
              label: strings.rows,
              value: rows.toDouble(),
              decimals: 0,
              onChanged: (value) =>
                  setState(() => rows = _parts(value) ?? rows),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.common.cancel),
        ),
        TextButton(
          onPressed: lines.isEmpty ? null : () => Navigator.pop(context, lines),
          child: Text(strings.apply),
        ),
      ],
    );
  }
}

/// Asks how to repeat a selection (see [arrayOffsets]): how many in all,
/// which way, and the gap between them in page units; null if cancelled.
Future<({int count, ArrayDirection direction, double gap})?> showArrayDialog(
  BuildContext context,
) => showDialog(context: context, builder: (context) => const _ArrayDialog());

class _ArrayDialog extends StatefulWidget {
  const new();

  @override
  State<_ArrayDialog> createState() => _ArrayDialogState();
}

class _ArrayDialogState extends State<_ArrayDialog> {
  var count = arrayCountRange.min;
  var direction = ArrayDirection.right;
  var gapMm = 0.0;

  @override
  Widget build(BuildContext context) {
    final strings = t.editor.selectionBar;
    return AlertDialog(
      title: Text(strings.arrayTitle),
      content: Column(
        mainAxisSize: .min,
        crossAxisAlignment: .stretch,
        children: [
          NumberField(
            label: strings.count,
            value: count.toDouble(),
            decimals: 0,
            onChanged: (value) {
              const range = arrayCountRange;
              final count = value.round();
              if (value == count && count >= range.min && count <= range.max) {
                setState(() => this.count = count);
              }
            },
          ),
          const SizedBox(height: 8),
          Text(strings.direction),
          SegmentedButton<ArrayDirection>(
            segments: [
              ButtonSegment(value: .right, label: Text(strings.right)),
              ButtonSegment(value: .down, label: Text(strings.down)),
            ],
            selected: {direction},
            onSelectionChanged: (selected) =>
                setState(() => direction = selected.single),
          ),
          NumberField(
            label: strings.gap,
            suffix: 'mm',
            value: gapMm,
            onChanged: (value) => setState(() => gapMm = value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.common.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, (
            count: count,
            direction: direction,
            gap: EditorPage.mmToExactUnits(gapMm),
          )),
          child: Text(strings.apply),
        ),
      ],
    );
  }
}

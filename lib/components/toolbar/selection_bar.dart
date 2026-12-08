import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/number_field.dart';
import 'package:saber/components/theming/adaptive_icon.dart';
import 'package:saber/components/toolbar/size_picker.dart';
import 'package:saber/data/editor/divide_and_array.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:saber/data/extensions/axis_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';

class SelectionBar extends StatefulWidget {
  final VoidCallback duplicateSelection;
  final VoidCallback deleteSelection;

  /// Copies the selection to paste into any note.
  final VoidCallback copySelection;

  /// Scales the selected strokes' widths by a factor, relative to their
  /// widths when the slider was grabbed; [finishThickness] when it's let go.
  final ValueChanged<double> changeThickness;
  final VoidCallback finishThickness;

  /// Dividing and repeating the selection.
  final SelectionAdditions additions;

  /// Opens the selected picture's options, if a picture alone is selected.
  final VoidCallback? imageOptions;

  /// How far the selection is turned from how it was drawn or added, in
  /// degrees, and turning it to a value; null if it can't be turned.
  final double? rotation;
  final ValueChanged<double> rotateTo;

  const new({
    super.key,
    required this.duplicateSelection,
    required this.deleteSelection,
    required this.copySelection,
    required this.changeThickness,
    required this.finishThickness,
    required this.additions,
    this.imageOptions,
    this.rotation,
    required this.rotateTo,
  });

  @override
  State<SelectionBar> createState() => _SelectionBarState();
}

/// What the bar shows options for instead of its buttons.
enum _Adding { divide, repeat, rotate }

/// How much the rotation stepper turns by per tap, and how far either way
/// it goes, in degrees.
const rotationStep = 1.0, rotationLimit = 180.0;

class _SelectionBarState extends State<SelectionBar> {
  _Adding? _adding;

  /// What's being divided, from when dividing started.
  Divisible? _divisible;
  var _divide = SelectionAdditions.defaultDivide;
  var _repeat = SelectionAdditions.defaultRepeat;

  void _start(_Adding adding) {
    setState(() => _adding = adding);
    switch (adding) {
      case .divide:
        _divisible = widget.additions.divisible;
        _divide = SelectionAdditions.defaultDivide;
        widget.additions.previewDivide(_divide);
      case .repeat:
        _repeat = SelectionAdditions.defaultRepeat;
        widget.additions.previewRepeat(_repeat);
      case .rotate:
        break; // Turned as the value changes, each change undoable.
    }
  }

  /// The preview to show next frame, if the options changed since the last
  /// one: changes come faster than previews (e.g. while dragging) and only
  /// the latest is shown, so the page keeps up.
  VoidCallback? _pendingPreview;

  void _preview(VoidCallback preview) {
    final scheduled = _pendingPreview != null;
    _pendingPreview = preview;
    if (scheduled) return;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      final preview = _pendingPreview;
      _pendingPreview = null;
      if (mounted && _adding != null) preview?.call();
    });
  }

  void _finish({required bool keep}) {
    _pendingPreview?.call();
    _pendingPreview = null;
    widget.additions.finish(keep: keep);
    setState(() => _adding = null);
  }

  /// How long what's divided is, in mm: a line's length, or a box's width
  /// ([across]) and height ([down]).
  ({double across, double? down}) get _lengthsMm => switch (_divisible) {
    final DivisibleLine line => (
      across: EditorPage.unitsToMm(line.length),
      down: null,
    ),
    final DivisibleBox box => (
      across: EditorPage.unitsToMm(box.width),
      down: EditorPage.unitsToMm(box.height),
    ),
    null => (across: 0, down: null),
  };

  DivideOptions _withDivide({
    int? parts,
    int? rows,
    bool? byLength,
    double? partMm,
    double? rowMm,
  }) => (
    parts: parts ?? _divide.parts,
    rows: rows ?? _divide.rows,
    byLength: byLength ?? _divide.byLength,
    partMm: partMm ?? _divide.partMm,
    rowMm: rowMm ?? _divide.rowMm,
  );

  /// Switches between dividing into a number of parts and by length,
  /// starting from parts as long as the ones shown.
  void _toggleDivideByLength() {
    if (_divide.byLength) {
      _setDivide(_withDivide(byLength: false));
      return;
    }
    const step = PatternLayout.mmStep;
    double lengthFor(int parts, double length) => max(
      Divisible.shortestStep(length, step),
      (length / parts / step).round() * step,
    );
    final lengths = _lengthsMm;
    _setDivide(
      _withDivide(
        byLength: true,
        partMm: lengthFor(_divide.parts, lengths.across),
        rowMm: lengths.down == null
            ? null
            : lengthFor(_divide.rows, lengths.down!),
      ),
    );
  }

  /// A length in mm to divide [lengthMm] by.
  Widget _lengthStepper(
    String label,
    double value,
    double lengthMm,
    ValueChanged<double> onChanged,
  ) => NumberStepper(
    label: label,
    suffix: t.editor.rulerOptions.mm,
    value: value,
    step: PatternLayout.mmStep,
    min: Divisible.shortestStep(lengthMm, PatternLayout.mmStep),
    max: max(lengthMm, PatternLayout.mmStep),
    decimals: 1,
    onChanged: onChanged,
  );

  void _setDivide(DivideOptions divide) {
    setState(() => _divide = divide);
    _preview(() => widget.additions.previewDivide(divide));
  }

  void _setRepeat(RepeatOptions repeat) {
    setState(() => _repeat = repeat);
    _preview(() => widget.additions.previewRepeat(repeat));
  }

  @override
  void dispose() {
    // The selection ended: what's shown stays (as it is: a later preview
    // would be of a selection that's gone).
    _pendingPreview = null;
    if (_adding != null) widget.additions.finish(keep: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final axis = stows.editorToolbarAlignment.value.axis.opposite;
    final strings = t.editor.selectionBar;
    final buttonStyle = TextButton.styleFrom(
      foregroundColor: ColorScheme.of(context).secondary,
      backgroundColor: Colors.transparent,
      shape: const CircleBorder(),
    );
    final children = switch (_adding) {
      null => [
        if (widget.imageOptions case final imageOptions?)
          IconButton(
            onPressed: imageOptions,
            style: buttonStyle,
            tooltip: t.editor.imageOptions.title,
            icon: const Icon(Icons.tune),
          ),
        IconButton(
          onPressed: widget.duplicateSelection,
          style: buttonStyle,
          tooltip: strings.duplicate,
          icon: const AdaptiveIcon(
            icon: Icons.content_copy,
            cupertinoIcon: CupertinoIcons.doc_on_clipboard,
          ),
        ),
        IconButton(
          onPressed: widget.copySelection,
          style: buttonStyle,
          tooltip: strings.copy,
          icon: const Icon(Icons.copy_all),
        ),
        IconButton(
          onPressed: widget.deleteSelection,
          style: buttonStyle,
          tooltip: strings.delete,
          icon: const AdaptiveIcon(
            icon: Icons.delete,
            cupertinoIcon: CupertinoIcons.delete,
          ),
        ),
        IconButton(
          onPressed: widget.additions.divisible != null
              ? () => _start(.divide)
              : null,
          style: buttonStyle,
          tooltip: widget.additions.divisible != null
              ? strings.divide
              : strings.divideUnavailable,
          icon: const Icon(Icons.calendar_view_week),
        ),
        IconButton(
          onPressed: () => _start(.repeat),
          style: buttonStyle,
          tooltip: strings.array,
          icon: const Icon(Icons.dynamic_feed),
        ),
        IconButton(
          onPressed: widget.rotation != null ? () => _start(.rotate) : null,
          style: buttonStyle,
          tooltip: strings.rotation,
          icon: const Icon(Icons.rotate_right),
        ),
        _ThicknessSlider(
          axis: axis,
          change: widget.changeThickness,
          finish: widget.finishThickness,
        ),
      ],
      .divide => [
        IconButton(
          tooltip: _divide.byLength ? strings.byParts : strings.byLength,
          icon: Icon(_divide.byLength ? Icons.tag : Icons.straighten),
          onPressed: _toggleDivideByLength,
        ),
        if (!_divide.byLength) ...[
          _count(
            _divisible is DivisibleBox ? strings.columns : strings.parts,
            _divide.parts,
            Divisible.partsRange,
            (parts) => _setDivide(_withDivide(parts: parts)),
          ),
          if (_divisible is DivisibleBox)
            _count(
              strings.rows,
              _divide.rows,
              Divisible.partsRange,
              (rows) => _setDivide(_withDivide(rows: rows)),
            ),
        ] else ...[
          _lengthStepper(
            _divisible is DivisibleBox ? strings.columnWidth : strings.every,
            _divide.partMm,
            _lengthsMm.across,
            (partMm) => _setDivide(_withDivide(partMm: partMm)),
          ),
          if (_lengthsMm.down case final down?)
            _lengthStepper(
              strings.rowHeight,
              _divide.rowMm,
              down,
              (rowMm) => _setDivide(_withDivide(rowMm: rowMm)),
            ),
        ],
        ..._finishButtons,
      ],
      .rotate => [
        NumberStepper(
          label: strings.rotation,
          suffix: '°',
          value: widget.rotation ?? 0,
          step: rotationStep,
          min: -rotationLimit,
          max: rotationLimit,
          decimals: 1,
          onChanged: widget.rotateTo,
        ),
        // Only once it's turned.
        if ((widget.rotation ?? 0) != 0)
          IconButton(
            tooltip: strings.rotationReset,
            icon: const Icon(Icons.restart_alt),
            onPressed: () => widget.rotateTo(0),
          ),
        IconButton(
          tooltip: t.common.done,
          icon: const Icon(Icons.check),
          onPressed: () => setState(() => _adding = null),
        ),
      ],
      .repeat => [
        _count(
          strings.across,
          _repeat.across,
          (min: arrayCountRange.min, max: arrayMaxAlong(_repeat.down)),
          (across) => _setRepeat((
            across: across,
            down: _repeat.down,
            leftward: _repeat.leftward,
            upward: _repeat.upward,
            gapMm: _repeat.gapMm,
          )),
        ),
        IconButton(
          tooltip: strings.directionAcross,
          icon: Icon(_repeat.leftward ? Icons.arrow_back : Icons.arrow_forward),
          onPressed: () => _setRepeat((
            across: _repeat.across,
            down: _repeat.down,
            leftward: !_repeat.leftward,
            upward: _repeat.upward,
            gapMm: _repeat.gapMm,
          )),
        ),
        _count(
          strings.down,
          _repeat.down,
          (min: arrayCountRange.min, max: arrayMaxAlong(_repeat.across)),
          (down) => _setRepeat((
            across: _repeat.across,
            down: down,
            leftward: _repeat.leftward,
            upward: _repeat.upward,
            gapMm: _repeat.gapMm,
          )),
        ),
        IconButton(
          tooltip: strings.directionDown,
          icon: Icon(
            _repeat.upward ? Icons.arrow_upward : Icons.arrow_downward,
          ),
          onPressed: () => _setRepeat((
            across: _repeat.across,
            down: _repeat.down,
            leftward: _repeat.leftward,
            upward: !_repeat.upward,
            gapMm: _repeat.gapMm,
          )),
        ),
        NumberStepper(
          label: strings.gap,
          suffix: t.editor.rulerOptions.mm,
          value: _repeat.gapMm,
          step: PatternLayout.mmStep,
          min: 0,
          decimals: 1,
          onChanged: (gapMm) => _setRepeat((
            across: _repeat.across,
            down: _repeat.down,
            leftward: _repeat.leftward,
            upward: _repeat.upward,
            gapMm: gapMm,
          )),
        ),
        ..._finishButtons,
      ],
    };
    return Flex(
      direction: axis,
      mainAxisAlignment: .center,
      mainAxisSize: .min,
      children: children,
    );
  }

  Widget _count(
    String label,
    int value,
    ({int min, int max}) range,
    ValueChanged<int> onChanged,
  ) => NumberStepper(
    label: label,
    value: value.toDouble(),
    step: 1,
    min: range.min.toDouble(),
    max: range.max.toDouble(),
    onChanged: (value) => onChanged(value.round()),
  );

  List<Widget> get _finishButtons => [
    IconButton(
      tooltip: t.common.cancel,
      icon: const Icon(Icons.close),
      onPressed: () => _finish(keep: false),
    ),
    IconButton(
      tooltip: t.common.done,
      icon: const Icon(Icons.check),
      onPressed: () => _finish(keep: true),
    ),
  ];
}

/// A slider from [_minFactor] to [_maxFactor] times the selection's
/// thickness, back in the middle (×1) whenever it's let go.
class _ThicknessSlider extends StatefulWidget {
  const new({required this.axis, required this.change, required this.finish});

  final Axis axis;
  final ValueChanged<double> change;
  final VoidCallback finish;

  static const _minFactor = 0.5, _maxFactor = 3.0;

  @override
  State<_ThicknessSlider> createState() => _ThicknessSliderState();
}

class _ThicknessSliderState extends State<_ThicknessSlider> {
  /// The factor's logarithm, so ×0.5 and ×2 are as far from ×1.
  var _logFactor = 0.0;

  double get _factor => exp(_logFactor);

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final horizontal = widget.axis == Axis.horizontal;
    return Flex(
      direction: widget.axis,
      mainAxisSize: .min,
      children: [
        Column(
          children: [
            Text(
              t.editor.selectionBar.thickness,
              style: TextStyle(
                color: colorScheme.onSurface.withValues(alpha: 0.8),
                fontSize: 10,
                height: 1,
              ),
            ),
            Text('×${_factor.toStringAsFixed(1)}'),
          ],
        ),
        RotatedBox(
          quarterTurns: horizontal ? 0 : 1,
          child: SizedBox(
            width: SizePicker.largeLength,
            child: Slider(
              min: log(_ThicknessSlider._minFactor),
              max: log(_ThicknessSlider._maxFactor),
              value: _logFactor,
              onChanged: (logFactor) {
                setState(() => _logFactor = logFactor);
                widget.change(_factor);
              },
              onChangeEnd: (_) {
                widget.finish();
                setState(() => _logFactor = 0);
              },
            ),
          ),
        ),
      ],
    );
  }
}

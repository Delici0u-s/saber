import 'package:material_ui/material_ui.dart';

/// A field for a decimal number (a comma works as the decimal point too),
/// set when what's typed is a number.
///
/// With a [step], it can also be changed without the keyboard: with its
/// − and + buttons, or by dragging across it sideways (a [fineStep] per
/// [NumberStepping.dragPerStep]).
class NumberField extends StatefulWidget {
  const new({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.suffix,
    this.helper,
    this.suffixIcon,
    this.decimals = defaultDecimals,
    this.step,
    this.fineStep,
    this.min,
    this.max,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final String? suffix, helper;
  final Widget? suffixIcon;

  /// Decimals shown.
  final int decimals;

  /// How much − and + (and dragging) change the value, or null for neither.
  final double? step;

  /// How much dragging changes the value, if finer than [step].
  final double? fineStep;

  /// The range − and + (and dragging) keep to.
  final double? min, max;

  static const defaultDecimals = 2;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final _controller = TextEditingController(
    text: formatNumber(widget.value, widget.decimals),
  );

  @override
  void didUpdateWidget(NumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    _showValue(_controller, widget.value, widget.decimals);
  }

  final _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  NumberStepping? get _stepping => switch (widget.step) {
    final step? => NumberStepping(
      value: widget.value,
      step: step,
      fineStep: widget.fineStep,
      min: widget.min,
      max: widget.max,
      onChanged: widget.onChanged,
    ),
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final stepping = _stepping;
    final field = TextField(
      controller: _controller,
      focusNode: _focusNode,
      // Dragging sideways changes the value instead.
      scrollPhysics: stepping == null
          ? null
          : const NeverScrollableScrollPhysics(),
      keyboardType: const .numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: widget.label,
        suffixText: widget.suffix,
        suffixIcon: stepping == null ? widget.suffixIcon : null,
        helperText: widget.helper,
        helperMaxLines: 3,
      ),
      onChanged: (text) {
        final value = parseNumber(text);
        if (value != null) widget.onChanged(value);
      },
    );
    return Padding(
      padding: const .symmetric(vertical: 4),
      child: stepping == null
          ? field
          // The buttons beside the field, which ignores the pointer until
          // tapped (see [NumberStepping.draggable]).
          : Row(
              children: [
                stepping.button(context, -1),
                Expanded(
                  child: stepping.draggable(field, focusNode: _focusNode),
                ),
                stepping.button(context, 1),
                ?widget.suffixIcon,
              ],
            ),
    );
  }
}

/// A small number with − and + either side, for a toolbar: drag across it
/// sideways to change it too, or tap it to type.
class NumberStepper extends StatefulWidget {
  const new({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.step,
    this.fineStep,
    this.min,
    this.max,
    this.decimals = 0,
    this.suffix,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final double step;

  /// How much dragging changes the value, if finer than [step].
  final double? fineStep;
  final double? min, max;
  final int decimals;
  final String? suffix;

  @override
  State<NumberStepper> createState() => _NumberStepperState();
}

class _NumberStepperState extends State<NumberStepper> {
  late final _controller = TextEditingController(
    text: formatNumber(widget.value, widget.decimals),
  );

  @override
  void didUpdateWidget(NumberStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    _showValue(_controller, widget.value, widget.decimals);
  }

  final _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stepping = NumberStepping(
      value: widget.value,
      step: widget.step,
      fineStep: widget.fineStep,
      min: widget.min,
      max: widget.max,
      onChanged: widget.onChanged,
    );
    final style = TextTheme.of(context).bodyLarge!;
    // As wide as its widest value.
    final widest = [widget.value, ?widget.min, ?widget.max]
        .map((value) => formatNumber(value, widget.decimals))
        .reduce((a, b) => a.length >= b.length ? a : b);
    // The suffix is laid out beside the value, in the same style.
    final painter = TextPainter(
      text: TextSpan(text: '$widest${widget.suffix ?? ''}', style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final colorScheme = ColorScheme.of(context);
    return Column(
      mainAxisSize: .min,
      children: [
        Text(
          widget.label,
          style: TextStyle(
            color: colorScheme.onSurface.withValues(alpha: 0.8),
            fontSize: 10,
            height: 1,
          ),
        ),
        Row(
          mainAxisSize: .min,
          children: [
            stepping.button(context, -1),
            stepping.draggable(
              SizedBox(
                width: painter.width + painter.height,
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  // Dragging sideways changes the value instead.
                  scrollPhysics: const NeverScrollableScrollPhysics(),
                  textAlign: .center,
                  style: style,
                  keyboardType: .numberWithOptions(
                    decimal: widget.decimals > 0,
                  ),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    suffixText: widget.suffix,
                    suffixStyle: style.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  onChanged: (text) {
                    final value = parseNumber(text);
                    if (value != null) widget.onChanged(stepping.clamp(value));
                  },
                ),
              ),
              focusNode: _focusNode,
            ),
            stepping.button(context, 1),
          ],
        ),
      ],
    );
  }
}

/// Changing [value] by [step]s, within [min] and [max]: buttons, and
/// dragging sideways by [fineStep]s.
class NumberStepping {
  const new({
    required this.value,
    required this.step,
    required this.onChanged,
    double? fineStep,
    this.min,
    this.max,
  }) : fineStep = fineStep ?? step;

  final double value, step, fineStep;
  final double? min, max;
  final ValueChanged<double> onChanged;

  /// How far a drag goes for a step, in logical pixels.
  static const dragPerStep = 12.0;

  /// How close to a whole number the steps per unit must be to count as one.
  static const _wholeTolerance = 1e-9;

  /// [value] within [min] and [max] (either may be missing).
  double clamp(double value) {
    if (min case final min? when value < min) return min;
    if (max case final max? when value > max) return max;
    return value;
  }

  /// [value] moved by [steps] of [by] (or [step]), onto a whole number of
  /// them: the first step from between two goes to the next one that way.
  double stepped(int steps, {double? by}) {
    final size = by ?? step;
    final at = value / size;
    final count =
        switch (steps.sign) {
          1 => (at + _wholeTolerance).floor(),
          -1 => (at - _wholeTolerance).ceil(),
          _ => at.round(),
        } +
        steps;
    // Divided by a whole number of steps per unit where there is one, so
    // e.g. 0.1 steps give 1.4 and not 1.4000000000000001.
    final perUnit = 1 / size;
    return clamp(
      (perUnit - perUnit.round()).abs() < _wholeTolerance
          ? count / perUnit.round()
          : count * size,
    );
  }

  /// A − (for [direction] -1) or + button.
  Widget button(BuildContext context, int direction) {
    final next = stepped(direction);
    return IconButton(
      visualDensity: .compact,
      icon: Icon(direction < 0 ? Icons.remove : Icons.add),
      onPressed: next == value ? null : () => onChanged(next),
    );
  }

  /// [child], a field typed in with [focusNode], changed by dragging
  /// across it sideways. A tap starts typing.
  Widget draggable(Widget child, {required FocusNode focusNode}) =>
      _DragToStep(stepping: this, focusNode: focusNode, child: child);
}

class _DragToStep extends StatefulWidget {
  const new({
    required this.stepping,
    required this.focusNode,
    required this.child,
  });

  final NumberStepping stepping;
  final FocusNode focusNode;
  final Widget child;

  @override
  State<_DragToStep> createState() => _DragToStepState();
}

class _DragToStepState extends State<_DragToStep> {
  /// Where the drag started and the value then.
  ({double x, double value})? _start;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(_DragToStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_focusChanged);
      widget.focusNode.addListener(_focusChanged);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_focusChanged);
    super.dispose();
  }

  void _focusChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    // While typing, the field has the pointer to itself. (The same widgets
    // either way, so the field keeps its state when it's tapped.)
    final typing = widget.focusNode.hasFocus;
    return GestureDetector(
      behavior: .opaque,
      dragStartBehavior: .down,
      onTap: typing ? null : widget.focusNode.requestFocus,
      onHorizontalDragStart: typing
          ? null
          : (details) => _start = (
              x: details.globalPosition.dx,
              value: widget.stepping.value,
            ),
      onHorizontalDragUpdate: typing
          ? null
          : (details) {
              final start = _start;
              if (start == null) return;
              final steps =
                  ((details.globalPosition.dx - start.x) /
                          NumberStepping.dragPerStep)
                      .truncate();
              final stepping = widget.stepping;
              final value = NumberStepping(
                value: start.value,
                step: stepping.step,
                min: stepping.min,
                max: stepping.max,
                onChanged: stepping.onChanged,
              ).stepped(steps, by: stepping.fineStep);
              if (steps != 0 && value != stepping.value) {
                stepping.onChanged(value);
              }
            },
      onHorizontalDragEnd: (_) => _start = null,
      onHorizontalDragCancel: () => _start = null,
      child: IgnorePointer(ignoring: !typing, child: widget.child),
    );
  }
}

/// [value] with at most [decimals] decimals, without trailing zeros.
String formatNumber(double value, int decimals) => value
    .toStringAsFixed(decimals)
    .replaceFirst(RegExp(r'\.0*$|(?<=\.\d*[1-9])0+$'), '');

/// The number in [text] (a comma for a decimal point too), or null.
double? parseNumber(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  return value != null && value.isFinite ? value : null;
}

/// Shows [value] in [controller] if it was changed elsewhere (not by
/// typing there).
void _showValue(TextEditingController controller, double value, int decimals) {
  if (parseNumber(controller.text) == value) return;
  controller.text = formatNumber(value, decimals);
}

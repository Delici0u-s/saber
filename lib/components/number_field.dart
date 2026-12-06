import 'package:material_ui/material_ui.dart';

/// A field for a decimal number (a comma works as the decimal point too),
/// set when what's typed is a number.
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
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final String? suffix, helper;
  final Widget? suffixIcon;

  /// Decimals shown.
  final int decimals;

  static const defaultDecimals = 2;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final _controller = TextEditingController(text: _format(widget.value));

  String _format(double value) => value
      .toStringAsFixed(widget.decimals)
      .replaceFirst(RegExp(r'\.?0+$'), '');

  @override
  void didUpdateWidget(NumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Changed elsewhere (not by typing here).
    if (double.tryParse(_controller.text.replaceAll(',', '.')) !=
        widget.value) {
      final text = _format(widget.value);
      if (double.tryParse(text) != double.tryParse(_controller.text)) {
        _controller.text = text;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .symmetric(vertical: 4),
    child: TextField(
      controller: _controller,
      keyboardType: const .numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: widget.label,
        suffixText: widget.suffix,
        suffixIcon: widget.suffixIcon,
        helperText: widget.helper,
        helperMaxLines: 3,
      ),
      onChanged: (text) {
        // A comma for a decimal point too.
        final value = double.tryParse(text.replaceAll(',', '.'));
        if (value != null && value.isFinite) widget.onChanged(value);
      },
    ),
  );
}

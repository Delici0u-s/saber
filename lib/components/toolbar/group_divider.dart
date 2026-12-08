import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/toolbar_button.dart';

/// A thin line between groups of toolbar buttons, as long as a button.
class GroupDivider extends StatelessWidget {
  const new({super.key, required this.axis});

  final Axis axis;

  /// The space on either side of the line.
  static const _gap = ToolbarIconButton.innerPadding / 2;

  /// How much room it takes along the toolbar.
  static const length = 2 * _gap + 1;

  @override
  Widget build(BuildContext context) {
    const length =
        ToolbarIconButton.iconSize + 2 * ToolbarIconButton.innerPadding;
    final horizontal = axis == Axis.horizontal;
    return Padding(
      padding: horizontal
          ? const .symmetric(horizontal: _gap)
          : const .symmetric(vertical: _gap),
      child: SizedBox(
        width: horizontal ? 1 : length,
        height: horizontal ? length : 1,
        child: ColoredBox(color: ColorScheme.of(context).outlineVariant),
      ),
    );
  }
}

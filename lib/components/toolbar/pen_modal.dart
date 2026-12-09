import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/theming/uni_icon.dart';
import 'package:saber/components/toolbar/line_style_picker.dart';
import 'package:saber/components/toolbar/opacity_picker.dart';
import 'package:saber/components/toolbar/size_picker.dart';
import 'package:saber/components/toolbar/tool_mode_button.dart';
import 'package:saber/data/extensions/axis_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/data/tools/tool_tabs.dart';
import 'package:saber/i18n/strings.g.dart';

class PenModal extends StatefulWidget {
  const new({
    super.key,
    required this.getTool,
    required this.setTool,
    this.onChanged,
  });

  final Tool Function() getTool;
  final void Function(Pen) setTool;

  /// Called when the pen's size, line style or opacity changes (e.g. to
  /// change selected strokes too).
  final void Function(Pen pen, {required bool done})? onChanged;

  @override
  State<PenModal> createState() => _PenModalState();
}

class _PenModalState extends State<PenModal> {
  /// The scribbles showing how the size follows the pressure.
  static const _scribbleWidth = 32.0, _scribbleAspect = 374 / 508;

  /// The shape pen's toggle (see [ToolTabs.drawsShapes]).
  static const shapePenIcon = Icons.interests_outlined;

  /// Picks the pen's tab's pen: [pencil] or ink (the fountain pen if
  /// [dynamicSize], else the ballpoint), keeping what's set for each.
  void _pick({required bool pencil, required bool dynamicSize}) {
    // Also when restyling selected strokes: the tab's button then draws
    // with it.
    stows.lastPenTabIsPencil.value = pencil;
    if (pencil) {
      final pencil = Pencil.currentPencil..pressureEnabled = dynamicSize;
      stows.lastPencilPressure.value = dynamicSize;
      widget.setTool(pencil);
      return;
    }
    final current = Pen.currentPen;
    widget.setTool(
      current.pressureEnabled == dynamicSize
          ? current
          : dynamicSize
          ? Pen.fountainPen()
          : Pen.ballpointPen(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final axis = stows.editorToolbarAlignment.value.axis.opposite;
    final Tool currentTool = widget.getTool();
    final Pen currentPen;
    if (currentTool is Pen) {
      currentPen = currentTool;
    } else {
      return const SizedBox();
    }

    final onChanged = widget.onChanged == null
        ? null
        : ({required bool done}) => widget.onChanged!(currentPen, done: done);

    return Flex(
      direction: axis,
      mainAxisAlignment: .center,
      children: [
        SizePicker(axis: axis, pen: currentPen, onChanged: onChanged),
        if (currentPen.lineStyleStow != null) ...[
          const SizedBox.square(dimension: 8),
          LineStylePicker(axis: axis, pen: currentPen, onChanged: onChanged),
        ],
        if (currentPen.opacityStow != null) ...[
          const SizedBox.square(dimension: 8),
          OpacityPicker(axis: axis, pen: currentPen, onChanged: onChanged),
        ],
        // The pen's tab: how the size follows the pressure, and ink or
        // pencil (see [ToolTabs.pen]).
        if (ToolTabs.inPenTab(currentPen)) ...[
          const SizedBox.square(dimension: 8),
          for (final dynamicSize in [true, false])
            ToolModeButton(
              selected: currentPen.pressureEnabled == dynamicSize,
              tooltip: dynamicSize
                  ? t.editor.penOptions.dynamicSize
                  : t.editor.penOptions.consistentSize,
              onPressed: () => setState(
                () => _pick(
                  pencil: currentPen is Pencil,
                  dynamicSize: dynamicSize,
                ),
              ),
              icon: SvgPicture.asset(
                dynamicSize
                    ? 'assets/images/scribble_fountain.svg'
                    : 'assets/images/scribble_ballpoint.svg',
                width: _scribbleWidth,
                height: _scribbleWidth * _scribbleAspect,
                theme: SvgTheme(
                  currentColor: ToolModeButton.iconColor(
                    context,
                    selected: currentPen.pressureEnabled == dynamicSize,
                  ),
                ),
              ),
            ),
          const SizedBox.square(dimension: 8),
          // On: the pencil; off: ink.
          ToolModeButton(
            selected: currentPen is Pencil,
            tooltip: t.editor.pens.pencil,
            onPressed: () => setState(
              () => _pick(
                pencil: currentPen is! Pencil,
                dynamicSize: currentPen.pressureEnabled,
              ),
            ),
            icon: const UniIcon(Pencil.pencilIcon),
          ),
          ToolModeButton(
            selected: stows.lastPenTabShapes.value,
            tooltip: t.editor.pens.shapePen,
            onPressed: () => setState(
              () =>
                  stows.lastPenTabShapes.value = !stows.lastPenTabShapes.value,
            ),
            icon: const Icon(shapePenIcon),
          ),
        ],
      ],
    );
  }
}

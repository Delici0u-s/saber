import 'package:material_ui/material_ui.dart';
import 'package:saber/components/theming/uni_icon.dart';
import 'package:saber/components/toolbar/fill_bar.dart';
import 'package:saber/components/toolbar/pen_modal.dart';
import 'package:saber/components/toolbar/tool_mode_button.dart';
import 'package:saber/data/extensions/axis_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/tool_tabs.dart';

/// The highlighter's tab: picks the highlighter, tape, fill or laser
/// pointer ([MarkerKind]), then shows the options of the one picked.
class MarkerBar extends StatefulWidget {
  const new({
    super.key,
    required this.setTool,
    required this.setPen,
    this.onChanged,
  });

  /// Picks a tool to use.
  final ValueChanged<Tool> setTool;

  /// Picks the highlighter or tape, or restyles selected strokes with it
  /// (see [PenModal.setTool]).
  final void Function(Pen) setPen;

  /// While strokes are selected, called when the pen's options change (see
  /// [PenModal.onChanged]); only the highlighter and tape restyle them.
  final void Function(Pen pen, {required bool done})? onChanged;

  @override
  State<MarkerBar> createState() => _MarkerBarState();
}

class _MarkerBarState extends State<MarkerBar> {
  bool get _restyling => widget.onChanged != null;

  void _pick(MarkerKind kind) => setState(() {
    stows.lastMarkerTab.value = kind.name;
    switch (kind.tool) {
      case final Pen pen:
        widget.setPen(pen);
      case final tool:
        widget.setTool(tool);
    }
  });

  @override
  Widget build(BuildContext context) {
    final axis = stows.editorToolbarAlignment.value.axis.opposite;
    final current = ToolTabs.markerKind;
    return Flex(
      direction: axis,
      mainAxisAlignment: .center,
      mainAxisSize: .min,
      children: [
        for (final kind in MarkerKind.values)
          ToolModeButton(
            selected: kind == current,
            tooltip: kind.label,
            // Selected strokes can only look highlighted or taped.
            onPressed: _restyling && kind.tool is! Pen
                ? null
                : () => _pick(kind),
            icon: UniIcon(kind.icon),
          ),
        switch (current.tool) {
          final Pen pen => PenModal(
            getTool: () => pen,
            setTool: widget.setPen,
            onChanged: widget.onChanged,
          ),
          _ when current == .fill => const FillBar(),
          _ => const SizedBox.shrink(),
        },
      ],
    );
  }
}

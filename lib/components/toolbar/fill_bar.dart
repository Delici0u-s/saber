import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/opacity_picker.dart';
import 'package:saber/data/extensions/axis_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/fill.dart';
import 'package:saber/i18n/strings.g.dart';

/// The options of [Fill]: how opaque it fills (its colour is picked in the
/// colour bar).
class FillBar extends StatefulWidget {
  const new({super.key});

  @override
  State<FillBar> createState() => _FillBarState();
}

class _FillBarState extends State<FillBar> {
  Fill get _fill => Fill.currentFill;

  @override
  Widget build(BuildContext context) => OpacitySlider(
    axis: stows.editorToolbarAlignment.value.axis.opposite,
    label: t.editor.penOptions.opacity,
    opacity: _fill.opacity,
    min: OpacityPicker.minOpacity,
    color: _fill.color.withValues(alpha: 1),
    onChanged: (opacity) => setState(() => _fill.opacity = opacity),
  );
}

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/i18n/strings.g.dart';

/// Sets how opaque [images] are ([EditorImage.opacity]), all to the same
/// value; [done] with what each was when a drag started, once it ends.
class OpacitySlider extends StatefulWidget {
  const new({
    super.key,
    required this.images,
    required this.redraw,
    required this.done,
  });

  final List<EditorImage> images;
  final VoidCallback redraw;
  final void Function(Map<EditorImage, double> before) done;

  /// How many steps from clear to opaque.
  static const divisions = 20;

  /// The label: *Opacity* and the percentage, of the first of [images]
  /// (they're the same once dragged).
  static String labelFor(List<EditorImage> images) =>
      '${t.editor.imageOptions.opacity} '
      '${(images.first.opacity * 100).round()} %';

  /// Records [before] as one undo step ([EditorImage.onOpacityChange]), or
  /// just saves.
  static void record(Map<EditorImage, double> before) {
    if (before.isEmpty) return;
    final first = before.keys.first;
    if (first.onOpacityChange case final changed?) {
      changed(before);
    } else {
      first.onMiscChange?.call();
    }
  }

  @override
  State<OpacitySlider> createState() => _OpacitySliderState();
}

class _OpacitySliderState extends State<OpacitySlider> {
  Map<EditorImage, double>? _before;

  @override
  Widget build(BuildContext context) => Slider(
    // As long a track as fits in a small space: room for half the thumb at
    // each end (not its whole glow, as by default), so it stays inside.
    padding: EdgeInsets.symmetric(
      horizontal:
          (SliderTheme.of(context).thumbShape ?? const RoundSliderThumbShape())
              .getPreferredSize(true, false)
              .width /
          2,
    ),
    value: widget.images.first.opacity,
    divisions: OpacitySlider.divisions,
    onChangeStart: (_) =>
        _before = {for (final image in widget.images) image: image.opacity},
    onChanged: (value) => setState(() {
      for (final image in widget.images) {
        image.opacity = value;
      }
      widget.redraw();
    }),
    onChangeEnd: (_) {
      if (_before case final before?) widget.done(before);
      _before = null;
    },
  );
}

/// The opacity of several selected pictures at once.
class OpacityDialog extends StatefulWidget {
  const new({super.key, required this.images, required this.redraw});

  final List<EditorImage> images;
  final VoidCallback redraw;

  @override
  State<OpacityDialog> createState() => _OpacityDialogState();
}

class _OpacityDialogState extends State<OpacityDialog> {
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(OpacitySlider.labelFor(widget.images)),
    content: OpacitySlider(
      images: widget.images,
      redraw: () {
        setState(() {});
        widget.redraw();
      },
      done: OpacitySlider.record,
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(t.common.done),
      ),
    ],
  );
}

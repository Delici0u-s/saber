import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/i18n/strings.g.dart';

/// Sets [setting] of [images], all to the same value; [done] with what each
/// was when a drag started, once it ends.
class ImageSettingSlider extends StatefulWidget {
  const new({
    super.key,
    required this.setting,
    required this.images,
    required this.redraw,
    required this.done,
  });

  final ImageSetting setting;
  final List<EditorImage> images;
  final VoidCallback redraw;
  final void Function(ImageSetting setting, Map<EditorImage, double> before)
  done;

  /// How many steps from 0 to 1.
  static const divisions = 20;

  /// The label: [setting]'s name and the percentage, of the first of
  /// [images] (they're the same once dragged).
  static String labelFor(ImageSetting setting, List<EditorImage> images) =>
      '${setting.label} ${(setting.of(images.first) * 100).round()} %';

  /// Records [before] as one undo step ([EditorImage.onSettingChange]), or
  /// just saves.
  static void record(ImageSetting setting, Map<EditorImage, double> before) {
    if (before.isEmpty) return;
    final first = before.keys.first;
    if (first.onSettingChange case final changed?) {
      changed(setting, before);
    } else {
      first.onMiscChange?.call();
    }
  }

  @override
  State<ImageSettingSlider> createState() => _ImageSettingSliderState();
}

class _ImageSettingSliderState extends State<ImageSettingSlider> {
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
    value: widget.setting.of(widget.images.first),
    divisions: ImageSettingSlider.divisions,
    onChangeStart: (_) => _before = {
      for (final image in widget.images) image: widget.setting.of(image),
    },
    onChanged: (value) => setState(() {
      for (final image in widget.images) {
        widget.setting.set(image, value);
      }
      widget.redraw();
    }),
    onChangeEnd: (_) {
      if (_before case final before?) widget.done(widget.setting, before);
      _before = null;
    },
  );
}

/// [settings] of [images], each labelled with its value, one under the
/// other.
class ImageSettingSliders extends StatefulWidget {
  const new({
    super.key,
    this.settings = ImageSetting.values,
    required this.images,
    required this.redraw,
  });

  final List<ImageSetting> settings;
  final List<EditorImage> images;
  final VoidCallback redraw;

  @override
  State<ImageSettingSliders> createState() => _ImageSettingSlidersState();
}

class _ImageSettingSlidersState extends State<ImageSettingSliders> {
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    crossAxisAlignment: .stretch,
    children: [
      for (final setting in widget.settings) ...[
        Text(
          ImageSettingSlider.labelFor(setting, widget.images),
          textAlign: .center,
        ),
        ImageSettingSlider(
          setting: setting,
          images: widget.images,
          redraw: () => setState(widget.redraw),
          done: ImageSettingSlider.record,
        ),
      ],
    ],
  );
}

/// The settings of several selected pictures at once.
class ImageSettingsDialog extends StatelessWidget {
  const new({super.key, required this.images, required this.redraw});

  final List<EditorImage> images;
  final VoidCallback redraw;

  @override
  Widget build(BuildContext context) => AlertDialog(
    content: ImageSettingSliders(images: images, redraw: redraw),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(t.common.done),
      ),
    ],
  );
}

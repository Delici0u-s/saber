import 'dart:convert';
import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/image_crop_dialog.dart';
import 'package:saber/components/canvas/image_setting_slider.dart';
import 'package:saber/components/theming/adaptive_icon.dart';
import 'package:saber/components/theming/adaptive_switch.dart';
import 'package:saber/components/theming/saber_theme.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';

class CanvasImageDialog extends StatefulWidget {
  const new({
    super.key,
    required this.filePath,
    required this.image,
    required this.redrawImage,
    required this.isBackground,
    required this.toggleAsBackground,
    this.singleRow = false,
  });

  final String filePath;
  final EditorImage image;
  final VoidCallback redrawImage;

  final bool isBackground;
  final VoidCallback? toggleAsBackground;

  final bool singleRow;

  @override
  State<CanvasImageDialog> createState() => _CanvasImageDialogState();
}

class _CanvasImageDialogState extends State<CanvasImageDialog> {
  void setInvertible([bool? value]) => setState(() {
    widget.image.invertible = value ?? !widget.image.invertible;
    widget.image.onMiscChange?.call();
    widget.redrawImage();
  });

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final children = <Widget>[
      MergeSemantics(
        child: _CanvasImageDialogItem(
          onTap: stows.editorAutoInvert.value ? setInvertible : null,
          title: t.editor.imageOptions.invertible,
          child: AdaptiveSwitch(
            value: widget.image.invertible,
            onChanged: stows.editorAutoInvert.value ? setInvertible : null,
            thumbIcon: WidgetStateProperty.all(
              widget.image.invertible
                  ? const Icon(Icons.invert_colors)
                  : const Icon(Icons.invert_colors_off),
            ),
          ),
        ),
      ),
      _CanvasImageDialogItem(
        onTap: () async {
          final filePathSanitized = widget.filePath.replaceAll(
            RegExp(r'[^a-zA-Z\d]'),
            '_',
          );
          final imageFileName =
              'image$filePathSanitized${widget.image.id}${widget.image.extension}';
          final Uint8List bytes;
          switch (widget.image) {
            case final PdfEditorImage image:
              bytes =
                  image.pdfBytes ??
                  await image.pdfFile?.readAsBytes() ??
                  (throw ArgumentError.value(
                    image,
                    'image',
                    'PDF image has no bytes or file',
                  ));
            case final SvgEditorImage image:
              bytes = switch (image.svgLoader) {
                (final SvgStringLoader loader) => utf8.encode(
                  loader.provideSvg(null),
                ),
                (final SvgFileLoader loader) => await loader.file.readAsBytes(),
                (_) => throw ArgumentError.value(
                  image.svgLoader,
                  'svgLoader',
                  'Unknown SVG loader type',
                ),
              };
            case final PngEditorImage image:
              bytes = await image.getBytes();
          }
          if (!context.mounted) return;
          FileManager.exportFile(
            imageFileName,
            bytes,
            isImage: true,
            context: context,
          );
          Navigator.of(context).pop();
        },
        title: t.editor.imageOptions.download,
        child: const AdaptiveIcon(
          icon: Icons.download,
          cupertinoIcon: CupertinoIcons.arrow_down_circle_fill,
        ),
      ),
      if (widget.image case final PngEditorImage image
          when !widget.isBackground)
        _CanvasImageDialogItem(
          onTap: () async {
            final navigator = Navigator.of(context);
            final crop = await showDialog<Rect>(
              context: context,
              builder: (context) => ImageCropDialog(image: image),
            );
            if (crop == null) return;
            final cropped = await image.cropped(crop);
            image.onReplaceImage?.call(image, cropped);
            navigator.pop();
          },
          title: t.editor.imageOptions.crop,
          child: const AdaptiveIcon(
            icon: Icons.crop,
            cupertinoIcon: CupertinoIcons.crop,
          ),
        ),
      _CanvasImageDialogItem(
        onTap: () {
          widget.toggleAsBackground?.call();
          Navigator.of(context).pop();
        },
        title: widget.isBackground
            ? t.editor.imageOptions.removeAsBackground
            : t.editor.imageOptions.setAsBackground,
        child: const AdaptiveIcon(
          icon: Icons.wallpaper,
          cupertinoIcon: CupertinoIcons.photo_fill_on_rectangle_fill,
        ),
      ),
      _CanvasImageDialogItem(
        onTap: () {
          widget.image.onDeleteImage?.call(widget.image);
          widget.redrawImage();
          Navigator.of(context).pop();
        },
        title: t.editor.imageOptions.delete,
        child: const AdaptiveIcon(
          icon: Icons.delete,
          cupertinoIcon: CupertinoIcons.trash_fill,
        ),
      ),
    ];

    // How opaque the picture is, in its own cell.
    children.add(
      _CanvasImageDialogItem(
        onTap: null,
        title: ImageSettingSlider.labelFor(.opacity, [widget.image]),
        child: Center(
          child: ImageSettingSlider(
            setting: .opacity,
            images: [widget.image],
            redraw: () => setState(widget.redrawImage),
            done: ImageSettingSlider.record,
          ),
        ),
      ),
    );

    final gridView = GridView.count(
      crossAxisCount: widget.singleRow ? children.length : 2,
      crossAxisSpacing: _CanvasImageDialogItem.spacing,
      mainAxisSpacing: _CanvasImageDialogItem.spacing,
      shrinkWrap: true,
      children: children,
    );
    // Under the buttons, as wide as them: what's drawn on top of the
    // picture.
    final sliders = Material(
      color: _CanvasImageDialogItem.color(context),
      borderRadius: _CanvasImageDialogItem.borderRadius,
      child: Padding(
        padding: _CanvasImageDialogItem.padding,
        child: ImageSettingSliders(
          settings: ImageSetting.layering,
          images: [widget.image],
          redraw: widget.redrawImage,
        ),
      ),
    );
    // issues with intrinsic sizes with each type of dialog
    final buttons = platform.isCupertino
        ? AspectRatio(
            aspectRatio: widget.singleRow ? children.length / 1 : 2,
            child: gridView,
          )
        : gridView;
    final column = Column(
      mainAxisSize: .min,
      spacing: _CanvasImageDialogItem.spacing,
      children: [buttons, sliders],
    );
    return platform.isCupertino
        ? column
        : SizedBox(width: _width, child: column);
  }

  /// How wide the dialog is, but for Cupertino (where it fills the sheet).
  static const _width = 250.0;
}

class _CanvasImageDialogItem extends StatelessWidget {
  const new({required this.onTap, required this.title, required this.child});

  final VoidCallback? onTap;
  final String title;
  final Widget child;

  /// The gap between items.
  static const spacing = 8.0;

  static const borderRadius = BorderRadius.all(.circular(8));
  static const padding = EdgeInsets.symmetric(horizontal: 8, vertical: 16);

  /// An item's background.
  static Color color(BuildContext context) =>
      ColorScheme.of(context).primary.withValues(alpha: 0.05);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color(context),
      borderRadius: borderRadius,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Column(
            children: [
              Expanded(child: child),
              Text(title, textAlign: .center),
            ],
          ),
        ),
      ),
    );
  }
}

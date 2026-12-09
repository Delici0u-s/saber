import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/line_style_picker.dart';
import 'package:saber/components/toolbar/opacity_picker.dart';
import 'package:saber/components/toolbar/size_picker.dart';
import 'package:saber/components/toolbar/tool_mode_button.dart';
import 'package:saber/data/extensions/axis_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/shape_placer.dart';
import 'package:saber/i18n/strings.g.dart';

/// The options of [ShapePlacer]: *Auto* (drawn roughly and recognised) or
/// a shape from one of the [ShapeCategory] buttons (each showing the shape
/// picked last in it, a grid of them when tapped again), and the size,
/// line style and opacity of the pen it draws with.
class ShapesBar extends StatefulWidget {
  const new({super.key});

  @override
  State<ShapesBar> createState() => _ShapesBarState();
}

class _ShapesBarState extends State<ShapesBar> {
  ShapePlacer get _placer => ShapePlacer.currentPlacer;

  @override
  Widget build(BuildContext context) {
    final axis = stows.editorToolbarAlignment.value.axis.opposite;
    // The pen's own, so its settings are saved with it.
    final pen = Pen.currentPen;
    final auto = _placer.auto;
    final sample = auto ? null : _placer.sample;
    return Flex(
      direction: axis,
      mainAxisAlignment: .center,
      children: [
        ToolModeButton(
          selected: auto,
          tooltip: t.editor.shapes.auto,
          onPressed: () => setState(_placer.chooseAuto),
          icon: Icon(
            Icons.auto_fix_high,
            color: ToolModeButton.iconColor(context, selected: auto),
          ),
        ),
        for (final category in ShapeCategory.values)
          _CategoryButton(
            category: category,
            shown: _placer.lastIn(category),
            selected: sample?.category == category,
            corners: _placer.corners,
            onPicked: (picked) => setState(() => _placer.sample = picked),
            onCorners: (corners) => setState(() => _placer.corners = corners),
          ),
        const SizedBox.square(dimension: 8),
        SizePicker(axis: axis, pen: pen),
        if (pen.lineStyleStow != null) ...[
          const SizedBox.square(dimension: 8),
          LineStylePicker(axis: axis, pen: pen),
        ],
        if (pen.opacityStow != null) ...[
          const SizedBox.square(dimension: 8),
          OpacityPicker(axis: axis, pen: pen),
        ],
      ],
    );
  }
}

/// A [ShapeCategory]'s button, showing [shown] (the shape picked last in
/// it): a tap picks that shape; once picked ([selected]), a tap opens a
/// grid of the category's shapes (with the corners of a polygon or star).
class _CategoryButton extends StatefulWidget {
  const new({
    required this.category,
    required this.shown,
    required this.selected,
    required this.corners,
    required this.onPicked,
    required this.onCorners,
  });

  final ShapeCategory category;
  final ShapeSample shown;
  final bool selected;
  final int corners;
  final ValueChanged<ShapeSample> onPicked;
  final ValueChanged<int> onCorners;

  @override
  State<_CategoryButton> createState() => _CategoryButtonState();
}

class _CategoryButtonState extends State<_CategoryButton> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final samples = widget.category.samples;
    // About square: as many columns as rows.
    final columns = sqrt(samples.length).ceil();
    return MenuAnchor(
      controller: _menu,
      menuChildren: [
        Padding(
          padding: const .all(_gridPadding),
          child: Column(
            mainAxisSize: .min,
            children: [
              for (var row = 0; row * columns < samples.length; row++)
                Row(
                  mainAxisSize: .min,
                  children: [
                    for (final sample
                        in samples.skip(row * columns).take(columns))
                      ToolModeButton(
                        selected: widget.selected && sample == widget.shown,
                        tooltip: sample.label,
                        onPressed: () {
                          widget.onPicked(sample);
                          // Open on, to set the corners.
                          if (!sample.hasCorners) _menu.close();
                        },
                        icon: _ShapeIcon(
                          sample: sample,
                          corners: widget.corners,
                          color: ToolModeButton.iconColor(
                            context,
                            selected: widget.selected && sample == widget.shown,
                          ),
                        ),
                      ),
                  ],
                ),
              if (widget.selected && widget.shown.hasCorners)
                _CornersPicker(
                  axis: .horizontal,
                  corners: widget.corners,
                  onChanged: widget.onCorners,
                ),
            ],
          ),
        ),
      ],
      builder: (context, menu, _) => ToolModeButton(
        selected: widget.selected,
        tooltip: widget.category.label,
        onPressed: () {
          if (menu.isOpen) {
            menu.close();
          } else if (widget.selected && samples.length > 1) {
            menu.open();
          } else {
            widget.onPicked(widget.shown);
          }
        },
        icon: _ShapeIcon(
          sample: widget.shown,
          corners: widget.corners,
          color: ToolModeButton.iconColor(context, selected: widget.selected),
        ),
      ),
    );
  }

  /// Around the grid of shapes.
  static const _gridPadding = 4.0;
}

/// [sample] drawn as an icon: the shape itself, as it's placed.
class _ShapeIcon extends StatelessWidget {
  const new({required this.sample, required this.corners, required this.color});

  final ShapeSample sample;
  final int corners;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final size = IconTheme.of(context).size ?? kDefaultFontSize;
    return CustomPaint(
      size: Size.square(size),
      painter: _ShapeIconPainter(
        sample: sample,
        corners: corners,
        color: color,
      ),
    );
  }
}

class _ShapeIconPainter extends CustomPainter {
  const new({required this.sample, required this.corners, required this.color});

  final ShapeSample sample;
  final int corners;
  final Color color;

  /// The line width, relative to the icon's size.
  static const _lineWidth = 1 / 14;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.shortestSide * _lineWidth;
    // Inset, so the line (and arrow heads) stay inside.
    final box = (Offset.zero & size).deflate(width * 2);
    // Dragged across the box: a line goes diagonally up, the rest fills it.
    final shape = sample.build(box.bottomLeft, box.topRight, corners: corners);
    final outline = shape.outline(width);
    canvas.drawPath(
      Path()..addPolygon(outline, false),
      Paint()
        ..color = color
        ..style = .stroke
        ..strokeWidth = width
        ..strokeJoin = .round
        ..strokeCap = .round,
    );
  }

  @override
  bool shouldRepaint(_ShapeIconPainter oldDelegate) =>
      sample != oldDelegate.sample ||
      corners != oldDelegate.corners ||
      color != oldDelegate.color;
}

/// How many corners a polygon or star has, with buttons for one less or
/// one more.
class _CornersPicker extends StatelessWidget {
  const new({
    required this.axis,
    required this.corners,
    required this.onChanged,
  });

  final Axis axis;
  final int corners;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return Flex(
      direction: axis,
      mainAxisSize: .min,
      children: [
        IconButton(
          tooltip: t.editor.shapes.corners,
          onPressed: corners > ShapeSample.minCorners
              ? () => onChanged(corners - 1)
              : null,
          icon: const Icon(Icons.remove),
        ),
        Column(
          mainAxisSize: .min,
          children: [
            Text(
              t.editor.shapes.corners,
              style: TextStyle(
                color: colorScheme.onSurface.withValues(alpha: 0.8),
                fontSize: 10,
                height: 1,
              ),
            ),
            Text('$corners'),
          ],
        ),
        IconButton(
          tooltip: t.editor.shapes.corners,
          onPressed: corners < ShapeSample.maxCorners
              ? () => onChanged(corners + 1)
              : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

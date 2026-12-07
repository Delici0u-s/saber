import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_background_preview.dart';
import 'package:saber/components/canvas/canvas_image_dialog.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/components/number_field.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:saber/data/extensions/list_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/extensions/box_fit_localized.dart';
import 'package:saber/i18n/extensions/canvas_background_pattern_localized.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:sbn/canvas_background_pattern.dart';

class EditorBottomSheet extends StatefulWidget {
  const new({
    super.key,
    required this.invert,
    required this.coreInfo,
    required this.currentPageIndex,
    required this.setBackgroundPattern,
    required this.setLineHeight,
    required this.setLineThickness,
    required this.setPatternLayout,
    required this.removeBackgroundImage,
    required this.redrawImage,
    required this.clearPage,
    required this.clearAllPages,
    required this.redrawAndSave,
    required this.pickPhotos,
    required this.importPdf,
    required this.openNoteSideBySide,
    required this.openPdfSideBySide,
    required this.canRasterPdf,
    required this.getIsWatchingServer,
    required this.setIsWatchingServer,
  });

  final bool invert;
  final EditorCoreInfo coreInfo;
  final int? currentPageIndex;
  final void Function(CanvasBackgroundPattern) setBackgroundPattern;
  final void Function(int) setLineHeight;
  final void Function(int) setLineThickness;
  final void Function(PatternLayout) setPatternLayout;
  final VoidCallback removeBackgroundImage;
  final VoidCallback redrawImage;
  final VoidCallback clearPage;
  final VoidCallback clearAllPages;
  final VoidCallback redrawAndSave;
  final Future<int> Function() pickPhotos;
  final Future<bool> Function() importPdf;

  /// Open a note or PDF next to this note, see [SideBySide].
  final Future<void> Function() openNoteSideBySide, openPdfSideBySide;
  final bool canRasterPdf;
  final bool Function() getIsWatchingServer;
  final void Function(bool) setIsWatchingServer;

  @override
  State<EditorBottomSheet> createState() => _EditorBottomSheetState();
}

class _EditorBottomSheetState extends State<EditorBottomSheet> {
  static const imageBoxFits = <BoxFit>[.fill, .cover, .contain];

  @override
  Widget build(BuildContext context) {
    final page = widget.coreInfo.pages.getOrNull(widget.currentPageIndex ?? -1);
    final pageSize = page?.size ?? EditorPage.defaultSize;
    final backgroundImage = page?.backgroundImage;

    final previewSize = Size(
      CanvasBackgroundPreview.fixedWidth,
      pageSize.height / pageSize.width * CanvasBackgroundPreview.fixedWidth,
    );

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        // Enable drag scrolling on all devices (including mouse)
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      child: Padding(
        padding: const .symmetric(horizontal: 16),
        child: ListView(
          shrinkWrap: true,
          children: [
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                ElevatedButton(
                  onPressed: widget.coreInfo.isNotEmpty
                      ? () {
                          widget.clearPage();
                          Navigator.pop(context);
                        }
                      : null,
                  child: Wrap(
                    children: [
                      const Icon(Icons.cleaning_services),
                      const SizedBox(width: 8),
                      Text(
                        t.editor.menu.clearPage(
                          page: widget.currentPageIndex == null
                              ? '?'
                              : widget.currentPageIndex! + 1,
                          totalPages: widget.coreInfo.pages.length,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: widget.coreInfo.isNotEmpty
                      ? () {
                          widget.clearAllPages();
                          Navigator.pop(context);
                        }
                      : null,
                  child: Wrap(
                    children: [
                      const Icon(Icons.cleaning_services),
                      const SizedBox(width: 8),
                      Text(t.editor.menu.clearAllPages),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (backgroundImage != null) ...[
              Text(
                t.editor.menu.backgroundImageFit,
                style: TextTheme.of(context).titleMedium,
              ),
              SizedBox(
                height: previewSize.height,
                child: ListView.separated(
                  scrollDirection: .horizontal,
                  itemCount: imageBoxFits.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final boxFit = imageBoxFits[index];
                    return InkWell(
                      borderRadius: const .all(.circular(8)),
                      onTap: () => setState(() {
                        backgroundImage.backgroundFit = boxFit;
                        widget.redrawAndSave();
                      }),
                      child: Stack(
                        children: [
                          CanvasBackgroundPreview(
                            selected: backgroundImage.backgroundFit == boxFit,
                            invert: widget.invert,
                            backgroundColor:
                                widget.coreInfo.backgroundColor ??
                                InnerCanvas.defaultBackgroundColor,
                            backgroundPattern:
                                widget.coreInfo.backgroundPattern,
                            backgroundImage: backgroundImage,
                            overrideBoxFit: boxFit,
                            pageSize: pageSize,
                            lineHeight: widget.coreInfo.lineHeight,
                            patternLayout: widget.coreInfo.patternLayout,
                            lineThickness: widget.coreInfo.lineThickness,
                          ),
                          Positioned(
                            bottom: previewSize.height * 0.1,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: _PermanentTooltip(
                                text: boxFit.localizedName,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              CanvasImageDialog(
                filePath: widget.coreInfo.filePath,
                image: backgroundImage,
                redrawImage: () => setState(() {
                  widget.redrawImage();
                }),
                isBackground: true,
                toggleAsBackground: widget.removeBackgroundImage,
                singleRow: true,
              ),
              const SizedBox(height: 16),
            ],
            Text(
              t.editor.menu.backgroundPattern,
              style: TextTheme.of(context).titleMedium,
            ),
            SizedBox(
              height: previewSize.height,
              child: ListView.separated(
                scrollDirection: .horizontal,
                itemCount: CanvasBackgroundPattern.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final backgroundPattern =
                      CanvasBackgroundPattern.values[index];
                  return InkWell(
                    borderRadius: const .all(.circular(8)),
                    onTap: () => setState(() {
                      widget.setBackgroundPattern(backgroundPattern);
                    }),
                    child: Stack(
                      children: [
                        CanvasBackgroundPreview(
                          selected:
                              widget.coreInfo.backgroundPattern ==
                              backgroundPattern,
                          invert: widget.invert,
                          backgroundColor:
                              widget.coreInfo.backgroundColor ??
                              InnerCanvas.defaultBackgroundColor,
                          backgroundPattern: backgroundPattern,
                          backgroundImage: null, // focus on background pattern
                          pageSize: pageSize,
                          lineHeight: widget.coreInfo.lineHeight,
                          patternLayout: widget.coreInfo.patternLayout,
                          lineThickness: widget.coreInfo.lineThickness,
                        ),
                        Positioned(
                          bottom: previewSize.height * 0.1,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: _PermanentTooltip(
                              text: backgroundPattern.localizedName,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (widget.coreInfo.backgroundPattern == .log)
              _LogPatternOptions(
                layout: widget.coreInfo.patternLayout,
                page:
                    widget.coreInfo.pages.firstOrNull?.size ??
                    EditorPage.defaultSize,
                setPatternLayout: (layout) =>
                    setState(() => widget.setPatternLayout(layout)),
              ),
            const SizedBox(height: 16),
            Text(
              t.editor.menu.lineHeight,
              style: TextTheme.of(context).titleMedium,
            ),
            Text(
              t.editor.menu.lineHeightDescription,
              style: TextTheme.of(context).bodyMedium,
            ),
            Row(
              children: [
                Text(
                  '${widget.coreInfo.lineHeight} '
                  '(${EditorPage.unitsToMm(widget.coreInfo.lineHeight).toStringAsFixed(1)} mm)',
                ),
                Expanded(
                  child: Slider(
                    value: widget.coreInfo.lineHeight.toDouble(),
                    min: Stows.lineHeightRange.min.toDouble(),
                    max: Stows.lineHeightRange.max.toDouble(),
                    divisions:
                        Stows.lineHeightRange.max - Stows.lineHeightRange.min,
                    onChanged: (double value) => setState(() {
                      widget.setLineHeight(value.round());
                    }),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final mm in Stows.standardLineSpacingsMm)
                  if (EditorPage.mmToUnits(mm) case final units
                      when units >= Stows.lineHeightRange.min &&
                          units <= Stows.lineHeightRange.max)
                    ChoiceChip(
                      label: Text('${mm.toStringAsFixed(0)} mm'),
                      selected:
                          EditorPage.mmToUnits(
                            EditorPage.unitsToMm(
                              widget.coreInfo.patternLayout.spacingFor(
                                widget.coreInfo.lineHeight,
                              ),
                            ),
                          ) ==
                          units,
                      // Exactly [mm] apart.
                      onSelected: (_) => setState(() {
                        widget.setPatternLayout(
                          widget.coreInfo.patternLayout.copyWith(
                            spacing: EditorPage.mmToExactUnits(mm),
                          ),
                        );
                      }),
                    ),
              ],
            ),
            Text(
              t.editor.menu.lineThickness,
              style: TextTheme.of(context).titleMedium,
            ),
            Text(
              t.editor.menu.lineThicknessDescription,
              style: TextTheme.of(context).bodyMedium,
            ),
            Row(
              children: [
                Text(widget.coreInfo.lineThickness.toString()),
                Expanded(
                  child: Slider(
                    value: widget.coreInfo.lineThickness.toDouble(),
                    min: Stows.lineThicknessRange.min.toDouble(),
                    max: Stows.lineThicknessRange.max.toDouble(),
                    divisions:
                        Stows.lineThicknessRange.max -
                        Stows.lineThicknessRange.min,
                    onChanged: (double value) => setState(() {
                      widget.setLineThickness(value.round());
                    }),
                  ),
                ),
              ],
            ),
            _PatternLayoutSection(
              // Stays open when the log options appear above it.
              key: const ValueKey(_PatternLayoutSection),
              coreInfo: widget.coreInfo,
              setPatternLayout: (layout) =>
                  setState(() => widget.setPatternLayout(layout)),
            ),
            const SizedBox(height: 16),
            Text(
              t.editor.menu.import,
              style: TextTheme.of(context).titleMedium,
            ),
            Wrap(
              spacing: 8,
              children: [
                ElevatedButton(
                  onPressed: () async {
                    final photosPicked = await widget.pickPhotos();
                    if (photosPicked > 0) {
                      if (!context.mounted) return;
                      Navigator.pop(context);
                    }
                  },
                  child: Text(t.editor.toolbar.photo),
                ),
                if (widget.canRasterPdf)
                  ElevatedButton(
                    onPressed: () async {
                      final pdfImported = await widget.importPdf();
                      if (pdfImported) {
                        if (!context.mounted) return;
                        Navigator.pop(context);
                      }
                    },
                    child: const Text('PDF'),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              t.editor.sideBySide.title,
              style: TextTheme.of(context).titleMedium,
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final (label, open) in [
                  (t.editor.sideBySide.note, widget.openNoteSideBySide),
                  (t.editor.sideBySide.pdf, widget.openPdfSideBySide),
                ])
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      open();
                    },
                    child: Text(label),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (stows.loggedIn) ...[
              StatefulBuilder(
                builder: (context, setState) {
                  final isWatchingServer = widget.getIsWatchingServer();
                  return CheckboxListTile.adaptive(
                    value: isWatchingServer,
                    title: Text(t.editor.menu.watchServer),
                    subtitle: isWatchingServer
                        ? Text(t.editor.menu.watchServerReadOnly)
                        : null,
                    onChanged: (value) => setState(() {
                      widget.setIsWatchingServer(value!);
                    }),
                  );
                },
              ),
              const SizedBox(height: 16),
            ],
          ],
        ),
      ),
    );
  }
}

class _PermanentTooltip extends StatelessWidget {
  const new({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const .all(.circular(8)),
        color: colorScheme.surface.withValues(alpha: 0.8),
      ),
      child: Padding(
        padding: const .symmetric(horizontal: 8),
        child: Text(
          text,
          textAlign: .center,
          textWidthBasis: TextWidthBasis.longestLine,
          style: TextStyle(color: colorScheme.onSurface),
        ),
      ),
    );
  }
}

/// The pattern's exact spacing, start, margins and print scale (see
/// [PatternLayout]), collapsed until opened.
class _PatternLayoutSection extends StatelessWidget {
  const new({
    super.key,
    required this.coreInfo,
    required this.setPatternLayout,
  });

  final EditorCoreInfo coreInfo;
  final ValueChanged<PatternLayout> setPatternLayout;

  @override
  Widget build(BuildContext context) {
    final layout = coreInfo.patternLayout;
    final strings = t.editor.menu.patternLayout;
    final pageSize = coreInfo.pages.firstOrNull?.size ?? EditorPage.defaultSize;
    final spacing = layout.spacingFor(coreInfo.lineHeight);
    final start = layout.startFor(spacing);
    double mm(double units) => EditorPage.unitsToMm(units);
    double units(double mm) => EditorPage.mmToExactUnits(mm);
    return ExpansionTile(
      tilePadding: .zero,
      title: Text(strings.title),
      subtitle: Text(strings.description),
      children: [
        NumberField(
          label: strings.spacing,
          suffix: 'mm',
          step: PatternLayout.mmStep,
          min: PatternLayout.spacingRangeMm.min,
          max: PatternLayout.spacingRangeMm.max,
          value: mm(spacing),
          onChanged: (value) {
            const range = PatternLayout.spacingRangeMm;
            if (value >= range.min && value <= range.max) {
              setPatternLayout(layout.copyWith(spacing: units(value)));
            }
          },
        ),
        NumberField(
          label: strings.fromTop,
          suffix: 'mm',
          step: PatternLayout.mmStep,
          min: 0,
          value: mm(start.dy),
          onChanged: (value) => setPatternLayout(
            layout.copyWith(start: Offset(start.dx, units(value))),
          ),
        ),
        NumberField(
          label: strings.fromLeft,
          suffix: 'mm',
          step: PatternLayout.mmStep,
          min: 0,
          value: mm(start.dx),
          onChanged: (value) => setPatternLayout(
            layout.copyWith(start: Offset(units(value), start.dy)),
          ),
        ),
        NumberField(
          label: strings.marginLeftRight,
          suffix: 'mm',
          step: PatternLayout.mmStep,
          min: 0,
          value: mm(layout.padding.width),
          onChanged: (value) {
            if (value >= 0) {
              setPatternLayout(
                layout.copyWith(
                  padding: Size(units(value), layout.padding.height),
                ),
              );
            }
          },
        ),
        NumberField(
          label: strings.marginTopBottom,
          suffix: 'mm',
          step: PatternLayout.mmStep,
          min: 0,
          value: mm(layout.padding.height),
          onChanged: (value) {
            if (value >= 0) {
              setPatternLayout(
                layout.copyWith(
                  padding: Size(layout.padding.width, units(value)),
                ),
              );
            }
          },
        ),
        NumberField(
          label: strings.printScale,
          helper: strings.printScaleDescription,
          value: layout.printScale,
          decimals: _PrintableAreaDialog.scaleDecimals,
          step: PatternLayout.printScaleStep,
          min: PatternLayout.printScaleRange.min,
          max: PatternLayout.printScaleRange.max,
          suffixIcon: IconButton(
            icon: const Icon(Icons.calculate_outlined),
            tooltip: strings.printableArea.open,
            onPressed: () async {
              final scale = await showDialog<double>(
                context: context,
                builder: (context) => _PrintableAreaDialog(
                  paper: Size(
                    EditorPage.unitsToMm(pageSize.width),
                    EditorPage.unitsToMm(pageSize.height),
                  ),
                  printScale: layout.printScale,
                ),
              );
              if (scale != null) {
                setPatternLayout(layout.copyWith(printScale: scale));
              }
            },
          ),
          onChanged: (value) {
            const range = PatternLayout.printScaleRange;
            if (value >= range.min && value <= range.max) {
              setPatternLayout(layout.copyWith(printScale: value));
            }
          },
        ),
      ],
    );
  }
}

/// [PatternLayout.logAxes] and [PatternLayout.decades], for log paper.
class _LogPatternOptions extends StatelessWidget {
  const new({
    required this.layout,
    required this.page,
    required this.setPatternLayout,
  });

  final PatternLayout layout;

  /// The page's size, which decades as tall as they are wide depend on.
  final Size page;
  final ValueChanged<PatternLayout> setPatternLayout;

  @override
  Widget build(BuildContext context) {
    final strings = t.editor.menu.patternLayout;
    const range = PatternLayout.decadesRange;
    final axes = layout.logAxes;
    // Where the pattern is drawn.
    final area = Size(
      page.width - 2 * layout.padding.width,
      page.height - 2 * layout.padding.height,
    );
    final decadesAcross = NumberStepper(
      label: strings.decadesAcross,
      value: layout.decades.toDouble(),
      step: 1,
      min: range.min.toDouble(),
      max: range.max.toDouble(),
      onChanged: (decades) =>
          setPatternLayout(layout.copyWith(decades: decades.round())),
    );
    final decadesUp = switch (axes) {
      // The only logarithmic axis: [PatternLayout.decades] go up.
      .y => NumberStepper(
        label: strings.decadesUp,
        value: layout.decades.toDouble(),
        step: 1,
        min: range.min.toDouble(),
        max: range.max.toDouble(),
        onChanged: (decades) =>
            setPatternLayout(layout.copyWith(decades: decades.round())),
      ),
      .both => NumberStepper(
        label: strings.decadesUp,
        // Until set, as tall as they are wide.
        value: layout.decadesUp ?? layout.decades * area.height / area.width,
        decimals: 1,
        step: 1,
        min: range.min.toDouble(),
        max: range.max.toDouble(),
        onChanged: (decades) =>
            setPatternLayout(layout.copyWith(decadesUp: decades)),
      ),
      .x => null,
    };
    // A row per logarithmic axis, its decades and direction in columns.
    final rows = [
      if (axes.logX)
        TableRow(
          children: [
            decadesAcross,
            IconButton(
              tooltip: strings.reverseX,
              isSelected: layout.reverseX,
              icon: const Icon(Icons.swap_horiz),
              onPressed: () =>
                  setPatternLayout(layout.copyWith(reverseX: !layout.reverseX)),
            ),
          ],
        ),
      if (decadesUp != null)
        TableRow(
          children: [
            decadesUp,
            IconButton(
              tooltip: strings.reverseY,
              isSelected: layout.reverseY,
              icon: const Icon(Icons.swap_vert),
              onPressed: () =>
                  setPatternLayout(layout.copyWith(reverseY: !layout.reverseY)),
            ),
          ],
        ),
    ];
    return Padding(
      padding: const .only(top: 8),
      child: Column(
        crossAxisAlignment: .start,
        spacing: 8,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 8,
            crossAxisAlignment: .center,
            children: [
              Text(strings.logAxes),
              SegmentedButton<LogAxes>(
                segments: [
                  for (final (axes, label) in [
                    (LogAxes.x, strings.logX),
                    (LogAxes.y, strings.logY),
                    (LogAxes.both, strings.logBoth),
                  ])
                    ButtonSegment(value: axes, label: Text(label)),
                ],
                selected: {layout.logAxes},
                onSelectionChanged: (selected) =>
                    setPatternLayout(layout.copyWith(logAxes: selected.single)),
              ),
            ],
          ),
          Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            defaultVerticalAlignment: .middle,
            children: rows,
          ),
        ],
      ),
    );
  }
}

/// Works out a [PatternLayout.printScale] from the paper's size and the
/// part of it a printer prints on (see [PatternLayout.printScaleFor]).
class _PrintableAreaDialog extends StatefulWidget {
  const new({required this.paper, required this.printScale});

  /// The paper in mm, at first the page's size.
  final Size paper;

  /// The print scale so far, which the printable area starts from.
  final double printScale;

  /// Decimals a print scale is shown with.
  static const scaleDecimals = 4;

  @override
  State<_PrintableAreaDialog> createState() => _PrintableAreaDialogState();
}

class _PrintableAreaDialogState extends State<_PrintableAreaDialog> {
  late var paper = widget.paper;

  /// At first what [_PrintableAreaDialog.printScale] leaves round the page,
  /// split evenly.
  late var margins = EdgeInsets.symmetric(
    horizontal: paper.width * (1 - widget.printScale) / 2,
    vertical: paper.height * (1 - widget.printScale) / 2,
  );

  Size get printable => margins.deflateSize(paper);

  double? get scale {
    final printable = this.printable;
    if (paper.isEmpty || printable.isEmpty) return null;
    final scale = PatternLayout.printScaleFor(
      paper: paper,
      printable: printable,
    );
    const range = PatternLayout.printScaleRange;
    return scale >= range.min && scale <= range.max ? scale : null;
  }

  /// Two fields side by side.
  static Widget _pair(Widget first, Widget second) => Row(
    spacing: 8,
    children: [
      Expanded(child: first),
      Expanded(child: second),
    ],
  );

  Widget _margin(
    String label,
    double value,
    EdgeInsets Function(double) withValue,
  ) => NumberField(
    label: label,
    suffix: 'mm',
    step: PatternLayout.mmStep,
    min: 0,
    value: value,
    onChanged: (value) {
      if (value >= 0) setState(() => margins = withValue(value));
    },
  );

  @override
  Widget build(BuildContext context) {
    final strings = t.editor.menu.patternLayout.printableArea;
    final scale = this.scale;
    return AlertDialog(
      title: Text(strings.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .stretch,
          children: [
            Text(strings.description),
            _pair(
              NumberField(
                label: strings.paperWidth,
                suffix: 'mm',
                step: PatternLayout.mmStep,
                min: 0,
                value: paper.width,
                onChanged: (value) =>
                    setState(() => paper = Size(value, paper.height)),
              ),
              NumberField(
                label: strings.paperHeight,
                suffix: 'mm',
                step: PatternLayout.mmStep,
                min: 0,
                value: paper.height,
                onChanged: (value) =>
                    setState(() => paper = Size(paper.width, value)),
              ),
            ),
            _pair(
              _margin(strings.marginLeft, margins.left, (value) {
                return margins.copyWith(left: value);
              }),
              _margin(strings.marginRight, margins.right, (value) {
                return margins.copyWith(right: value);
              }),
            ),
            _pair(
              _margin(strings.marginTop, margins.top, (value) {
                return margins.copyWith(top: value);
              }),
              _margin(strings.marginBottom, margins.bottom, (value) {
                return margins.copyWith(bottom: value);
              }),
            ),
            const SizedBox(height: 8),
            Text(
              strings.result(
                scale:
                    scale?.toStringAsFixed(
                      _PrintableAreaDialog.scaleDecimals,
                    ) ??
                    '–',
              ),
              style: TextTheme.of(context).titleMedium,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.common.cancel),
        ),
        TextButton(
          onPressed: scale == null ? null : () => Navigator.pop(context, scale),
          child: Text(strings.apply),
        ),
      ],
    );
  }
}

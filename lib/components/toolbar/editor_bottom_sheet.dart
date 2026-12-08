import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_background_preview.dart';
import 'package:saber/components/canvas/canvas_image_dialog.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/components/number_field.dart';
import 'package:saber/components/settings/printer_setup_dialog.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/page_pattern.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:saber/data/editor/printer_setup.dart';
import 'package:saber/data/editor/selection_clipboard.dart';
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
    required this.setPagePattern,
    required this.removeBackgroundImage,
    required this.redrawImage,
    required this.clearPage,
    required this.clearAllPages,
    required this.redrawAndSave,
    required this.pickPhotos,
    required this.importPdf,
    required this.pasteSelection,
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

  /// Gives the current page its own pattern, or the note's again if null.
  final void Function(PagePattern?) setPagePattern;
  final VoidCallback removeBackgroundImage;
  final VoidCallback redrawImage;
  final VoidCallback clearPage;
  final VoidCallback clearAllPages;
  final VoidCallback redrawAndSave;
  final Future<int> Function() pickPhotos;
  final Future<bool> Function() importPdf;

  /// Pastes what was copied from a note (see [SelectionClipboard]).
  final VoidCallback pasteSelection;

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

  EditorPage? get _page =>
      widget.coreInfo.pages.getOrNull(widget.currentPageIndex ?? -1);

  /// Whether the pattern options change the current page only (see
  /// [EditorPage.pattern]) instead of the whole note: to start with, if it
  /// has its own.
  late var _thisPage = _page?.pattern != null;

  /// The pattern the options show and change.
  PagePattern get _pattern => switch (_page) {
    final page? when _thisPage => widget.coreInfo.patternOf(page),
    _ => widget.coreInfo.notePattern,
  };

  void _setPattern(CanvasBackgroundPattern pattern) => _thisPage
      ? widget.setPagePattern(_pattern.copyWith(pattern: pattern))
      : widget.setBackgroundPattern(pattern);

  /// What the spacing slider can be set to, in mm: [PatternLayout.mmStep]s
  /// within [Stows.lineHeightRange].
  static final spacingRangeMm = (
    min:
        (EditorPage.unitsToMm(Stows.lineHeightRange.min) / PatternLayout.mmStep)
            .ceil() *
        PatternLayout.mmStep,
    max:
        (EditorPage.unitsToMm(Stows.lineHeightRange.max) / PatternLayout.mmStep)
            .floor() *
        PatternLayout.mmStep,
  );

  /// Lines exactly [mm] apart (typed text: the nearest whole unit).
  void _setSpacingMm(double mm) {
    final lineHeight = EditorPage.mmToUnits(mm);
    final spacing = EditorPage.mmToExactUnits(mm);
    if (_thisPage) {
      widget.setPagePattern(
        _pattern.copyWith(
          lineHeight: lineHeight,
          layout: _pattern.layout.copyWith(spacing: spacing),
        ),
      );
    } else {
      widget.setLineHeight(lineHeight);
      widget.setPatternLayout(_pattern.layout.copyWith(spacing: spacing));
    }
  }

  void _setLineThickness(int lineThickness) => _thisPage
      ? widget.setPagePattern(_pattern.copyWith(lineThickness: lineThickness))
      : widget.setLineThickness(lineThickness);

  void _setLayout(PatternLayout layout) => _thisPage
      ? widget.setPagePattern(
          _pattern.copyWith(
            layout: layout,
            // The nearest whole unit, for typed text.
            lineHeight: layout.spacing?.round(),
          ),
        )
      : widget.setPatternLayout(layout);

  @override
  Widget build(BuildContext context) {
    final page = _page;
    final pattern = _pattern;
    // The spacing in mm, exactly (see [_setSpacingMm]).
    final spacingMm = EditorPage.unitsToMm(
      pattern.layout.spacingFor(pattern.lineHeight),
    );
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
                            backgroundPattern: pattern.pattern,
                            backgroundImage: backgroundImage,
                            overrideBoxFit: boxFit,
                            pageSize: pageSize,
                            lineHeight: pattern.lineHeight,
                            patternLayout: pattern.layout,
                            lineThickness: pattern.lineThickness,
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
            if (page != null)
              Padding(
                padding: const .symmetric(vertical: 8),
                child: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(t.editor.menu.patternFor.allPages),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text(t.editor.menu.patternFor.thisPage),
                    ),
                  ],
                  selected: {_thisPage},
                  onSelectionChanged: (selected) =>
                      setState(() => _thisPage = selected.single),
                ),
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
                      _setPattern(backgroundPattern);
                    }),
                    child: Stack(
                      children: [
                        CanvasBackgroundPreview(
                          selected: pattern.pattern == backgroundPattern,
                          invert: widget.invert,
                          backgroundColor:
                              widget.coreInfo.backgroundColor ??
                              InnerCanvas.defaultBackgroundColor,
                          backgroundPattern: backgroundPattern,
                          backgroundImage: null, // focus on background pattern
                          pageSize: pageSize,
                          lineHeight: pattern.lineHeight,
                          patternLayout: pattern.layout,
                          lineThickness: pattern.lineThickness,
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
            if (pattern.pattern == .log)
              _LogPatternOptions(
                layout: pattern.layout,
                page: pageSize,
                setPatternLayout: (layout) =>
                    setState(() => _setLayout(layout)),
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
                Text('${spacingMm.toStringAsFixed(1)} mm'),
                Expanded(
                  child: Slider(
                    value: spacingMm.clamp(
                      spacingRangeMm.min,
                      spacingRangeMm.max,
                    ),
                    min: spacingRangeMm.min,
                    max: spacingRangeMm.max,
                    divisions:
                        ((spacingRangeMm.max - spacingRangeMm.min) /
                                PatternLayout.mmStep)
                            .round(),
                    onChanged: (double mm) => setState(() {
                      _setSpacingMm(mm);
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
                              pattern.layout.spacingFor(pattern.lineHeight),
                            ),
                          ) ==
                          units,
                      // Exactly [mm] apart.
                      onSelected: (_) => setState(() {
                        _setLayout(
                          pattern.layout.copyWith(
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
                Text(pattern.lineThickness.toString()),
                Expanded(
                  child: Slider(
                    value: pattern.lineThickness.toDouble(),
                    min: Stows.lineThicknessRange.min.toDouble(),
                    max: Stows.lineThicknessRange.max.toDouble(),
                    divisions:
                        Stows.lineThicknessRange.max -
                        Stows.lineThicknessRange.min,
                    onChanged: (double value) => setState(() {
                      _setLineThickness(value.round());
                    }),
                  ),
                ),
              ],
            ),
            _PatternLayoutSection(
              // Stays open when the log options appear above it.
              key: const ValueKey(_PatternLayoutSection),
              pattern: pattern,
              pageSize: pageSize,
              setPatternLayout: (layout) => setState(() => _setLayout(layout)),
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
                // Only once something's been copied.
                if (SelectionClipboard.current != null)
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.pasteSelection();
                    },
                    child: Text(t.editor.selectionBar.paste),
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
    required this.pattern,
    required this.pageSize,
    required this.setPatternLayout,
  });

  final PagePattern pattern;
  final Size pageSize;
  final ValueChanged<PatternLayout> setPatternLayout;

  @override
  Widget build(BuildContext context) {
    final layout = pattern.layout;
    final strings = t.editor.menu.patternLayout;
    final spacing = layout.spacingFor(pattern.lineHeight);
    final start = layout.startFor(spacing);
    final padding = layout.padding;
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
          fineStep: PatternLayout.mmFineStep,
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
          fineStep: PatternLayout.mmFineStep,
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
          fineStep: PatternLayout.mmFineStep,
          min: 0,
          value: mm(start.dx),
          onChanged: (value) => setPatternLayout(
            layout.copyWith(start: Offset(units(value), start.dy)),
          ),
        ),
        for (final row in [
          [
            (
              strings.marginLeft,
              padding.left,
              (double v) => padding.copyWith(left: v),
            ),
            (
              strings.marginRight,
              padding.right,
              (double v) => padding.copyWith(right: v),
            ),
          ],
          [
            (
              strings.marginTop,
              padding.top,
              (double v) => padding.copyWith(top: v),
            ),
            (
              strings.marginBottom,
              padding.bottom,
              (double v) => padding.copyWith(bottom: v),
            ),
          ],
        ])
          Row(
            spacing: 8,
            children: [
              for (final (label, value, withValue) in row)
                Expanded(
                  child: NumberField(
                    label: label,
                    suffix: t.editor.rulerOptions.mm,
                    step: PatternLayout.mmStep,
                    fineStep: PatternLayout.mmFineStep,
                    min: 0,
                    value: mm(value),
                    onChanged: (value) {
                      if (value >= 0) {
                        setPatternLayout(
                          layout.copyWith(padding: withValue(units(value))),
                        );
                      }
                    },
                  ),
                ),
            ],
          ),
        // The printer is a setting for all notes.
        ListenableBuilder(
          listenable: stows.printerSetup,
          builder: (context, _) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.print_outlined),
            title: Text(strings.printableArea.open),
            subtitle: Text(
              PrinterSetupDialog.summary(
                PrinterSetup.decode(stows.printerSetup.value),
              ),
            ),
            onTap: () => PrinterSetupDialog.show(
              context,
              paper: Size(
                EditorPage.unitsToMm(pageSize.width),
                EditorPage.unitsToMm(pageSize.height),
              ),
            ),
          ),
        ),
        // Set in this note before the printer setting, which it overrides.
        if (layout.printScale != 1)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${strings.printScale}: '
              '${formatNumber(layout.printScale, PrinterSetupDialog.scaleDecimals)}',
            ),
            subtitle: Text(strings.printScaleDescription),
            trailing: IconButton(
              tooltip: strings.clearPrintScale,
              icon: const Icon(Icons.close),
              onPressed: () => setPatternLayout(layout.copyWith(printScale: 1)),
            ),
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
    final area = layout.padding.deflateSize(page);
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
              FilterChip(
                label: Text(strings.logFineLines),
                selected: layout.logFineLines,
                onSelected: (on) =>
                    setPatternLayout(layout.copyWith(logFineLines: on)),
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

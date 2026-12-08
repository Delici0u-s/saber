import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_canvas_background_painter.dart';
import 'package:saber/components/number_field.dart';
import 'package:saber/components/toolbar/editor_bottom_sheet.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:saber/data/editor/printer_setup.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/extensions/canvas_background_pattern_localized.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:sbn/canvas_background_pattern.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  FlavorConfig.setup();
  const size = Size(1000, 1400);
  const lineHeight = 40;

  List<PatternElement> elements(
    CanvasBackgroundPattern pattern,
    PatternLayout layout, {
    Size size = size,
  }) => CanvasBackgroundPainter.getPatternElements(
    pattern: pattern,
    size: size,
    lineHeight: lineHeight,
    layout: layout,
  ).toList();

  Iterable<double> rows(List<PatternElement> elements) => elements
      .where((e) => e.isLine && e.start.dy == e.end.dy)
      .map((e) => e.start.dy);
  Iterable<double> columns(List<PatternElement> elements) => elements
      .where((e) => e.isLine && e.start.dx == e.end.dx)
      .map((e) => e.start.dx);

  group('PatternLayout', () {
    test('no layout draws every pattern as before', () {
      for (final pattern in CanvasBackgroundPattern.values) {
        final before = elements(pattern, .none);
        final explicit = elements(
          pattern,
          const PatternLayout(spacing: lineHeight * 1.0),
        );
        expect(
          [for (final e in explicit) (e.start, e.end)],
          [for (final e in before) (e.start, e.end)],
          reason: '$pattern',
        );
      }
      expect(rows(elements(.lined, .none)).first, lineHeight * 2);
    });

    test('exact spacing in mm', () {
      final spacing = EditorPage.mmToExactUnits(5.5);
      final ys = rows(elements(.lined, PatternLayout(spacing: spacing)))
          .toList();
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i] - ys[i - 1], moreOrLessEquals(spacing));
      }
      // Counted from the start, so no drift down a long page.
      expect(ys.last, moreOrLessEquals(spacing * (ys.length + 1)));
    });

    test('start and margins move the pattern', () {
      const layout = PatternLayout(
        spacing: 30,
        start: Offset(7, 11),
        padding: EdgeInsets.symmetric(horizontal: 50, vertical: 80),
      );
      final grid = elements(.grid, layout);
      final ys = rows(grid), xs = columns(grid);
      expect(ys.first, 80 + 11);
      expect(ys.every((y) => y >= 80 && y < size.height - 80), isTrue);
      // A column lines up with the start, the first one inside the margin.
      expect(xs.first, 50 + 7);
      expect(xs.every((x) => x >= 50 && x < size.width - 50), isTrue);
      for (final e in grid) {
        expect(e.start.dx, greaterThanOrEqualTo(50));
        expect(e.end.dx, lessThanOrEqualTo(size.width - 50));
      }

      for (final pattern in CanvasBackgroundPattern.values) {
        for (final e in elements(pattern, layout)) {
          for (final point in [e.start, e.end]) {
            expect(point.dx, inInclusiveRange(50, size.width - 50));
            expect(point.dy, inInclusiveRange(80, size.height - 80));
          }
        }
      }
    });

    test('each margin keeps its own side clear', () {
      const padding = EdgeInsets.fromLTRB(40, 10, 120, 300);
      final inside = padding.deflateRect(Offset.zero & size);
      for (final pattern in CanvasBackgroundPattern.values) {
        final els = elements(
          pattern,
          const PatternLayout(spacing: 30, padding: padding),
        );
        if (pattern != .none) expect(els, isNotEmpty);
        for (final e in els) {
          for (final point in [e.start, e.end]) {
            expect(point.dx, inInclusiveRange(inside.left, inside.right));
            expect(point.dy, inInclusiveRange(inside.top, inside.bottom));
          }
        }
      }
    });

    test('a start further than a spacing still lines columns up', () {
      final xs = columns(
        elements(.grid, const PatternLayout(spacing: 30, start: Offset(95, 0))),
      );
      expect(xs.first, 5);
    });

    test('extremes draw nothing rather than hang', () {
      for (final pattern in CanvasBackgroundPattern.values) {
        expect(elements(pattern, const PatternLayout(spacing: 0)), isEmpty);
        expect(elements(pattern, const PatternLayout(spacing: -3)), isEmpty);
        expect(
          elements(
            pattern,
            const PatternLayout(padding: EdgeInsets.symmetric(horizontal: 600)),
          ),
          isEmpty,
        );
        // A tiny page: done (older patterns may reach past it, the canvas
        // clips them).
        expect(elements(pattern, .none, size: const Size(1, 1)), isA<List>());
        // Tiny spacing on a big page: many lines but it finishes.
        expect(
          elements(pattern, const PatternLayout(spacing: 0.5)),
          pattern == .none ? isEmpty : isNotEmpty,
        );
      }
    });

    group('log paper', () {
      const area = Rect.fromLTWH(20, 30, 960, 1340);
      final padded = PatternLayout(
        padding: EdgeInsets.symmetric(
          horizontal: area.left,
          vertical: area.top,
        ),
        decades: 3,
      );
      double log10(num x) => log(x) / ln10;

      /// Where the lines other than the fine ones are, across and up, in
      /// order (up: from the bottom).
      List<double> xsOf(List<PatternElement> els) =>
          columns(els.where((e) => !e.isFine).toList()).toList()..sort();
      List<double> ysOf(List<PatternElement> els) =>
          rows(els.where((e) => !e.isFine).toList()).toList()
            ..sort((a, b) => b.compareTo(a));

      test('across: decades from the left, lines at 1 to 9', () {
        final els = elements(.log, padded);
        final xs = xsOf(els);
        final decade = area.width / 3;
        expect(xs, hasLength(3 * 9 + 1)); // and the right edge's decade
        for (var d = 0; d < 3; d++) {
          for (var k = 1; k <= 9; k++) {
            expect(
              xs[d * 9 + k - 1],
              moreOrLessEquals(area.left + (d + log10(k)) * decade),
            );
          }
        }
        expect(xs.last, moreOrLessEquals(area.right));
        final majors = els.where((e) => e.isMajor).map((e) => e.start.dx);
        expect(majors, hasLength(4));
        // Linear up, the usual spacing apart.
        final ys = ysOf(els);
        expect(ys[0] - ys[1], lineHeight);
      });

      test('up: decades from the bottom', () {
        final els = elements(.log, padded.copyWith(logAxes: .y));
        final ys = ysOf(els);
        final decade = area.height / 3;
        expect(ys.first, area.bottom);
        expect(ys[1], moreOrLessEquals(area.bottom - log10(2) * decade));
        expect(ys.last, moreOrLessEquals(area.top));
        final xs = xsOf(els);
        expect(xs[1] - xs[0], lineHeight);
      });

      test('both: square decades', () {
        final els = elements(.log, padded.copyWith(logAxes: .both, decades: 2));
        final decade = area.width / 2;
        final majorYs = ysOf(els.where((e) => e.isMajor).toList());
        expect(majorYs[1] - majorYs[0], moreOrLessEquals(-decade));
        expect(majorYs.length, (area.height / decade).floor() + 1);
      });

      test('both: own decades up, and counting from the other side', () {
        final els = elements(
          .log,
          padded.copyWith(
            logAxes: .both,
            decades: 2,
            decadesUp: 4,
            reverseX: true,
            reverseY: true,
          ),
        );
        final majors = els.where((e) => e.isMajor).toList();
        final majorXs = xsOf(majors).reversed.toList();
        final majorYs = ysOf(majors).reversed.toList();
        // From the right, and from the top.
        expect(majorXs.first, area.right);
        expect(majorXs[1], moreOrLessEquals(area.right - area.width / 2));
        expect(majorYs.first, area.top);
        expect(majorYs[1], moreOrLessEquals(area.top + area.height / 4));
        expect(majorYs, hasLength(5));
        // The 2 of the first decade, near the start (the right).
        final xs = xsOf(els).reversed.toList();
        expect(xs[1], moreOrLessEquals(area.right - log10(2) * area.width / 2));
      });

      test('the spacing divides each step into 2, 5 or 10 fine lines, '
          'no closer than a part of it, and no more than printed paper', () {
        for (final spacing in [4.0, 10.0, 25.0, 60.0, 400.0]) {
          final els = elements(
            .log,
            padded.copyWith(logAxes: .both, spacing: spacing),
          );
          final minGap = spacing * CanvasBackgroundPainter.logFineFraction;
          final all = columns(els).toList()..sort();
          for (var i = 1; i < all.length; i++) {
            final gap = all[i] - all[i - 1];
            // Fine lines only where there's room; steps (e.g. 8 to 9) may
            // be closer by themselves.
            final fineEither = els.any(
              (e) =>
                  e.isFine &&
                  e.start.dx == e.end.dx &&
                  (e.start.dx == all[i] || e.start.dx == all[i - 1]),
            );
            if (fineEither) {
              expect(gap, greaterThanOrEqualTo(minGap - 1e-6));
            }
          }
          // Each step from k to k + 1 in the first decade: the most parts
          // allowed (as given), or none.
          final decade = area.width / 3;
          final steps = xsOf(els);
          for (var k = 1; k <= 9; k++) {
            final from = steps[k - 1], to = steps[k];
            final fine = all.where((x) => x > from + 1e-6 && x < to - 1e-6);
            final parts = fine.length + 1;
            expect([
              1,
              ...CanvasBackgroundPainter.logDivisions,
            ], contains(parts));
            // The narrowest part, the last.
            double last(int p) =>
                (log10(k + 1) - log10(k + 1 - 1 / p)) * decade;
            final best = CanvasBackgroundPainter.logDivisions.firstWhere(
              (p) =>
                  p <= CanvasBackgroundPainter.logMostParts[k - 1] &&
                  last(p) >= minGap,
              orElse: () => 1,
            );
            expect(parts, best, reason: 'spacing $spacing, $k to ${k + 1}');
          }
        }
        // Finer spacing: more lines.
        int count(double spacing) => elements(
          .log,
          padded.copyWith(spacing: spacing),
        ).where((e) => e.isFine).length;
        expect(
          count(lineHeight.toDouble()),
          greaterThan(count(lineHeight * 4.0)),
        );
        // Finest: as printed, however small the spacing.
        expect(count(1), count(lineHeight / 2));
        expect(count(10000), 0);
        // At the usual spacing: like printed paper, the high end of a
        // decade (9 to 10) too, and never more than it.
        final usual = elements(.log, padded);
        final usualFine = usual
            .where((e) => e.isFine && e.start.dx == e.end.dx)
            .length;
        final decades = padded.decades;
        final printed = CanvasBackgroundPainter.logMostParts
            .map((parts) => parts - 1)
            .reduce((a, b) => a + b);
        expect(usualFine, lessThanOrEqualTo(printed * decades));
        expect(usualFine, greaterThan(printed * decades / 2));
        final decade = area.width / 3;
        final nine = area.left + log10(9) * decade;
        expect(
          usual.where(
            (e) =>
                e.isFine &&
                e.start.dx == e.end.dx &&
                e.start.dx > nine &&
                e.start.dx < area.left + decade,
          ),
          isNotEmpty,
        );
      });

      test('thin lines can be turned off, and that is saved', () {
        final off = padded.copyWith(logAxes: .both, logFineLines: false);
        final els = elements(.log, off);
        expect(els.where((e) => e.isFine), isEmpty);
        // The decades and 1 to 9 stay.
        expect(
          xsOf(els),
          xsOf(elements(.log, padded.copyWith(logAxes: .both))),
        );
        expect(PatternLayout.fromJson(off.toJson()), off);
        expect(off.toJson()['lf'], false);
        // On (the default) isn't saved.
        expect(PatternLayout.none.toJson(), isNot(contains('lf')));
      });

      test('decades and axes are saved', () {
        const layout = PatternLayout(
          logAxes: .both,
          decades: 5,
          decadesUp: 2.5,
          reverseY: true,
        );
        expect(PatternLayout.fromJson(layout.toJson()), layout);
        // Out of range or unknown: the defaults.
        expect(
          PatternLayout.fromJson(const {'la': 'z', 'ld': 99}),
          PatternLayout.none,
        );
        for (
          var decades = PatternLayout.decadesRange.min;
          decades <= PatternLayout.decadesRange.max;
          decades++
        ) {
          final xs = xsOf(elements(.log, PatternLayout(decades: decades)));
          expect(xs.length, decades * 9 + 1);
        }
      });
    });

    test('a printer that shrinks pages: its scale from paper and margins', () {
      // A4 with 3 mm margins: the width limits it.
      const a4 = PrinterSetup(
        paper: Size(210, 297),
        margins: EdgeInsets.all(3),
      );
      expect(a4.scale, moreOrLessEquals(204 / 210));
      // The height limits it.
      expect(
        const PrinterSetup(
          paper: Size(100, 100),
          margins: EdgeInsets.fromLTRB(0, 5, 1, 5),
        ).scale,
        moreOrLessEquals(0.9),
      );
      // Cutting off doesn't shrink; nothing set up neither.
      expect(a4.copyWith(mode: .cut).scale, 1);
      expect(PrinterSetup.none.scale, 1);
      // No room left: not usable.
      expect(
        const PrinterSetup(
          paper: Size(10, 10),
          margins: EdgeInsets.all(5),
        ).isValid,
        isFalse,
      );
      expect(PrinterSetup.decode(a4.encode()), a4);
      expect(PrinterSetup.decode(''), PrinterSetup.none);
      expect(PrinterSetup.decode('{'), PrinterSetup.none);
    });

    double units(double mm) => mm;

    test('fitting everything, lines print true to size and place', () {
      const printer = PrinterSetup(
        paper: Size(1000, 1400),
        margins: EdgeInsets.all(25),
        fitEverything: true,
      );
      // Otherwise the whole page is drawn bigger, the pattern with it.
      expect(
        PatternLayout.none.forPrinting(
          printer.copyWith(fitEverything: false),
          mmToUnits: units,
        ),
        PatternLayout.none,
      );
      final scale = printer.scale;
      final printed = elements(
        .lined,
        PatternLayout.none.forPrinting(printer, mmToUnits: units),
      );
      // Where the printer puts each line: shrunk about the page's middle.
      final middle = size.center(Offset.zero);
      final onPaper = [
        for (final y in rows(printed)) middle.dy + (y - middle.dy) * scale,
      ];
      final onScreen = rows(elements(.lined, .none)).toList();
      // The same lines, where they are on screen (those the paper has).
      for (final y in onScreen.where((y) => y > 0 && y < size.height)) {
        expect(onPaper.any((p) => (p - y).abs() < 1e-6), isTrue, reason: '$y');
      }
      // And as thick.
      expect(
        PatternLayout.none.forPrinting(printer, mmToUnits: units).printMagnify,
        moreOrLessEquals(1 / scale),
      );
    });

    test("a note's own print scale overrides the printer", () {
      const printer = PrinterSetup(
        paper: Size(100, 100),
        margins: EdgeInsets.all(5),
        fitEverything: true,
      );
      const layout = PatternLayout(printScale: 0.97);
      final printed = layout.forPrinting(printer, mmToUnits: units);
      expect(printed.printMagnify, moreOrLessEquals(1 / 0.97));
      expect(printed.printScale, 1);
      // Unless the whole page is drawn bigger: the pattern already is.
      expect(
        layout
            .forPrinting(
              printer.copyWith(fitEverything: false),
              mmToUnits: units,
            )
            .printMagnify,
        1,
      );
      expect(
        PatternLayout.none.forPrinting(PrinterSetup.none, mmToUnits: units),
        PatternLayout.none,
      );
    });

    test('cut off by the printer, the pattern stays inside the rest', () {
      const margins = EdgeInsets.fromLTRB(30, 50, 40, 60);
      const printer = PrinterSetup(
        paper: Size(1000, 1400),
        margins: margins,
        mode: .cut,
      );
      final layout = PatternLayout.none.forPrinting(printer, mmToUnits: units);
      expect(layout.printMagnify, 1);
      final grid = elements(.grid, layout);
      final ys = rows(grid), xs = columns(grid);
      expect(ys.reduce(min), greaterThanOrEqualTo(margins.top));
      expect(ys.reduce(max), lessThanOrEqualTo(size.height - margins.bottom));
      expect(xs.reduce(min), greaterThanOrEqualTo(margins.left));
      expect(xs.reduce(max), lessThanOrEqualTo(size.width - margins.right));
      for (final line in grid) {
        for (final end in [line.start, line.end]) {
          expect(
            margins.deflateRect(Offset.zero & size).inflate(1e-6).contains(end),
            isTrue,
          );
        }
      }
      // Spaced as on screen.
      final spacing = ys.skip(1).first - ys.first;
      expect(spacing, moreOrLessEquals(lineHeight.toDouble()));
    });

    test('saved in the note, and only when set', () {
      expect(PatternLayout.none.toJson(), isEmpty);
      const layout = PatternLayout(
        spacing: 18.9,
        start: Offset(2.5, 40),
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 20),
        printScale: 0.97,
      );
      expect(PatternLayout.fromJson(layout.toJson()), layout);
      // Matching sides as two lengths, as older versions read them.
      expect(layout.toJson()['pp'], [10, 20]);
      const uneven = PatternLayout(padding: EdgeInsets.fromLTRB(1, 2, 3, 4));
      expect(uneven.toJson()['pp'], [1, 2, 3, 4]);
      expect(PatternLayout.fromJson(uneven.toJson()), uneven);
      expect(PatternLayout.fromJson(const {'pp': 'bad'}), PatternLayout.none);
      expect(PatternLayout.decode(layout.encode()), layout);
      expect(PatternLayout.decode('not json'), PatternLayout.none);
      expect(PatternLayout.fromJson(const {}), PatternLayout.none);

      final note = EditorCoreInfo(filePath: '/pattern_layout_test')
        ..patternLayout = layout;
      final (json, _) = note.toJson();
      final loaded = EditorCoreInfo.fromJson(
        json,
        filePath: note.filePath,
        onlyFirstPage: false,
      );
      expect(loaded.patternLayout, layout);

      // A note from before has no layout.
      json.removeWhere((key, _) => layout.toJson().containsKey(key));
      expect(
        EditorCoreInfo.fromJson(
          json,
          filePath: note.filePath,
          onlyFirstPage: false,
        ).patternLayout,
        PatternLayout.none,
      );
    });
  });

  testWidgets('typed in mm in the menu, kept for new notes', (tester) async {
    setupMockPathProvider();
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
    // A tall screen, so the whole menu fits.
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      TranslationProvider(child: MaterialApp(home: Editor())),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    final strings = t.editor.menu.patternLayout;
    await tester.tap(find.text(strings.title));
    await tester.pumpAndSettle();

    Finder field(String label) => find.widgetWithText(TextField, label);
    await tester.enterText(field(strings.spacing), '5,5');
    await tester.enterText(field(strings.marginLeft), '12');
    await tester.pump();
    await tester.enterText(field(strings.marginBottom), '3');
    await tester.pump();

    final layout = state.coreInfo.patternLayout;
    expect(layout.spacing, moreOrLessEquals(EditorPage.mmToExactUnits(5.5)));
    expect(
      layout.padding.left,
      moreOrLessEquals(EditorPage.mmToExactUnits(12)),
    );
    expect(
      layout.padding.bottom,
      moreOrLessEquals(EditorPage.mmToExactUnits(3)),
    );
    expect(layout.padding.right, 0);
    expect(layout.padding.top, 0);
    // The whole-unit spacing older versions and typed text use follows.
    expect(state.coreInfo.lineHeight, layout.spacing!.round());
    expect(PatternLayout.decode(stows.lastPatternLayout.value), layout);

    // Out of range: ignored.
    await tester.enterText(field(strings.spacing), '0.01');
    await tester.pump();
    expect(state.coreInfo.patternLayout, layout);

    // A standard spacing: exactly that, keeping the rest.
    final chip = find.widgetWithText(ChoiceChip, '10 mm');
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pump();
    expect(state.coreInfo.patternLayout.spacing, EditorPage.mmToExactUnits(10));
    expect(state.coreInfo.patternLayout.padding, layout.padding);
    expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
    expect(
      find.descendant(of: field(strings.spacing), matching: find.text('10')),
      findsOneWidget,
    );

    // The slider sets exact half millimetres too, keeping the rest.
    final slider = find.byType(Slider).first;
    await tester.ensureVisible(slider);
    await tester.tap(slider);
    await tester.pump();
    final slid = EditorPage.unitsToMm(state.coreInfo.patternLayout.spacing!);
    expect(slid * 2, moreOrLessEquals((slid * 2).roundToDouble()));
    expect(state.coreInfo.patternLayout.padding, layout.padding);

    // Log options show only for log paper.
    expect(find.text(strings.logAxes), findsNothing);
    final logPreview = find.text(CanvasBackgroundPattern.log.localizedName);
    await tester.scrollUntilVisible(
      logPreview,
      size.width / 4,
      // The pattern list, the first (text fields scroll sideways too).
      scrollable: find
          .descendant(
            of: find.byType(EditorBottomSheet),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable && widget.axisDirection == .right,
            ),
          )
          .first,
    );
    await tester.tap(logPreview);
    await tester.pumpAndSettle();
    expect(state.coreInfo.backgroundPattern, CanvasBackgroundPattern.log);
    await tester.tap(find.text(strings.logBoth));
    await tester.pumpAndSettle();
    Finder stepper(String label) => find.ancestor(
      of: find.text(label),
      matching: find.byType(NumberStepper),
    );
    Future<void> plus(String label) async {
      final button = find.descendant(
        of: stepper(label),
        matching: find.byIcon(Icons.add),
      );
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    // A row per axis: its decades beside its direction, lined up.
    final across = tester.getRect(stepper(strings.decadesAcross));
    final up = tester.getRect(stepper(strings.decadesUp));
    final reverseX = tester.getRect(find.byTooltip(strings.reverseX));
    final reverseY = tester.getRect(find.byTooltip(strings.reverseY));
    expect(reverseX.center.dy, moreOrLessEquals(across.center.dy));
    expect(reverseY.center.dy, moreOrLessEquals(up.center.dy));
    expect(up.top, greaterThanOrEqualTo(across.bottom));
    expect(reverseX.left, moreOrLessEquals(reverseY.left));
    expect(across.center.dx, moreOrLessEquals(up.center.dx));

    await plus(strings.decadesAcross);
    await plus(strings.decadesUp);
    await tester.tap(find.byTooltip(strings.reverseY));
    await tester.pumpAndSettle();
    final logLayout = state.coreInfo.patternLayout;
    expect(logLayout.logAxes, LogAxes.both);
    expect(logLayout.decades, PatternLayout.defaultDecades + 1);
    expect(logLayout.decadesUp, isNotNull);
    expect(logLayout.decadesUp! % 1, 0, reason: 'a whole number of steps');
    expect(logLayout.reverseX, isFalse);
    expect(logLayout.reverseY, isTrue);
    // Thin lines: on until turned off.
    expect(logLayout.logFineLines, isTrue);
    final thin = find.text(strings.logFineLines);
    await tester.ensureVisible(thin);
    await tester.tap(thin);
    await tester.pumpAndSettle();
    expect(state.coreInfo.patternLayout.logFineLines, isFalse);
    expect(state.coreInfo.patternLayout.reverseY, isTrue);
    // The rest is kept.
    expect(state.coreInfo.patternLayout.padding, layout.padding);

    // The printer, set up for all notes (not this one).
    final noteLayout = state.coreInfo.patternLayout;
    final printer = find.text(strings.printableArea.open);
    await tester.ensureVisible(printer);
    await tester.tap(printer);
    await tester.pumpAndSettle();
    final dialog = strings.printableArea;
    await tester.enterText(field(dialog.paperWidth), '210');
    await tester.enterText(field(dialog.paperHeight), '297');
    for (final margin in [
      dialog.marginLeft,
      dialog.marginRight,
      dialog.marginTop,
      dialog.marginBottom,
    ]) {
      // The dialog's, over the menu's own margins.
      await tester.enterText(
        find.descendant(of: find.byType(AlertDialog), matching: field(margin)),
        '3',
      );
    }
    await tester.pump();
    await tester.tap(find.text(dialog.apply));
    await tester.pumpAndSettle();
    final setup = PrinterSetup.decode(stows.printerSetup.value);
    expect(setup.paper, const Size(210, 297));
    expect(setup.mode, PrinterMarginMode.shrink);
    expect(setup.scale, moreOrLessEquals(204 / 210));
    expect(state.coreInfo.patternLayout, noteLayout);
    expect(find.textContaining('0.9714'), findsOneWidget);

    stows.printerSetup.value = PrinterSetup.none.encode();
    stows.lastPatternLayout.value = PatternLayout.none.encode();
    stows.lastBackgroundPattern.value =
        stows.lastBackgroundPattern.defaultValue;
  });
}

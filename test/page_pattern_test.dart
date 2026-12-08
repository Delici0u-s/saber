import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/components/toolbar/editor_bottom_sheet.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/page_pattern.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:saber/data/editor/printer_setup.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/i18n/extensions/canvas_background_pattern_localized.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:sbn/canvas_background_pattern.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  FlavorConfig.setup();

  const own = PagePattern(
    pattern: .millimetre,
    lineHeight: 47,
    lineThickness: 2,
    layout: PatternLayout(spacing: 47.6, padding: EdgeInsets.all(10)),
  );

  EditorCoreInfo note() => EditorCoreInfo(filePath: '/page_pattern_test')
    ..backgroundPattern = .lined
    ..lineHeight = 40
    ..lineThickness = 3
    ..patternLayout = PatternLayout.none
    ..pages.addAll([EditorPage(), EditorPage(pattern: own), EditorPage()]);

  test('a page shows its own pattern, the others the note\'s', () {
    final info = note();
    expect(info.patternOf(info.pages[0]), info.notePattern);
    expect(info.patternOf(info.pages[1]), own);
    expect(info.lineHeightOn(1), own.lineHeight);
    expect(info.lineHeightOn(0), 40);
    expect(info.lineHeightOn(99), 40, reason: 'no such page: the note\'s');
  });

  test('saved with the page, and read back; older notes have none', () {
    final info = note();
    final (json, _) = info.toJson();
    final pages = json['z'] as List;
    expect((pages[0] as Map).containsKey(EditorPage.patternKey), isFalse);
    expect((pages[1] as Map).containsKey(EditorPage.patternKey), isTrue);

    final read = EditorCoreInfo.fromJson(
      json,
      filePath: info.filePath,
      onlyFirstPage: false,
    );
    expect(read.pages[0].pattern, isNull);
    expect(read.pages[1].pattern, own);
    expect(read.notePattern, info.notePattern);

    // Partly saved: the rest from the note's.
    final partial = PagePattern.fromJson(const {
      'p': 'grid',
    }, fallback: info.notePattern);
    expect(partial.pattern, CanvasBackgroundPattern.grid);
    expect(partial.lineHeight, info.lineHeight);
  });

  test('copies of the page (exports, duplicates) keep it', () {
    final page = note().pages[1];
    expect(page.copyWith().pattern, own);
    expect(page.cloneForRasterization().pattern, own);
  });

  test('exports adjust every page\'s pattern for the printer', () {
    final info = note();
    const printer = PrinterSetup(
      paper: Size(210, 297),
      margins: EdgeInsets.all(5),
    );
    final export = info.copyWith(printingOn: printer);
    for (final page in info.pages) {
      final pattern = info.patternOf(page);
      expect(
        export.patternOf(page).layout,
        pattern.layout.forPrinting(
          printer,
          mmToUnits: EditorPage.mmToExactUnits,
        ),
      );
      expect(export.patternOf(page).pattern, pattern.pattern);
    }
    expect(info.printingOn, isNull, reason: 'the note itself is unchanged');
  });

  testWidgets(
    'This page in the menu, undone, and reset from the page manager',
    (tester) async {
      setupMockPathProvider();
      await tester.runAsync(
        () => FileManager.init(shouldWatchRootDirectory: false),
      );
      tester.view.physicalSize = const Size(1200, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        TranslationProvider(child: MaterialApp(home: Editor())),
      );
      final state = tester.state<EditorState>(find.byType(Editor));
      addTearDown(state.cancelAutosaveAndMarkSaved);
      await tester.pumpAndSettle();
      final notePattern = state.coreInfo.backgroundPattern;
      final wanted = CanvasBackgroundPattern.values.firstWhere(
        (p) => p != notePattern && p != .none,
      );

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.editor.menu.patternFor.thisPage));
      await tester.pumpAndSettle();
      final preview = find.text(wanted.localizedName);
      await tester.scrollUntilVisible(
        preview,
        100,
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
      await tester.tap(preview);
      await tester.pumpAndSettle();

      final page = state.coreInfo.pages[0];
      expect(page.pattern?.pattern, wanted);
      expect(state.coreInfo.backgroundPattern, notePattern);
      // And drawn there.
      final painter = InnerCanvas.backgroundPainter(
        tester.element(find.byType(Editor)),
        state.coreInfo,
        page,
      );
      expect(painter.backgroundPattern, wanted);

      // The thickness slider changes the page's too, not the note's.
      final noteThickness = state.coreInfo.lineThickness;
      final thickness = find.byType(Slider).at(1);
      await tester.ensureVisible(thickness);
      await tester.drag(thickness, const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(page.pattern!.lineThickness, isNot(noteThickness));
      expect(state.coreInfo.lineThickness, noteThickness);

      // Back to All pages: shows and changes the note's.
      await tester.tap(find.text(t.editor.menu.patternFor.allPages));
      await tester.pumpAndSettle();
      final selected = tester
          .widgetList<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>))
          .single
          .selected;
      expect(selected, {false});

      Navigator.of(tester.element(find.byType(EditorBottomSheet))).pop();
      await tester.pumpAndSettle();

      state.undo();
      await tester.pump();
      expect(page.pattern, isNull);
      state.redo();
      await tester.pump();
      expect(page.pattern?.pattern, wanted);

      // The page manager marks the page; its button gives it the note's.
      await tester.tap(find.byTooltip(t.editor.pages));
      await tester.pumpAndSettle();
      final mark = find.byTooltip(
        t.editor.menu.ownPattern(pattern: wanted.localizedName),
      );
      expect(mark, findsOneWidget, reason: 'only the page with its own');
      await tester.tap(mark);
      await tester.pumpAndSettle();
      expect(page.pattern, isNull);
      expect(mark, findsNothing);
    },
  );

  testWidgets('the pattern stays with its page when pages move', (
    tester,
  ) async {
    setupMockPathProvider();
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
    await tester.pumpWidget(
      TranslationProvider(child: MaterialApp(home: Editor())),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    await tester.pumpAndSettle();
    final pages = state.coreInfo.pages;
    while (pages.length < 4) {
      state.insertPageAfter(pages.length - 1);
    }
    final own = PagePattern(
      pattern: CanvasBackgroundPattern.values.firstWhere(
        (p) => p != state.coreInfo.backgroundPattern && p != .none,
      ),
      lineHeight: state.coreInfo.lineHeight,
      lineThickness: state.coreInfo.lineThickness,
      layout: state.coreInfo.patternLayout,
    );
    final marked = pages[1];
    state.setPagePattern(1, own);

    // A page added before it, then it moved to the front, as the page
    // manager does.
    state.insertPageAfter(0);
    final added = pages[1];
    expect(pages.indexOf(marked), 2);
    pages.insert(0, pages.removeAt(pages.indexOf(marked)));
    for (final (i, page) in pages.indexed) {
      page.updatePageIndex(i);
    }
    for (final page in pages) {
      expect(page.pattern, page == marked ? own : isNull);
    }
    final others = pages.where((p) => p != added).toList();

    // Undone after moving: the added page goes, wherever it is now...
    state.undo();
    expect(pages, others);
    // ...then that page loses its pattern, and no other page changes.
    state.undo();
    expect(pages, others);
    for (final page in pages) {
      expect(page.pattern, isNull);
    }
    state.redo();
    expect(marked.pattern, own);
  });

  testWidgets('the spacing slider sets exact millimetres', (tester) async {
    setupMockPathProvider();
    await tester.runAsync(
      () => FileManager.init(shouldWatchRootDirectory: false),
    );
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
    Slider spacing() => tester.widget<Slider>(
      find
          .descendant(
            of: find.byType(EditorBottomSheet),
            matching: find.byType(Slider),
          )
          .first,
    );
    // Every step is a whole number of half millimetres.
    final steps = spacing().divisions!;
    expect(
      (spacing().max - spacing().min) / steps,
      moreOrLessEquals(PatternLayout.mmStep),
    );

    for (final (mm, thisPage) in [(5.0, false), (7.5, true)]) {
      if (thisPage) {
        await tester.tap(find.text(t.editor.menu.patternFor.thisPage));
        await tester.pumpAndSettle();
      }
      spacing().onChanged!(mm);
      await tester.pumpAndSettle();
      final pattern = thisPage
          ? state.coreInfo.pages.first.pattern!
          : state.coreInfo.notePattern;
      expect(
        EditorPage.unitsToMm(pattern.layout.spacingFor(pattern.lineHeight)),
        moreOrLessEquals(mm),
      );
      expect(pattern.lineHeight, EditorPage.mmToUnits(mm));
      expect(find.text('${mm.toStringAsFixed(1)} mm'), findsOneWidget);
    }
  });
}

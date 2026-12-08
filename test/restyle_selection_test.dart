import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/pencil_shader.dart';
import 'package:saber/components/toolbar/pen_modal.dart';
import 'package:saber/components/toolbar/size_picker.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/data/tools/select_box.dart';
import 'package:saber/data/tools/tool_tabs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:sbn/tool_id.dart';

import 'utils/test_mock_channel_handlers.dart';

/// With strokes selected, a pen tab changes them.
void main() {
  testGoldens('a pen tab restyles selected strokes, with undo', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlavorConfig.setup();
    setupMockPathProvider();
    setupMockPrinting();
    await tester.runAsync(
      () => Future.wait([
        FileManager.init(shouldWatchRootDirectory: false),
        // Pencil strokes are drawn with it.
        PencilShader.init(),
      ]),
    );
    await tester.pumpWidget(
      TranslationProvider(
        child: ScreenshotApp(
          device: GoldenScreenshotDevices.androidPhone.device,
          home: Editor(),
        ),
      ),
    );
    final state = tester.state<EditorState>(find.byType(Editor));
    addTearDown(state.cancelAutosaveAndMarkSaved);
    await tester.pumpAndSettle();

    final page = state.coreInfo.pages.first;
    List<Stroke> strokes() => state.coreInfo.pages.first.strokes;
    Offset onScreen(Offset onPage) => page.renderBox!.localToGlobal(onPage);
    Future<void> drag(Offset from, Offset to) async {
      final gesture = await tester.startGesture(from);
      for (var t = 1; t <= 10; t++) {
        await gesture.moveTo(Offset.lerp(from, to, t / 10)!);
        await tester.pump(const Duration(milliseconds: 8));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    Future<void> tapTab(String tooltip) async {
      // The toolbar's tab, not a button of the same name in the options.
      final inOptions = find
          .descendant(
            of: find.byType(PenModal),
            matching: find.byTooltip(tooltip),
          )
          .evaluate()
          .toSet();
      await tester.tap(
        find.byElementPredicate(
          (element) =>
              find.byTooltip(tooltip).evaluate().contains(element) &&
              !inOptions.contains(element),
        ),
      );
      await tester.pumpAndSettle();
    }

    // Two ballpoint lines, selected.
    state.currentTool = Pen.ballpointPen();
    Pen.currentPen = state.currentTool as Pen;
    for (final y in const [300.0, 400.0]) {
      await drag(onScreen(Offset(200, y)), onScreen(Offset(600, y)));
    }
    final originals = List.of(strokes());
    expect(originals.map((s) => s.toolId), everyElement(ToolId.ballpointPen));
    state.currentTool = SelectBox.currentSelect;
    await drag(
      onScreen(const Offset(150, 250)),
      onScreen(const Offset(650, 450)),
    );
    expect(SelectBox.currentSelect.selectResult.strokes, hasLength(2));

    // The pen's tab, then Pencil in it, makes them pencil strokes, still
    // selected, with the pencil's options open.
    await tapTab(ToolTabs.pen.name);
    final undoneToPen = List.of(strokes());
    final pencilButton = find.descendant(
      of: find.byType(PenModal),
      matching: find.byTooltip(t.editor.pens.pencil),
    );
    await tester.ensureVisible(pencilButton);
    await tester.pumpAndSettle();
    await tester.tap(pencilButton);
    await tester.pumpAndSettle();
    expect(strokes().map((s) => s.toolId), everyElement(ToolId.pencil));
    expect(
      strokes().map((s) => s.options.size),
      everyElement(Pencil.currentPencil.options.size),
    );
    expect(state.currentTool, isA<Select>());
    expect(SelectBox.currentSelect.selectResult.strokes, hasLength(2));
    expect(find.byType(SizePicker), findsOneWidget);

    // Changing the size in them changes the strokes too, in one step.
    final slider = find.descendant(
      of: find.byType(SizePicker),
      matching: find.byType(CustomPaint),
    );
    final sizeBefore = strokes().first.options.size;
    await tester.ensureVisible(slider.last);
    await tester.pumpAndSettle();
    await tester.drag(slider.last, const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(strokes().first.options.size, isNot(sizeBefore));
    expect(strokes().first.options.size, Pencil.currentPencil.options.size);

    // Undo: the size, then the pencil.
    state.undo();
    await tester.pumpAndSettle();
    expect(strokes().first.options.size, sizeBefore);
    state.undo();
    await tester.pumpAndSettle();
    expect(strokes(), undoneToPen);

    // Tapping the tab again (after restyling) closes it and draws with what
    // was picked in it.
    await tapTab(t.editor.pens.pencil);
    expect(state.currentTool, Pencil.currentPencil);
    await tester.pump(const Duration(seconds: 10));
  });
}

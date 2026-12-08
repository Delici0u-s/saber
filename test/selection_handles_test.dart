import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/components/toolbar/group_divider.dart';
import 'package:saber/components/toolbar/selection_bar.dart';
import 'package:saber/data/editor/selection_transform.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select_box.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

void main() {
  testGoldens(
    'resizing and rotating a selection, with undo, then unselecting',
    (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlavorConfig.setup();
      setupMockPathProvider();
      setupMockPrinting();
      await tester.runAsync(FileManager.init);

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

      // A line on the page, then a box selection around it.
      await drag(
        onScreen(const Offset(300, 400)),
        onScreen(const Offset(600, 400)),
      );
      expect(strokes(), hasLength(1));
      final original = strokes().single;
      final originalBounds = original.lowQualityPath.getBounds();

      state.currentTool = SelectBox.currentSelect;
      await drag(
        onScreen(const Offset(250, 300)),
        onScreen(const Offset(650, 500)),
      );
      final select = SelectBox.currentSelect;
      SelectionBox box() => select.selectResult.box!;
      expect(select.selectResult.strokes, [original]);

      // A corner: bigger, keeping proportions.
      final corner = box().handlePosition(.bottomRight);
      await drag(onScreen(corner), onScreen(corner + const Offset(150, 0)));
      final resized = strokes().single;
      expect(resized, isNot(same(original)));
      final resizedBounds = resized.lowQualityPath.getBounds();
      expect(resizedBounds.width, greaterThan(originalBounds.width * 1.3));
      expect(resized.options.size, greaterThan(original.options.size));
      expect(box().rect.contains(resizedBounds.topLeft), isTrue);
      expect(box().rect.contains(resizedBounds.bottomRight), isTrue);

      // Rotating a quarter turn makes the line stand up.
      final rotateHandle = box().handlePosition(.rotate);
      final center = box().rect.center;
      final quarterTurn =
          center +
          Offset(-(rotateHandle - center).dy, (rotateHandle - center).dx);
      await drag(onScreen(rotateHandle), onScreen(quarterTurn));
      final rotatedBounds = strokes().single.lowQualityPath.getBounds();
      expect(rotatedBounds.height, greaterThan(rotatedBounds.width * 3));

      // Copy, then Unselect, at the end of the bar; no thickness slider.
      final tooltips = tester
          .widgetList<IconButton>(
            find.descendant(
              of: find.byType(SelectionBar),
              matching: find.byType(IconButton),
            ),
          )
          .map((button) => button.tooltip)
          .toList();
      expect(tooltips.sublist(tooltips.length - 2), [
        t.editor.selectionBar.copy,
        t.editor.selectionBar.unselect,
      ]);
      expect(
        find.descendant(
          of: find.byType(SelectionBar),
          matching: find.byType(Slider),
        ),
        findsNothing,
      );
      // Lines between its groups.
      expect(
        find.descendant(
          of: find.byType(SelectionBar),
          matching: find.byType(GroupDivider),
        ),
        findsWidgets,
      );
      // (The bar scrolls on a phone.)
      final unselect = find.byTooltip(t.editor.selectionBar.unselect);
      await tester.ensureVisible(unselect);
      await tester.pumpAndSettle();
      await tester.tap(unselect);
      await tester.pumpAndSettle();
      expect(select.doneSelecting, isFalse);
      expect(find.byType(SelectionBar), findsNothing);

      // Each was one step: undo them all and the original is back.
      for (var i = 0; i < 2; i++) {
        state.undo();
        await tester.pump();
      }
      expect(strokes().single, same(original));

      // Grabbing a handle without moving changes nothing.
      state.currentTool = SelectBox.currentSelect;
      await drag(
        onScreen(const Offset(250, 300)),
        onScreen(const Offset(650, 500)),
      );
      final still = box().handlePosition(.topLeft);
      await drag(onScreen(still), onScreen(still));
      expect(strokes().single, same(original));
    },
  );

  testGoldens('a small selection is moved by its move handle', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlavorConfig.setup();
    setupMockPathProvider();
    setupMockPrinting();
    await tester.runAsync(FileManager.init);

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

    // A short dash, selected with a box around it.
    state.currentTool = Pen.currentPen;
    await drag(
      onScreen(const Offset(400, 400)),
      onScreen(const Offset(410, 410)),
    );
    expect(strokes(), hasLength(1));
    final before = strokes().single.lowQualityPath.getBounds();
    state.currentTool = SelectBox.currentSelect;
    await drag(
      onScreen(const Offset(300, 300)),
      onScreen(const Offset(520, 520)),
    );
    final select = SelectBox.currentSelect;
    expect(select.selectResult.strokes, hasLength(1));
    final box = select.selectResult.box!;
    expect(box.handles, contains(SelectionHandle.move));

    final handle = box.handlePosition(.move);
    await drag(onScreen(handle), onScreen(handle + const Offset(100, 50)));
    final after = strokes().single.lowQualityPath.getBounds();
    expect(
      after.center - before.center,
      offsetMoreOrLessEquals(const Offset(100, 50), epsilon: 1),
    );
    expect(after.size.width, moreOrLessEquals(before.size.width, epsilon: 0.5));
  });

  test('every box has a move handle', () {
    const pixel = 1.0;
    const small = SelectionBox(
      rect: Rect.fromLTWH(0, 0, 10, 200),
      pixel: pixel,
    );
    const big = SelectionBox(rect: Rect.fromLTWH(0, 0, 200, 200), pixel: pixel);
    expect(small.handles, contains(SelectionHandle.move));
    expect(big.handles, contains(SelectionHandle.move));
    expect(small.handleAt(small.handlePosition(.move)), SelectionHandle.move);
  });

  // Where two pages meet: the rotate handle of a selection at the top of
  // the second page sticks out into the gap (or over the first page), the
  // move handle of one at the bottom of the first page into the gap below it.
  for (final edge in const ['top', 'bottom']) {
    testGoldens('handles sticking out past the $edge of a page can be '
        'grabbed', (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlavorConfig.setup();
      setupMockPathProvider();
      setupMockPrinting();
      await tester.runAsync(FileManager.init);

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
      if (state.coreInfo.pages.length < 2) state.insertPageAfter(0);
      await tester.pumpAndSettle();

      final atTop = edge == 'top';
      final pageIndex = atTop ? 1 : 0;
      final page = state.coreInfo.pages[pageIndex];
      final pageSize = page.size;
      List<Stroke> strokes() => state.coreInfo.pages[pageIndex].strokes;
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

      // Scroll the edge to the middle of the screen.
      final viewer = find.byType(InteractiveCanvasViewer);
      final controller = tester
          .widget<InteractiveCanvasViewer>(viewer)
          .transformationController!;
      final edgeOnScreen = state.coreInfo.pages[0].renderBox!.localToGlobal(
        Offset(0, state.coreInfo.pages[0].size.height),
      );
      controller.value = Matrix4.translationValues(
        0,
        tester.getCenter(viewer).dy - edgeOnScreen.dy,
        0,
      )..multiply(controller.value);
      await tester.pumpAndSettle();

      // A line along the edge, selected.
      final y = atTop ? 30.0 : pageSize.height - 30;
      final x = pageSize.width / 2;
      state.currentTool = Pen.currentPen;
      await drag(onScreen(Offset(x - 100, y)), onScreen(Offset(x + 100, y)));
      expect(strokes(), hasLength(1));
      final before = strokes().single.lowQualityPath.getBounds();
      state.currentTool = SelectBox.currentSelect;
      await drag(
        onScreen(Offset(x - 150, y - 20)),
        onScreen(Offset(x + 150, y + 20)),
      );
      final select = SelectBox.currentSelect;
      expect(select.selectResult.strokes, hasLength(1));
      final box = select.selectResult.box!;

      final handle = box.handlePosition(atTop ? .rotate : .move);
      expect(
        Offset.zero & pageSize,
        isNot(contains(handle)),
        reason: 'the handle sticks out past the page',
      );
      // The rotate handle is dragged sideways (turning), the move handle
      // down.
      final by = atTop ? const Offset(80, 0) : const Offset(0, 20);
      await drag(onScreen(handle), onScreen(handle + by));

      expect(strokes(), hasLength(1), reason: 'still on its page');
      final after = strokes().single.lowQualityPath.getBounds();
      if (atTop) {
        expect(after.height, greaterThan(before.height * 2), reason: 'turned');
      } else {
        expect(
          after.center - before.center,
          offsetMoreOrLessEquals(by, epsilon: 1),
        );

        // Dragged well past the edge, it goes onto the next page.
        final moved = select.selectResult.box!.handlePosition(.move);
        await drag(
          onScreen(moved),
          onScreen(moved + Offset(0, SelectionBox.stem * 4 * box.pixel)),
        );
        expect(strokes(), isEmpty);
        expect(state.coreInfo.pages[1].strokes, hasLength(1));
      }
    });
  }
}

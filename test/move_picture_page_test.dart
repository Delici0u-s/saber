import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/canvas_image.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/data/editor/selection_transform.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/select_box.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// A picture dropped with its middle past the edge of its page goes onto
/// the page there.
void main() {
  // From as small as a picture can be grabbed by its middle (smaller ones
  // are all resize handles) to a big one.
  for (final size in [
    Size.square(CanvasImage.minInteractiveSize * 2),
    const Size(600, 450),
  ]) {
    testGoldens('dragging a ${size.width.round()} wide picture between pages '
        '(and undo)', (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlavorConfig.setup();
      setupMockPathProvider();
      setupMockPrinting();
      await tester.runAsync(
        () => FileManager.init(shouldWatchRootDirectory: false),
      );
      // No unloading timer left when the picture's widget goes at the end.
      EditorImage.shouldLoadOutImmediately = true;
      addTearDown(() => EditorImage.shouldLoadOutImmediately = false);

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
      final first = state.coreInfo.pages[0], second = state.coreInfo.pages[1];

      // The pages' edge in the middle of the screen.
      final viewer = find.byType(InteractiveCanvasViewer);
      final controller = tester
          .widget<InteractiveCanvasViewer>(viewer)
          .transformationController!;
      final edge = first.renderBox!.localToGlobal(Offset(0, first.size.height));
      controller.value = Matrix4.translationValues(
        0,
        tester.getCenter(viewer).dy - edge.dy,
        0,
      )..multiply(controller.value);
      await tester.pumpAndSettle();

      // Pictures are moved with the selection tool.
      state.currentTool = SelectBox.currentSelect;
      // A picture near the bottom of the first page.
      final picture = SvgEditorImage(
        id: state.coreInfo.nextImageId++,
        assetCache: state.coreInfo.assetCache,
        svgString:
            '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10">'
            '<rect width="10" height="10"/></svg>',
        svgFile: null,
        pageIndex: 0,
        pageSize: first.size,
        onMoveImage: state.onMoveImage,
        onDeleteImage: state.onDeleteImage,
        onMiscChange: null,
      );
      picture.dstRect =
          Offset(
            first.size.width / 2 - size.width / 2,
            first.size.height - size.height * 1.5,
          ) &
          size;
      first.images.add(picture);
      tester.element(find.byType(Editor)).markNeedsBuild();
      await tester.pumpAndSettle();
      final start = picture.dstRect;

      final pageUnit =
          first.renderBox!.localToGlobal(const Offset(0, 1)).dy -
          first.renderBox!.localToGlobal(Offset.zero).dy;
      Offset middleOnScreen() => state
          .coreInfo
          .pages[picture.pageIndex]
          .renderBox!
          .localToGlobal(picture.dstRect.center);

      /// Selects the picture by tapping it (unless it is already), to drag
      /// it as a selection.
      Future<void> pickUp() async {
        // Only if not selected: test taps all have the same time stamp, so
        // a second would be a double tap, which switches to erasing.
        final selection = SelectBox.currentSelect;
        if (!selection.doneSelecting ||
            selection.selectResult.images.singleOrNull != picture ||
            selection.selectResult.pageIndex != picture.pageIndex) {
          selection.unselect();
          await tester.tapAt(middleOnScreen());
          await tester.pumpAndSettle();
        }
        expect(SelectBox.currentSelect.selectResult.images, [picture]);
      }

      /// Where to drag the selected picture from: its middle, or its move
      /// handle if it's too small on screen to grab inside.
      Offset grabOnScreen() {
        final page = state.coreInfo.pages[picture.pageIndex];
        final box = SelectBox.currentSelect.selectResult.box!;
        // The box is a margin of screen pixels around the picture.
        final pixel =
            (box.rect.width - picture.dstRect.width) / 2 / SelectionBox.margin;
        final onScreen = box.copyWith(pixel: pixel);
        final middle = picture.dstRect.center;
        return page.renderBox!.localToGlobal(
          onScreen.handleAt(middle) == null
              ? middle
              : onScreen.handlePosition(SelectionHandle.move),
        );
      }

      Future<void> drag(Offset by) async {
        final from = grabOnScreen();
        final gesture = await tester.startGesture(from);
        for (var t = 1; t <= 10; t++) {
          await gesture.moveTo(from + by * (t / 10));
          await tester.pump(const Duration(milliseconds: 8));
        }
        await gesture.up();
        await tester.pumpAndSettle();
      }

      await pickUp();
      // One set of handles, the selection's: the picture has none.
      expect(
        find.descendant(
          of: find.byType(CanvasImage),
          matching: find.byType(MouseRegion),
        ),
        findsNothing,
      );
      // Its options, from the selection bar or a long press.
      Future<void> close() async {
        Navigator.of(tester.element(find.text(t.editor.imageOptions.title)))
            .pop();
        await tester.pumpAndSettle();
      }

      final options = find.byTooltip(t.editor.imageOptions.title);
      expect(options, findsOneWidget);
      await tester.tap(options);
      await tester.pumpAndSettle();
      expect(find.text(t.editor.imageOptions.title), findsOneWidget);
      await close();
      await tester.longPressAt(middleOnScreen());
      await tester.pumpAndSettle();
      expect(find.text(t.editor.imageOptions.title), findsOneWidget);
      await close();
      expect(find.text(t.editor.imageOptions.title), findsNothing);

      // A drag that leaves its middle on the page: still on it.
      await pickUp();
      await drag(const Offset(0, -3 * kPanSlop));
      expect(picture.pageIndex, 0);
      expect(picture.dstRect.top, lessThan(start.top));
      final beforeDrop = picture.dstRect;
      await pickUp();

      // Dragged until its middle is past the bottom: onto the next page,
      // where it was dropped on screen.
      final past =
          first.size.height -
          picture.dstRect.center.dy +
          CanvasImage.keptOnPageFraction * first.size.shortestSide / 2 +
          // The first bit of a drag only starts it. Further is fine: it
          // can't go further past the edge (see [CanvasImage.dragBounds]).
          3 * kPanSlop / pageUnit;
      final dropped = middleOnScreen() + Offset(0, past * pageUnit);
      await drag(Offset(0, past * pageUnit));
      expect(picture.pageIndex, 1);
      expect(first.images, isNot(contains(picture)));
      expect(second.images, contains(picture));
      expect(picture.dstRect.width, moreOrLessEquals(start.width));
      expect(picture.dstRect.height, moreOrLessEquals(start.height));
      expect(
        picture.dstRect.center.dy,
        inInclusiveRange(0, second.size.height),
      );
      expect(middleOnScreen().dx, moreOrLessEquals(dropped.dx, epsilon: 1));

      // One undo puts it back where it was, on the first page; redo again.
      state.undo();
      await tester.pumpAndSettle();
      expect(picture.pageIndex, 0);
      expect(first.images, contains(picture));
      expect(second.images, isNot(contains(picture)));
      expect(picture.dstRect.topLeft.dx, moreOrLessEquals(beforeDrop.left));
      expect(picture.dstRect.top, moreOrLessEquals(beforeDrop.top));
      state.redo();
      await tester.pumpAndSettle();
      expect(picture.pageIndex, 1);
      expect(second.images, contains(picture));

      // And up past the top of the second page: back onto the first.
      final up =
          picture.dstRect.center.dy +
          CanvasImage.keptOnPageFraction * second.size.shortestSide / 2 +
          3 * kPanSlop / pageUnit;
      // (Undo and redo put it down.)
      await pickUp();
      await drag(Offset(0, -up * pageUnit));
      expect(picture.pageIndex, 0);
      expect(first.images, contains(picture));
      expect(picture.dstRect.center.dy, inInclusiveRange(0, first.size.height));
      state.undo();
      await tester.pumpAndSettle();
      expect(picture.pageIndex, 1);

      // Past the bottom of the last page: it stays on it, but did move.
      expect(state.coreInfo.pages, hasLength(2), reason: 'on the last page');
      await pickUp();
      final beforeLast = picture.dstRect;

      final toBottom =
          second.size.height -
          picture.dstRect.center.dy +
          picture.dstRect.height +
          3 * kPanSlop / pageUnit;
      await drag(Offset(0, toBottom * pageUnit));
      expect(picture.pageIndex, 1);
      expect(picture.dstRect.top, greaterThan(beforeLast.top));
      expect(
        picture.dstRect,
        CanvasImage.keptOnPage(picture.dstRect, second.size),
        reason: 'kept on the page',
      );
      state.cancelAutosaveAndMarkSaved();
      await tester.pump(const Duration(seconds: 10));
    });
  }
}

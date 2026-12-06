import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select_box.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// Undo brings back a deleted picture, however it was deleted.
void main() {
  for (final way in const ['selection', 'selection with a stroke', 'menu'])
    testGoldens('undo brings back a picture deleted by $way', (tester) async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlavorConfig.setup();
      setupMockPathProvider();
      setupMockPrinting();
      await tester.runAsync(
        () => FileManager.init(shouldWatchRootDirectory: false),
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

      final picture = SvgEditorImage(
        id: state.coreInfo.nextImageId++,
        assetCache: state.coreInfo.assetCache,
        svgString:
            '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10">'
            '<rect width="10" height="10"/></svg>',
        svgFile: null,
        pageIndex: 0,
        pageSize: page.size,
        onMoveImage: state.onMoveImage,
        onDeleteImage: state.onDeleteImage,
        onMiscChange: null,
      )..dstRect = const Rect.fromLTWH(300, 300, 200, 200);
      page.images.add(picture);
      tester.element(find.byType(Editor)).markNeedsBuild();
      await tester.pumpAndSettle();

      if (way == 'menu') {
        picture.onDeleteImage!(picture);
      } else {
        if (way == 'selection with a stroke') {
          state.currentTool = Pen.currentPen;
          await drag(
            onScreen(const Offset(300, 600)),
            onScreen(const Offset(500, 600)),
          );
        }
        state.currentTool = SelectBox.currentSelect;
        await drag(
          onScreen(const Offset(250, 250)),
          onScreen(const Offset(650, 700)),
        );
        expect(SelectBox.currentSelect.selectResult.images, [picture]);
        // Picking a colour only recolours strokes: with only a picture
        // selected, nothing to undo.
        final changes = state.history.length;
        tester.widget<Toolbar>(find.byType(Toolbar)).setColor(Colors.red);
        await tester.pumpAndSettle();
        expect(
          state.history.length,
          changes + (way == 'selection with a stroke' ? 1 : 0),
        );
        await tester.tap(find.byTooltip(t.editor.selectionBar.delete));
      }
      await tester.pumpAndSettle();
      expect(page.images, isEmpty, reason: 'deleted');
      expect(page.strokes, isEmpty, reason: 'deleted');

      state.undo();
      await tester.pumpAndSettle();
      expect(page.images, [picture], reason: 'undo brings it back');
      expect(page.strokes, hasLength(way == 'selection with a stroke' ? 1 : 0));

      state.redo();
      await tester.pumpAndSettle();
      expect(page.images, isEmpty, reason: 'redo deletes it again');

      // No saving after the test.
      state.cancelAutosaveAndMarkSaved();
      await tester.pump(const Duration(seconds: 10));
    });
}

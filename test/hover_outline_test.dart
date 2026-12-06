import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select_box.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// Hovering with a pen or mouse outlines the tool's size there.
void main() {
  for (final kind in const [PointerDeviceKind.mouse, PointerDeviceKind.stylus])
    testWidgets('hovering with a ${kind.name} outlines the tool', (
      tester,
    ) async {
      FlavorConfig.setup();
      FileManager.documentsDirectory =
          '$tmpDir/hoverOutline/${FileManager.appRootDirectoryPrefix}';
      await tester.pumpWidget(
        TranslationProvider(child: MaterialApp(home: Editor())),
      );
      final state = tester.state<EditorState>(find.byType(Editor));
      addTearDown(state.cancelAutosaveAndMarkSaved);
      await tester.pumpAndSettle();
      state.currentTool = Pen.currentPen;
      final page = state.coreInfo.pages.first;
      Offset onScreen(Offset onPage) => page.renderBox!.localToGlobal(onPage);
      final pointer = TestPointer(1, kind);
      Future<void> hover(Offset onPage) async {
        await tester.sendEventToBinding(pointer.hover(onScreen(onPage)));
        await tester.pump();
      }

      // A pen: its size at medium pressure.
      const at = Offset(300, 400);
      await tester.sendEventToBinding(
        pointer.addPointer(location: onScreen(at)),
      );
      await hover(at);
      var outline = page.hoverOutline.value!;
      expect(outline.center.dx, moreOrLessEquals(at.dx, epsilon: 0.01));
      expect(outline.center.dy, moreOrLessEquals(at.dy, epsilon: 0.01));
      expect(outline.radius, Pen.currentPen.options.size / 2);

      // It follows.
      const there = Offset(500, 200);
      await hover(there);
      expect(
        page.hoverOutline.value!.center.dx,
        moreOrLessEquals(there.dx, epsilon: 0.01),
      );

      // The eraser: its size.
      state.currentTool = Eraser.currentEraser;
      await hover(at);
      outline = page.hoverOutline.value!;
      expect(outline.radius, Eraser.currentEraser.size);

      // Off the page, or with a tool without a size: none.
      await hover(Offset(at.dx, -page.size.height / 10));
      expect(page.hoverOutline.value, isNull);
      state.currentTool = SelectBox.currentSelect;
      await hover(at);
      expect(page.hoverOutline.value, isNull);

      // Gone once hovering stops, even if the pen isn't reported as gone
      // (as some tablet drivers do); back as it moves again.
      state.currentTool = Pen.currentPen;
      await hover(at);
      expect(page.hoverOutline.value, isNotNull);
      await tester.pump(const Duration(seconds: 1));
      expect(page.hoverOutline.value, isNull);
      await hover(there);
      expect(page.hoverOutline.value, isNotNull);

      // Drawing hides it.
      await hover(at);
      expect(page.hoverOutline.value, isNotNull);
      await tester.sendEventToBinding(pointer.removePointer());
      final gesture = await tester.startGesture(onScreen(at), kind: kind);
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(page.hoverOutline.value, isNull);
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 10));
    });
}

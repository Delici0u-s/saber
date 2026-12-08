import 'package:collapsible/collapsible.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/color_bar.dart';
import 'package:saber/components/toolbar/pen_modal.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/tool_tabs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// The colour bar closes with the tool options, and with tools that don't
/// draw in a colour, instead of lingering.
void main() {
  for (final width in const [360.0, 1400.0]) {
    testWidgets('the colour bar doesn\'t linger (${width}px)', (tester) async {
      FlavorConfig.setup();
      FileManager.documentsDirectory =
          '$tmpDir/colorBar/${FileManager.appRootDirectoryPrefix}';
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: Editor()));
      final state = tester.state<EditorState>(find.byType(Editor));
      addTearDown(state.cancelAutosaveAndMarkSaved);
      await tester.pumpAndSettle();

      bool colorsOpen() => !tester
          .widget<Collapsible>(
            find
                .ancestor(
                  of: find.byType(ColorBar),
                  matching: find.byType(Collapsible),
                )
                .first,
          )
          .collapsed;
      Future<void> tap(String tooltip) async {
        // The toolbar's button, not the pen options' one of the same name.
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

      // The pen, whichever tool was used last.
      state.currentTool = Pen.currentPen;
      tester.element(find.byType(Editor)).markNeedsBuild();
      await tester.pumpAndSettle();
      final pen = Pen.currentPen.name;
      // Alone, it stays open.
      await tap(t.editor.toolbar.toggleColors);
      expect(colorsOpen(), isTrue);

      // With the pen's options: closing them closes it too.
      await tap(pen);
      expect(colorsOpen(), isTrue);
      await tap(pen);
      expect(colorsOpen(), isFalse);

      // Switching to another pen keeps it; to the eraser closes it.
      await tap(t.editor.toolbar.toggleColors);
      await tap(ToolTabs.markerKind.label);
      expect(colorsOpen(), isTrue);
      await tap(t.editor.toolbar.toggleEraser);
      expect(colorsOpen(), isFalse);
    });
  }
}

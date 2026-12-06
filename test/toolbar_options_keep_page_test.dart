import 'package:flutter_test/flutter_test.dart';
import 'package:golden_screenshot/golden_screenshot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/pen_modal.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// Opening the toolbar's options doesn't move the page on screen, wherever
/// the toolbar is (it used to push the page down from a top one). Beside a
/// toolbar on the left or right, zoomed-out pages stay centred across what's
/// left, so only their height on screen is kept there.
void main() {
  for (final side in AxisDirection.values) {
    testGoldens('toolbar $side: the page stays put', (tester) async {
      FlavorConfig.setup();
      setupMockPathProvider();
      setupMockPrinting();
      stows.editorToolbarAlignment.value = side;
      addTearDown(() => stows.editorToolbarAlignment.value = .down);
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
      Offset pageOnScreen() => page.renderBox!.localToGlobal(Offset.zero);

      // The toolbar's pen tab, not a button of the same name in its options.
      Future<void> tapPenTab() async {
        final inOptions = find
            .descendant(
              of: find.byType(PenModal),
              matching: find.byTooltip(Pen.currentPen.name),
            )
            .evaluate()
            .toSet();
        await tester.tap(
          find.byElementPredicate(
            (element) =>
                find
                    .byTooltip(Pen.currentPen.name)
                    .evaluate()
                    .contains(element) &&
                !inOptions.contains(element),
          ),
        );
        await tester.pumpAndSettle();
      }

      final before = pageOnScreen();
      // The pen's tab again opens its options.
      expect(find.byType(PenModal), findsNothing);
      await tapPenTab();
      expect(find.byType(PenModal), findsOneWidget);
      if (side == .up || side == .down) {
        expect(pageOnScreen().dx, moreOrLessEquals(before.dx, epsilon: 0.5));
      }
      expect(pageOnScreen().dy, moreOrLessEquals(before.dy, epsilon: 0.5));

      // And closing them.
      await tapPenTab();
      if (side == .up || side == .down) {
        expect(pageOnScreen().dx, moreOrLessEquals(before.dx, epsilon: 0.5));
      }
      expect(pageOnScreen().dy, moreOrLessEquals(before.dy, epsilon: 0.5));

      // A tapped tab's tooltip hides after a while.
      await tester.pump(const Duration(seconds: 10));
    });
  }
}

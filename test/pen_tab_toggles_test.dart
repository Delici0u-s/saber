import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/toolbar/pen_modal.dart';
import 'package:saber/components/toolbar/tool_mode_button.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/i18n/strings.g.dart';

/// The pen's tab: one toggle for the pencil (off is ink) and one for the
/// shape pen.
void main() {
  FlavorConfig.setup();

  late bool pencil, shapes;
  setUp(() {
    pencil = stows.lastPenTabIsPencil.value;
    shapes = stows.lastPenTabShapes.value;
  });
  tearDown(() {
    stows.lastPenTabIsPencil.value = pencil;
    stows.lastPenTabShapes.value = shapes;
  });

  testWidgets('pencil and shape pen toggles', (tester) async {
    stows.lastPenTabIsPencil.value = false;
    stows.lastPenTabShapes.value = false;
    Tool tool = Pen.currentPen;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              scrollDirection: .horizontal,
              child: PenModal(
                getTool: () => tool,
                setTool: (pen) => tool = pen,
              ),
            ),
          ),
        ),
      ),
    );
    bool selected(String tooltip) => tester
        .widget<ToolModeButton>(
          find.ancestor(
            of: find.byTooltip(tooltip),
            matching: find.byType(ToolModeButton),
          ),
        )
        .selected;
    Future<void> toggle(String tooltip) async {
      await tester.ensureVisible(find.byTooltip(tooltip));
      await tester.tap(find.byTooltip(tooltip));
      await tester.pumpAndSettle();
    }

    // One button each: no separate ink button.
    expect(find.byTooltip(t.editor.pens.pencil), findsOneWidget);
    expect(find.byTooltip(t.editor.pens.shapePen), findsOneWidget);
    expect(selected(t.editor.pens.pencil), isFalse);

    await toggle(t.editor.pens.pencil);
    expect(tool, isA<Pencil>());
    expect(stows.lastPenTabIsPencil.value, isTrue);
    expect(selected(t.editor.pens.pencil), isTrue);

    await toggle(t.editor.pens.pencil);
    expect(tool, isNot(isA<Pencil>()));
    expect(stows.lastPenTabIsPencil.value, isFalse);
    expect(selected(t.editor.pens.pencil), isFalse);

    await toggle(t.editor.pens.shapePen);
    expect(stows.lastPenTabShapes.value, isTrue);
    expect(selected(t.editor.pens.shapePen), isTrue);
    await toggle(t.editor.pens.shapePen);
    expect(stows.lastPenTabShapes.value, isFalse);
  });
}

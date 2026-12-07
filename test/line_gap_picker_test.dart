import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/number_field.dart';
import 'package:saber/components/toolbar/line_style_picker.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/line_style.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/i18n/strings.g.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlavorConfig.setup();

  setUp(() {
    stows.lastBallpointPenLineStyle.value = LineStyle.solid.name;
    stows.lastBallpointPenLineGap.value = LineStyle.defaultGap;
  });

  testWidgets('the gap shows for a style with gaps, and is kept', (
    tester,
  ) async {
    final pen = Pen.ballpointPen();
    var changes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: LineStylePicker(
              axis: .horizontal,
              pen: pen,
              onChanged: ({required done}) => changes++,
            ),
          ),
        ),
      ),
    );
    final gap = find.ancestor(
      of: find.text(t.editor.penOptions.gap),
      matching: find.byType(NumberStepper),
    );
    // Solid lines have no gaps.
    expect(gap, findsNothing);

    await tester.tap(find.byTooltip(t.editor.penOptions.lineStyles.dotted));
    await tester.pump();
    expect(gap, findsOneWidget);
    await tester.tap(
      find.descendant(of: gap, matching: find.byIcon(Icons.add)),
    );
    await tester.pump();
    expect(pen.lineGap, LineStyle.defaultGap + LineStyle.gapStep);
    // Kept for the pen's next strokes, and for next time.
    expect(Pen.ballpointPen().lineGap, pen.lineGap);
    expect(changes, 2);
  });
}

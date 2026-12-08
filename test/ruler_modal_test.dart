import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/ruler.dart';
import 'package:saber/components/toolbar/opacity_picker.dart';
import 'package:saber/components/toolbar/ruler_modal.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlavorConfig.setup();

  late Ruler ruler;
  var hidden = false;

  Future<void> pumpModal(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        // Scrolling along, as in the toolbar.
        body: SingleChildScrollView(
          scrollDirection: .horizontal,
          child: RulerModal(ruler: ruler, hide: () => hidden = true),
        ),
      ),
    ),
  );

  setUp(() {
    stows.lastRulerShape.value = RulerShape.ruler.name;
    stows.rulerMarkSpacingMm.value = 1;
    stows.rulerUnit.value = RulerUnit.mm.name;
    stows.rulerAngleUnit.value = AngleUnit.degrees.name;
    stows.rulerOpacity.value = stows.rulerOpacity.defaultValue;
    ruler = Ruler()..visible = true;
    hidden = false;
  });

  testWidgets('picks a shape', (tester) async {
    await pumpModal(tester);
    final shapes = t.editor.rulerOptions.shapes;
    for (final (tooltip, shape) in [
      (shapes.setSquare, RulerShape.setSquare),
      (shapes.trySquare, RulerShape.trySquare),
      (shapes.ruler, RulerShape.ruler),
    ]) {
      await tester.tap(find.byTooltip(tooltip));
      await tester.pump();
      expect(ruler.shape, shape);
      expect(stows.lastRulerShape.value, shape.name);
    }
  });

  testWidgets('picks a unit, custom with its own spacing', (tester) async {
    await pumpModal(tester);
    expect(find.byType(TextField), findsNothing);
    for (final (label, unit) in [
      (t.editor.rulerOptions.units.inch, RulerUnit.inch),
      (t.editor.rulerOptions.units.custom, RulerUnit.custom),
    ]) {
      await tester.tap(find.byType(DropdownButton<RulerUnit>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(ruler.unit, unit);
    }
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('sets how see-through it is, from 0 to 100%', (tester) async {
    await pumpModal(tester);
    final track = find.descendant(
      of: find.byType(OpacitySlider),
      matching: find.byType(CustomPaint),
    );
    await tester.ensureVisible(track.last);
    await tester.pumpAndSettle();
    // The track runs along the menu, however it's laid out.
    final rect = tester.getRect(track.last);
    final horizontal = rect.width >= rect.height;
    final start = horizontal ? rect.centerLeft : rect.topCenter;
    final end = horizontal ? rect.centerRight : rect.bottomCenter;
    await tester.tapAt(Offset.lerp(start, end, 0.001)!);
    await tester.pump();
    expect(ruler.opacity, 0);
    expect(find.text('0%'), findsOneWidget);
    await tester.tapAt(Offset.lerp(start, end, 0.999)!);
    await tester.pump();
    expect(ruler.opacity, closeTo(1, 1e-9));
    await tester.tapAt(rect.center);
    await tester.pump();
    expect(stows.rulerOpacity.value, closeTo(0.5, 1e-9));
  });

  testWidgets('picks an angle unit', (tester) async {
    await pumpModal(tester);
    await tester.tap(find.byType(DropdownButton<AngleUnit>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.editor.rulerOptions.angleUnits.radians).last);
    await tester.pumpAndSettle();
    expect(ruler.angleUnit, AngleUnit.radians);
  });

  testWidgets('sets the mark spacing, ignoring invalid input', (tester) async {
    ruler.unit = .custom;
    await pumpModal(tester);
    final field = find.byType(TextField);
    expect(find.text('1'), findsOneWidget);
    // Plus and minus step it.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(stows.rulerMarkSpacingMm.value, 1 + PatternLayout.mmStep);

    await tester.enterText(field, '2,5');
    expect(stows.rulerMarkSpacingMm.value, 2.5);
    // Below the smallest step: the smallest step.
    await tester.enterText(field, '0');
    expect(stows.rulerMarkSpacingMm.value, PatternLayout.mmStep);
    await tester.enterText(field, '2,5');
    await tester.enterText(field, '');
    expect(stows.rulerMarkSpacingMm.value, 2.5);
    await tester.enterText(field, '12.75');
    expect(stows.rulerMarkSpacingMm.value, 12.75);
  });

  testWidgets('hides the ruler', (tester) async {
    await pumpModal(tester);
    final hide = find.byTooltip(t.editor.rulerOptions.hide);
    await tester.ensureVisible(hide);
    await tester.pumpAndSettle();
    await tester.tap(hide);
    expect(hidden, isTrue);
  });
}

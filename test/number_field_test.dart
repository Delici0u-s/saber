import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/number_field.dart';

void main() {
  test('numbers shown without trailing zeros', () {
    expect(formatNumber(10, 0), '10');
    expect(formatNumber(10, 2), '10');
    expect(formatNumber(10.5, 2), '10.5');
    expect(formatNumber(0.9714, 4), '0.9714');
    expect(formatNumber(100, 1), '100');
  });

  test('a comma for a decimal point too', () {
    expect(parseNumber('2,5'), 2.5);
    expect(parseNumber(' 3 '), 3);
    expect(parseNumber('x'), isNull);
  });

  test('steps land on whole steps within the range', () {
    double? changed;
    NumberStepping stepping(double value) => NumberStepping(
      value: value,
      step: 0.5,
      min: 0,
      max: 2,
      onChanged: (value) => changed = value,
    );
    expect(stepping(1).stepped(1), 1.5);
    expect(stepping(1.3).stepped(-1), 1);
    expect(stepping(0).stepped(-1), 0);
    expect(stepping(1.9).stepped(3), 2);
    expect(changed, isNull);
  });

  test('fine steps for dragging, exactly', () {
    final stepping = NumberStepping(
      value: 1.3,
      step: 0.5,
      fineStep: 0.1,
      onChanged: (_) {},
    );
    expect(stepping.stepped(1), 1.5);
    expect(stepping.stepped(1, by: stepping.fineStep), 1.4);
    expect(stepping.stepped(-13, by: stepping.fineStep), 0);
  });

  testWidgets('drag to step, tap to type, − and +', (tester) async {
    var value = 5.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => NumberField(
              label: 'n',
              value: value,
              step: 1,
              min: 0,
              max: 20,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      ),
    );
    bool typing() => tester
        .state<EditableTextState>(find.byType(EditableText))
        .widget
        .focusNode
        .hasFocus;

    await tester.drag(
      find.byType(TextField),
      const Offset(NumberStepping.dragPerStep * 4.5, 0),
    );
    await tester.pumpAndSettle();
    expect(value, 9);
    expect(typing(), isFalse);

    await tester.tap(find.byIcon(Icons.remove));
    await tester.pumpAndSettle();
    expect(value, 8);
    expect(find.text('8'), findsOneWidget);

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(typing(), isTrue);
    await tester.enterText(find.byType(TextField), '12');
    expect(value, 12);
  });
}

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/number_field.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (value, suffix, textScale) in const [
    (0.0, 'mm', 1.0),
    (0.0, 'mm', 2.0),
    (1234.5, 'mm', 1.0),
    (0.5, '×', 1.0),
    (3.0, null, 1.0),
    (7.0, 'millimetres', 1.5),
  ]) {
    testWidgets('the whole value shows: $value ${suffix ?? ''} at '
        '×$textScale', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: Material(
              child: Center(
                child: NumberStepper(
                  label: 'Gap',
                  value: value,
                  step: 0.5,
                  min: 0,
                  decimals: 1,
                  suffix: suffix,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      final editable = tester.allRenderObjects
          .whereType<RenderEditable>()
          .single;
      // The value's text fits beside the suffix.
      expect(
        editable.size.width,
        greaterThanOrEqualTo(
          editable.getMaxIntrinsicWidth(double.infinity) - 1e-6,
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }
}

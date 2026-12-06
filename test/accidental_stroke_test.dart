import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/data/editor/editor_history.dart';
import 'package:saber/data/editor/page.dart';
import 'package:sbn/has_size.dart';

/// Putting a second finger down to zoom takes back the stroke the first
/// finger drew, but never a change from before that finger touched.
void main() {
  EditorHistoryItem stroke() => EditorHistoryItem(
    type: .draw,
    pageIndex: 0,
    strokes: [
      Stroke(
        color: Stroke.defaultColor,
        pressureEnabled: Stroke.defaultPressureEnabled,
        options: StrokeOptions(size: 5),
        pageIndex: 0,
        page: const HasSize(Size(100, 100)),
        toolId: .fountainPen,
      )..addPoint(const Offset(5, 5)),
    ],
    images: [],
  );

  test('the stroke drawn by the first finger is taken back', () {
    final history = EditorHistory()..recordChange(stroke());
    final before = history.lastChange;
    final accidental = stroke();
    history.recordChange(accidental);

    expect(history.removeAccidentalStroke(before: before), same(accidental));
    expect(history.lastChange, same(before));
  });

  for (final earlier in [
    ('a stroke', stroke),
    (
      'a new page',
      () => EditorHistoryItem(
        type: .insertPage,
        pageIndex: 1,
        strokes: [],
        images: [],
        page: EditorPage(),
      ),
    ),
  ]) {
    test('if the first finger drew nothing, ${earlier.$1} from before '
        'stays', () {
      final history = EditorHistory()..recordChange(earlier.$2());
      final before = history.lastChange;

      expect(history.removeAccidentalStroke(before: before), isNull);
      expect(history.lastChange, same(before));
    });
  }

  test('with an empty history, nothing happens', () {
    final history = EditorHistory();
    expect(history.removeAccidentalStroke(before: null), isNull);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/ruler.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';

/// Pinned, the ruler moves with the page (scrolling and zooming); unpinned,
/// it stays where it is on screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlavorConfig.setup();

  setUp(() => stows.lastRulerShape.value = RulerShape.ruler.name);

  testWidgets('pinned to the page, it scrolls and zooms with it', (
    tester,
  ) async {
    final ruler = Ruler()..visible = true;
    final view = TransformationController();
    addTearDown(view.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            Positioned.fill(
              child: RulerOverlay(
                ruler: ruler,
                zoom: view,
                view: () => view.value,
                pixelsPerMm: () => 4 * view.value.getMaxScaleOnAxis(),
              ),
            ),
          ],
        ),
      ),
    );
    final size = tester.getSize(find.byType(RulerOverlay));
    final start = ruler.centerIn(size);

    // Not pinned: scrolling leaves it where it is.
    view.value = Matrix4.translationValues(-50, -80, 0);
    await tester.pump();
    expect(ruler.centerIn(size), start);

    // Pinned: it moves with the page.
    ruler.pinned = true;
    expect(ruler.pinned, isTrue);
    expect(ruler.centerIn(size), start);
    view.value = Matrix4.translationValues(-50, -200, 0);
    await tester.pump();
    expect(ruler.centerIn(size), start + const Offset(0, -120));
    // Zoomed in twice about the page's top left: twice as far from there.
    final onPage = start - const Offset(-50, -80);
    view.value = Matrix4.diagonal3Values(2, 2, 1);
    await tester.pump();
    expect(ruler.centerIn(size), onPage * 2);

    // Moved by hand while pinned: it stays where it's put on the page.
    view.value = Matrix4.identity();
    await tester.pump();
    ruler.moveBy(const Offset(10, 0), size);
    view.value = Matrix4.translationValues(0, -30, 0);
    await tester.pump();
    expect(ruler.centerIn(size), onPage + const Offset(10, -30));

    // Pinned: no ring to turn it by.
    bool turnable() =>
        (tester.widget<CustomPaint>(find.byKey(ruler.overlayKey)).painter!
                    as dynamic)
                .turnable
            as bool;
    expect(turnable(), isFalse);

    // Dragged or turned by hand while pinned: nothing moves.
    final pinnedAt = ruler.centerIn(size);
    final angle = ruler.angle;
    await tester.dragFrom(pinnedAt, const Offset(60, 40));
    await tester.pump();
    expect(ruler.centerIn(size), pinnedAt);
    expect(ruler.angle, angle);

    // Unpinned: left where it is on screen, and stays there.
    ruler.pinned = false;
    expect(ruler.centerIn(size), onPage + const Offset(10, -30));
    view.value = Matrix4.identity();
    await tester.pump();
    expect(ruler.centerIn(size), onPage + const Offset(10, -30));

    await tester.pump();
    expect(turnable(), isTrue);

    // Unpinned, a drag moves it again.
    final before = ruler.centerIn(size);
    await tester.dragFrom(before, const Offset(60, 40));
    await tester.pump();
    expect(ruler.centerIn(size), isNot(before));
  });
}

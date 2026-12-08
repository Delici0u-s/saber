import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/hud/canvas_gesture_lock_btn.dart';
import 'package:saber/components/canvas/hud/canvas_hud.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

import 'utils/test_mock_channel_handlers.dart';

/// The position lock keeps the view in place: no scrolling, and pinching
/// only zooms, around where the pinch started, even if the fingers drift.
void main() {
  late TransformationController controller;
  setUp(() => controller = TransformationController());
  tearDown(() => controller.dispose());

  Future<void> pumpViewer(WidgetTester tester, {required bool locked}) =>
      tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: InteractiveCanvasViewer(
            transformationController: controller,
            panEnabled: !locked,
            followFocalPoint: !locked,
            minScale: 0.1,
            maxScale: 10,
            boundaryMargin: const .all(double.infinity),
            child: const SizedBox(width: 2000, height: 2000),
          ),
        ),
      );

  Offset toScene(Offset screen) => controller.toScene(screen);

  const spread = Offset(40, 0);
  const steps = 10;

  /// The fingers move one after the other, so the pinch starts up to one
  /// step off its middle.
  final tolerance = spread.dx / steps;

  /// Pinches apart around [start], then moves both fingers by [drift] while
  /// still pinching.
  Future<void> pinch(WidgetTester tester, Offset start, Offset drift) async {
    final a = await tester.startGesture(start - spread, pointer: 1);
    final b = await tester.startGesture(start + spread, pointer: 2);
    for (var i = 1; i <= steps; i++) {
      final grow = spread * (1 + i / steps);
      await a.moveTo(start - grow);
      await b.moveTo(start + grow);
      await tester.pump();
    }
    for (var i = 1; i <= steps; i++) {
      final grow = spread * (2 + i / steps);
      final move = drift * (i / steps);
      await a.moveTo(start - grow + move);
      await b.moveTo(start + grow + move);
      await tester.pump();
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
  }

  for (final size in const [Size(400, 800), Size(1600, 1000)]) {
    group('$size', () {
      testWidgets('locked: pinching zooms around where it started', (
        tester,
      ) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pumpViewer(tester, locked: true);

        final start = Offset(size.width / 2, size.height / 2);
        final before = toScene(start);
        await pinch(tester, start, Offset(size.width / 4, size.height / 4));

        expect(controller.value.getMaxScaleOnAxis(), greaterThan(1));
        final after = toScene(start);
        expect(after.dx, moreOrLessEquals(before.dx, epsilon: tolerance));
        expect(after.dy, moreOrLessEquals(before.dy, epsilon: tolerance));
      });

      testWidgets('unlocked: pinching follows the fingers', (tester) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pumpViewer(tester, locked: false);

        final start = Offset(size.width / 2, size.height / 2);
        final before = toScene(start);
        await pinch(tester, start, Offset(size.width / 4, size.height / 4));

        expect(
          (toScene(start) - before).distance,
          greaterThan(1),
          reason: 'the view moved with the fingers',
        );
      });

      testWidgets('locked: dragging and scrolling leave the view', (
        tester,
      ) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pumpViewer(tester, locked: true);
        final before = controller.value.clone();

        final center = Offset(size.width / 2, size.height / 2);
        await tester.dragFrom(center, Offset(0, -size.height / 3));
        await tester.pumpAndSettle();
        final mouse = TestPointer(1, PointerDeviceKind.mouse);
        await tester.sendEventToBinding(mouse.hover(center));
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, 300)));
        await tester.pumpAndSettle();

        expect(controller.value, before);
      });
    });
  }

  group('in the editor', () {
    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      setupMockPathProvider();
      setupMockPrinting();
      setupMockWindowManager();
      FlavorConfig.setup();
      await FileManager.init();
    });

    late bool zoomLock, positionLock;
    setUp(() {
      zoomLock = stows.lastZoomLock.value;
      positionLock = stows.lastPositionLock.value;
    });
    tearDown(() {
      stows.lastZoomLock.value = zoomLock;
      stows.lastPositionLock.value = positionLock;
    });

    double hudOpacity(WidgetTester tester) => tester
        .widget<AnimatedOpacity>(
          find
              .descendant(
                of: find.byType(CanvasHud),
                matching: find.byType(AnimatedOpacity),
              )
              .first,
        )
        .opacity;

    testWidgets('the pan button: tap pins or unpins, hold switches the '
        'direction', (tester) async {
      stows.lastPositionLock.value = false;
      final aligned = stows.lastAxisAlignedPanLock.value;
      addTearDown(() => stows.lastAxisAlignedPanLock.value = aligned);
      stows.lastAxisAlignedPanLock.value = false;
      await tester.pumpWidget(
        TranslationProvider(child: MaterialApp(home: Editor())),
      );
      final editor = tester.state<EditorState>(find.byType(Editor));
      addTearDown(editor.cancelAutosaveAndMarkSaved);
      await tester.pump();
      CanvasHud hud() => tester.widget<CanvasHud>(find.byType(CanvasHud));
      // The HUD shows once the view moves; its pan button holds a pin icon
      // when pinned, a pan icon otherwise.
      final button = find.descendant(
        of: find.byType(CanvasHud),
        matching: find.byType(CanvasGestureLockBtn),
      );
      Finder pan() => button.at(2);
      // (Moving the view shows the buttons.)
      final controller = controllerOf(
        tester,
        find.byType(InteractiveCanvasViewer),
      );
      controller.value = controller.value.clone()
        ..translateByDouble(1, 0, 0, 1);
      await tester.pump();

      await tester.tap(pan());
      await tester.pump();
      expect(hud().panMode, PanMode.locked);
      await tester.tap(pan());
      await tester.pump();
      expect(hud().panMode, PanMode.free);

      // Hold: horizontal or vertical only, and back.
      await tester.longPress(pan());
      await tester.pump();
      expect(hud().panMode, PanMode.aligned);
      // Pinned, it comes back to that direction when unpinned.
      await tester.tap(pan());
      await tester.pump();
      expect(hud().panMode, PanMode.locked);
      await tester.tap(pan());
      await tester.pump();
      expect(hud().panMode, PanMode.aligned);
      // Holding while pinned unpins, in the other direction.
      await tester.tap(pan());
      await tester.pump();
      await tester.longPress(pan());
      await tester.pump();
      expect(hud().panMode, PanMode.free);
      expect(stows.lastPositionLock.value, isFalse);
      await tester.pump(const Duration(seconds: 10));
    });

    for (final size in const [Size(400, 800), Size(1600, 1000)]) {
      testWidgets('with zoom and position locked, trying to move shows the '
          'buttons to unlock them ($size)', (tester) async {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        stows.lastZoomLock.value = true;
        stows.lastPositionLock.value = true;
        await tester.pumpWidget(
          TranslationProvider(child: MaterialApp(home: Editor())),
        );
        final editor = tester.state<EditorState>(find.byType(Editor));
        addTearDown(editor.cancelAutosaveAndMarkSaved);
        await tester.pump();
        final viewer = find.byType(InteractiveCanvasViewer);
        final before = controllerOf(tester, viewer).value.clone();
        expect(hudOpacity(tester), 0);

        final center = tester.getCenter(viewer);
        await pinch(tester, center, Offset(size.width / 4, 0));
        await tester.pump();

        expect(controllerOf(tester, viewer).value, before);
        expect(hudOpacity(tester), 1);
        await tester.pump(const Duration(seconds: 10));
      });
    }
  });
}

TransformationController controllerOf(WidgetTester tester, Finder viewer) =>
    tester.widget<InteractiveCanvasViewer>(viewer).transformationController!;

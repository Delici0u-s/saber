import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/selection_clipboard.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:sbn/has_size.dart';

import 'utils/test_mock_channel_handlers.dart';

/// The colour bar's eyedropper takes the colour of a stroke, a fill or a
/// picture's pixel, for the pen and the recent colours.
void main() {
  FlavorConfig.setup();

  const inkColor = Color(0xFF884422),
      fillColor = Color(0xFF2255AA),
      pictureColor = Color(0xFF336699);
  const picturePixels = Size(6, 4);

  /// A small PNG of [pictureColor].
  Future<Uint8List> pngBytes() async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
        .drawRect(Offset.zero & picturePixels, Paint()..color = pictureColor);
    final image = await recorder.endRecording().toImage(
      picturePixels.width.toInt(),
      picturePixels.height.toInt(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  Stroke stroke(List<Offset> points, {StrokeShape? shape}) {
    final stroke = Stroke(
      color: inkColor,
      pressureEnabled: false,
      options: StrokeOptions(size: 4),
      pageIndex: 0,
      page: const HasSize(EditorPage.defaultSize),
      toolId: .fountainPen,
    );
    if (shape != null) return stroke..setShape(shape);
    for (final point in points) {
      stroke.addPoint(point);
    }
    return stroke..markPolygonNeedsUpdating();
  }

  late List<String> recent;
  late Color penColor;
  setUp(() {
    recent = List.of(stows.recentColorsPositioned.value);
    penColor = Pen.currentPen.color;
  });
  tearDown(() {
    stows.recentColorsPositioned.value = recent;
    Pen.currentPen.color = penColor;
  });

  for (final fingerDrawing in [true, false])
    testWidgets('a stroke, a fill, a picture '
        '(finger drawing ${fingerDrawing ? 'on' : 'off'})', (tester) async {
      final fingerDrawingBefore = stows.editorFingerDrawing.value;
      stows.editorFingerDrawing.value = fingerDrawing;
      addTearDown(() => stows.editorFingerDrawing.value = fingerDrawingBefore);
      setupMockPathProvider();
      await tester.runAsync(
        () => FileManager.init(shouldWatchRootDirectory: false),
      );
      tester.view.physicalSize = const Size(1200, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        TranslationProvider(child: MaterialApp(home: Editor())),
      );
      final state = tester.state<EditorState>(find.byType(Editor));
      addTearDown(state.cancelAutosaveAndMarkSaved);
      await tester.pumpAndSettle();
      final page = state.coreInfo.pages.first;

      // A picture, pasted like any other.
      const pictureBox = Rect.fromLTWH(300, 300, 200, 150);
      final png = (await tester.runAsync(pngBytes))!;
      SelectionClipboard.current = await tester.runAsync<SelectionClipboard?>(
        () => SelectionClipboard.of(const [], [
          PngEditorImage(
            id: 0,
            extension: '.png',
            imageProvider: MemoryImage(png),
            pageIndex: 0,
            pageSize: EditorPage.defaultSize,
            onMoveImage: null,
            onDeleteImage: null,
            onMiscChange: null,
            onLoad: null,
            assetCache: AssetCache(),
            dstRect: pictureBox,
            naturalSize: picturePixels,
          ),
        ]),
      );
      addTearDown(() => SelectionClipboard.current = null);
      state.currentTool = Select.current;
      state.pasteSelection();
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
      await tester.pumpAndSettle();

      // A line, and a filled square with an outline of the same ink.
      const line = (Offset(100, 100), Offset(500, 100));
      const square = Rect.fromLTWH(200, 600, 200, 200);
      page.insertStroke(stroke([line.$1, line.$2]));
      page.insertStroke(
        stroke(
          const [],
          shape: PathShape.polygon([
            square.topLeft,
            square.topRight,
            square.bottomRight,
            square.bottomLeft,
          ]),
        )..fill = fillColor,
      );
      state.currentTool = Pen.currentPen;
      Pen.currentPen.color = Colors.black;
      tester.element(find.byType(Editor)).markNeedsBuild();
      await tester.pumpAndSettle();
      final strokesBefore = page.strokes.length;
      await tester.tap(find.byTooltip(t.editor.toolbar.toggleColors).first);
      await tester.pumpAndSettle();

      var tapTime = Duration.zero;
      final eyedropper = find.byTooltip(t.editor.colors.eyedropper);

      /// The colour the eyedropper's button shows.
      Color? shown() =>
          (tester
                      .widget<DecoratedBox>(
                        find
                            .descendant(
                              of: eyedropper,
                              matching: find.byType(DecoratedBox),
                            )
                            // Inside the option's ring.
                            .last,
                      )
                      .decoration
                  as BoxDecoration)
              .color;

      /// Lets the page be read (from what's drawn, which takes a moment)
      /// until [done].
      Future<void> settle(bool Function() done) async {
        for (var wait = 0; wait < 20 && !done(); wait++) {
          await tester.runAsync(
            () => Future.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
      }

      /// Presses the page at [onPage] with the eyedropper (after [via], if
      /// given, held there first), and lifts it: the pen's colour after.
      Future<Color> pick(Offset onPage, {Offset? via}) async {
        await tester.ensureVisible(eyedropper);
        await tester.tap(eyedropper);
        await tester.pumpAndSettle();
        // A second apart, as a person would: the test's pointer events all
        // happen at time zero otherwise, which makes a double tap
        // (switching to the eraser).
        tapTime += const Duration(seconds: 1);
        final pointer = TestPointer(1, .touch);
        Offset onScreen(Offset onPage) => page.renderBox!.localToGlobal(onPage);
        final before = Pen.currentPen.color;
        await tester.sendEventToBinding(
          pointer.down(onScreen(via ?? onPage), timeStamp: tapTime),
        );
        await tester.pump();
        if (via != null) {
          final previewing = shown();
          await settle(() => shown() != previewing);
          // Shown while held, not taken yet.
          expect(Pen.currentPen.color, before);
          for (var step = 1; step <= 5; step++) {
            tapTime += const Duration(milliseconds: 16);
            await tester.sendEventToBinding(
              pointer.move(
                onScreen(Offset.lerp(via, onPage, step / 5)!),
                timeStamp: tapTime,
              ),
            );
            await tester.pump();
          }
        }
        // Held where it's lifted: what it shows there.
        await settle(() => false);
        final previewed = shown();
        expect(Pen.currentPen.color, before);
        // Also in a circle above the pointer, so it isn't hidden by it.
        final loupe = find.byKey(const ValueKey('eyedropperLoupe'));
        expect(loupe, findsOneWidget);
        final pointerAt = onScreen(onPage);
        final circle = tester.getRect(loupe);
        expect(circle.contains(pointerAt), isFalse);
        expect(circle.center.dy, lessThan(pointerAt.dy));
        expect(
          (tester.widget<DecoratedBox>(loupe).decoration as BoxDecoration)
              .color,
          previewed,
        );
        await tester.sendEventToBinding(
          pointer.up(timeStamp: tapTime + const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        // Taken, and the button and circle gone again.
        expect(Pen.currentPen.color, previewed);
        expect(loupe, findsNothing);
        expect(shown(), isNot(previewed));
        return Pen.currentPen.color;
      }

      void expectPictureColor(Color color) {
        expect(color.r, closeTo(pictureColor.r, 0.02));
        expect(color.g, closeTo(pictureColor.g, 0.02));
        expect(color.b, closeTo(pictureColor.b, 0.02));
      }

      // Near the line, within a finger's reach.
      expect(
        await pick(Offset.lerp(line.$1, line.$2, 0.3)! + const Offset(0, 5)),
        inkColor,
      );
      expect(
        stows.recentColorsPositioned.value,
        contains(inkColor.toARGB32().toString()),
      );
      expect(await pick(square.center), fillColor);
      expect(await pick(square.topCenter), inkColor);
      final picture = page.images.single;
      expectPictureColor(await pick(picture.dstRect.center));
      // Held on the fill, moved onto the picture: the picture's.
      expectPictureColor(
        await pick(picture.dstRect.center, via: square.center),
      );

      // The paper: its colour (not inverted here).
      const paper = Offset(700, 1200);
      expect(
        await pick(paper),
        state.coreInfo.backgroundColor ?? InnerCanvas.defaultBackgroundColor,
      );

      // A background picture.
      page.images.remove(picture);
      page.backgroundImage = picture;
      tester.element(find.byType(Editor)).markNeedsBuild();
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
      await tester.pumpAndSettle();
      expectPictureColor(await pick(picture.dstRect.center));
      // Nothing was drawn.
      expect(page.strokes, hasLength(strokesBefore));

      await tester.pump(const Duration(minutes: 1));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });
}

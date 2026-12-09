import 'dart:async';
import 'dart:collection';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:keybinder/keybinder.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/hud/canvas_hud.dart';
import 'package:saber/components/canvas/interactive_canvas.dart';
import 'package:saber/components/canvas/ruler.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/extensions/change_notifier_extensions.dart';
import 'package:saber/data/extensions/matrix4_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/screen_density.dart';
import 'package:saber/data/tools/double_tap_to_erase.dart';
import 'package:saber/pages/editor/editor.dart';
import 'package:vector_math/vector_math_64.dart';

class CanvasGestureDetector extends StatefulWidget {
  new({
    super.key,
    required this.filePath,
    required this.isDrawGesture,
    this.onInteractionEnd,
    required this.onDrawStart,
    required this.onDrawUpdate,
    required this.onDrawEnd,
    required this.updatePointerData,
    required this.onHovering,
    required this.onHoveringEnd,
    this.onHoverAt,
    required this.onStylusButtonChanged,
    required this.undo,
    required this.redo,
    required this.pages,
    required this.initialPageIndex,
    required this.pageBuilder,
    required this.placeholderPageBuilder,
    required this.isTextEditing,
    required this.ruler,
    this.lockPosition = false,
    this.onTap,
    this.onDoubleTap,
    TransformationController? transformationController,
  }) : _transformationController =
           transformationController ?? TransformationController();

  final String filePath;

  final bool Function(ScaleStartDetails scaleDetails) isDrawGesture;
  final ValueChanged<ScaleEndDetails>? onInteractionEnd;
  final ValueChanged<ScaleStartDetails> onDrawStart;
  final ValueChanged<ScaleUpdateDetails> onDrawUpdate;
  final ValueChanged<ScaleEndDetails> onDrawEnd;

  /// Called when the pressure of the stylus changes.
  /// The [pressure] value is normalized into a range of 0 to 1.
  final void Function(PointerDeviceKind kind, double? pressure)
  updatePointerData;
  final VoidCallback onHovering;
  final VoidCallback onHoveringEnd;

  /// Where (in global coordinates) a pen or mouse hovers over the canvas,
  /// without touching it; null when it stops (touching, or leaving).
  final ValueChanged<Offset?>? onHoverAt;
  final ValueChanged<bool> onStylusButtonChanged;

  final VoidCallback undo;
  final VoidCallback redo;

  final List<EditorPage> pages;
  final int? initialPageIndex;
  final Widget Function(BuildContext context, int pageIndex) pageBuilder;
  final Widget Function(BuildContext context, int pageIndex)
  placeholderPageBuilder;

  final bool Function() isTextEditing;

  /// Shown over the canvas when visible.
  final Ruler ruler;

  /// Whether the canvas can't be scrolled or zoomed (e.g. a note side by
  /// side, kept still for reference).
  final bool lockPosition;

  /// Called when the canvas is tapped (a pointer put down and lifted
  /// without moving), with the kind of pointer and where (globally).
  final void Function(PointerDeviceKind kind, Offset position)? onTap;

  /// Called when the canvas is tapped twice quickly at the same spot, with
  /// the kind of pointer (e.g. a finger or a pen), where (globally) and when
  /// the first tap started (as pointer event time stamps).
  final void Function(PointerDeviceKind kind, Offset position, Duration since)?
  onDoubleTap;

  late final TransformationController _transformationController;

  @override
  State<CanvasGestureDetector> createState() => CanvasGestureDetectorState();

  /// The pressure of [event] from 0 to 1, or null if it isn't a stylus or
  /// reports no pressure.
  static double? pressureOf(PointerEvent event) {
    final isStylus =
        event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
    // Detected as stylus, but no pressure values
    if (!isStylus || event.pressureMin == event.pressureMax) return null;
    return _inverseLerp(
      event.pressure,
      min: event.pressureMin,
      max: event.pressureMax,
    );
  }

  static const kMinScale = 0.3;
  static const kMaxScale = 10.0;

  /// The zoom level at which a default-sized page, laid out in a container
  /// [containerWidth] wide, is shown [widthMm] wide.
  static double realSizeScaleFor({
    required double containerWidth,
    required double logicalPixelsPerMm,
    required double widthMm,
  }) {
    // At 1.0x, pages are as wide as the container but at most their own width.
    final laidOutWidth = min(EditorPage.defaultWidth, containerWidth);
    return widthMm * logicalPixelsPerMm / laidOutWidth;
  }

  /// The zoom level that shows pages as big as [scale] did when the
  /// container was [oldWidth] wide, now that it's [newWidth] wide (pages are
  /// laid out to the container's width, see [realSizeScaleFor]).
  static double scaleKeepingSize({
    required double scale,
    required double oldWidth,
    required double newWidth,
  }) =>
      scale *
      min(EditorPage.defaultWidth, oldWidth) /
      min(EditorPage.defaultWidth, newWidth);

  /// How much every page is scaled at 1×: by the same, so pages of any size
  /// or orientation show their contents (ink, patterns, real size) alike,
  /// with a default-width page as wide as [containerWidth] (and never
  /// enlarged). Wider pages (e.g. landscape) are wider than the container.
  static double pageScaleIn(double containerWidth) =>
      min(1.0, containerWidth / EditorPage.defaultWidth);

  /// How big [pageSize] is laid out at 1× in a container [containerWidth]
  /// wide, see [pageScaleIn].
  static Size laidOutSize(Size pageSize, double containerWidth) =>
      pageSize * pageScaleIn(containerWidth);

  /// How wide the pages' column is: the container, or the widest page if
  /// it's wider (see [laidOutSize]).
  static double columnWidth(List<EditorPage> pages, double containerWidth) =>
      pages
          .map((page) => laidOutSize(page.size, containerWidth).width)
          .fold(containerWidth, max);

  static double getTopOfPage({
    required int pageIndex,
    required List<EditorPage> pages,
    required double screenWidth,
  }) {
    if (pageIndex <= 0) return 0;

    double top = 0;

    for (int i = 0; i < pageIndex && i < pages.length; i++) {
      top += Editor.gapBetweenPages;
      top += laidOutSize(pages[i].size, screenWidth).height;
    }

    return top;
  }

  /// How tall the pages are laid out (see [_PagesBuilder]) in a container
  /// [containerWidth] wide, with the gaps around and between them.
  static double heightOfPages({
    required List<EditorPage> pages,
    required double containerWidth,
  }) {
    // Two gaps above the first page and one below each page, plus one.
    var height = Editor.gapBetweenPages * 3;
    for (final page in pages) {
      height += laidOutSize(page.size, containerWidth).height;
      height += Editor.gapBetweenPages;
    }
    return height;
  }

  /// How far past the edges of the pages the view may go, as a fraction of
  /// the view: enough to bring any edge to the middle of the screen. Above
  /// and below the pages at any zoom; to the sides only when zoomed in (see
  /// [sidewaysOverscrollAt]).
  static const overscrollFraction = 0.5;

  /// How many times as wide as the view the widest page is from which the
  /// view may go [overscrollFraction] past the sides of the pages.
  static const overscrollFullAt = 1.5;

  /// How far past the sides of the pages the view may go when the widest
  /// page is [widthInViews] times as wide as the view: [overscrollFraction],
  /// growing from none while it just fits (e.g. a portrait page at 1×), so
  /// scrolling down a note doesn't drift sideways. By how much the page is
  /// wider than the view, not the zoom: a landscape page is already wider
  /// at 1×.
  static double sidewaysOverscrollAt(double widthInViews) =>
      overscrollFraction *
      ((widthInViews - 1) / (overscrollFullAt - 1)).clamp(0.0, 1.0);

  static void scrollToPage({
    required int pageIndex,
    required List<EditorPage> pages,
    required double screenWidth,
    required TransformationController transformationController,
  }) {
    final topOfPage = -CanvasGestureDetector.getTopOfPage(
      pageIndex: pageIndex,
      pages: pages,
      screenWidth: screenWidth,
    );
    transformationController.value = Matrix4.translationValues(
      0,
      // Slight upwards offset so that the page is not flush with the top of the screen
      topOfPage + 50,
      0,
    );
  }

  static int getPageIndex({
    required double scrollY,
    required List<EditorPage> pages,
    required double screenWidth,
  }) {
    if (scrollY <= 0) return 0;

    double top = 0;

    for (int i = 0; i < pages.length; i++) {
      top += Editor.gapBetweenPages;
      top += laidOutSize(pages[i].size, screenWidth).height;

      if (top > scrollY) return i;
    }

    return pages.length - 1;
  }
}

class CanvasGestureDetectorState extends State<CanvasGestureDetector> {
  late var containerBounds = const BoxConstraints();

  /// If zooming is locked, this is the zoom level.
  /// Otherwise, this is null.
  late double? zoomLockedValue = stows.lastZoomLock.value
      ? widget._transformationController.value.approxScale
      : null;

  /// Whether single-finger panning is locked.
  /// Two-finger panning is always enabled.
  late bool singleFingerPanLock = stows.lastSingleFingerPanLock.value;

  /// Whether panning is locked to being horizontal or vertical.
  /// Otherwise, panning can be done in any (i.e. diagonal) direction.
  late bool axisAlignedPanLock = stows.lastAxisAlignedPanLock.value;

  /// Whether the view is kept in place: no panning or scrolling, and
  /// zooming stays around where it started (see
  /// [InteractiveCanvasViewer.followFocalPoint]). Zoom has its own lock.
  late bool positionLock = stows.lastPositionLock.value;

  PanMode get panMode => positionLock
      ? .locked
      : axisAlignedPanLock
      ? .aligned
      : .free;

  /// Notifies when the user tries to move the view, so the HUD shows even
  /// when the locks keep the view from moving.
  final _hudWake = ValueNotifier(0);
  void _wakeHud() => _hudWake.value++;

  void zoomIn() => widget._transformationController.value =
      setZoom(
        scaleDelta: 0.1,
        transformation: widget._transformationController.value,
        containerBounds: containerBounds,
      ) ??
      widget._transformationController.value;
  void zoomOut() => widget._transformationController.value =
      setZoom(
        scaleDelta: -0.1,
        transformation: widget._transformationController.value,
        containerBounds: containerBounds,
      ) ??
      widget._transformationController.value;
  @visibleForTesting
  static Matrix4? setZoom({
    required double scaleDelta,
    required Matrix4 transformation,
    required BoxConstraints containerBounds,
  }) {
    final oldScale = transformation.approxScale;
    final newScale = oldScale + scaleDelta;

    if (newScale < CanvasGestureDetector.kMinScale) return null;
    if (newScale > CanvasGestureDetector.kMaxScale) return null;

    final center = Vector3(
      containerBounds.maxWidth / 2,
      containerBounds.maxHeight / 2,
      0,
    );
    final translation =
        (transformation.getTranslation() - center) * (newScale / oldScale) +
        center;

    return Matrix4.translation(translation)
      ..scaleByDouble(newScale, newScale, newScale, 1);
  }

  final Map<AxisDirection, Timer> _arrowKeyPanTimers = {};
  void arrowKeyPan(AxisDirection direction, bool pressed) {
    _arrowKeyPanTimers.remove(direction)?.cancel();
    if (!pressed) return;

    // arrow keys are used to navigate around text
    if (widget.isTextEditing()) return;

    _arrowKeyPanNow(direction);

    // Wait for 200ms, then pan every 100ms
    const ms100 = Duration(milliseconds: 100);
    const ms200 = Duration(milliseconds: 200);
    _arrowKeyPanTimers[direction] = Timer(ms200, () {
      _arrowKeyPanTimers[direction] = Timer.periodic(ms100, (_) {
        _arrowKeyPanNow(direction);
      });
    });
  }

  void _arrowKeyPanNow(AxisDirection direction) {
    final transformation = widget._transformationController.value;
    const panAmount = 50.0;

    transformation.leftTranslateByDouble(
      switch (direction) {
        .left => panAmount,
        .right => -panAmount,
        .up => 0.0,
        .down => 0.0,
      },
      switch (direction) {
        .left => 0.0,
        .right => 0.0,
        .up => panAmount,
        .down => -panAmount,
      },
      0,
      1,
    );
    widget._transformationController.notifyListenersPlease();
  }

  var _setupKeybindings = false;
  late Keybinding _ctrlPlus, _ctrlEquals, _ctrlMinus;
  late Keybinding _leftKey, _rightKey, _upKey, _downKey;
  void _assignKeybindings() {
    _ctrlPlus = Keybinding([
      KeyCode.ctrl,
      KeyCode.from(LogicalKeyboardKey.add),
    ], inclusive: true);
    _ctrlEquals = Keybinding([
      KeyCode.ctrl,
      KeyCode.from(LogicalKeyboardKey.equal),
    ], inclusive: true);
    _ctrlMinus = Keybinding([
      KeyCode.ctrl,
      KeyCode.from(LogicalKeyboardKey.minus),
    ], inclusive: true);
    Keybinder.bind(_ctrlPlus, zoomIn);
    Keybinder.bind(_ctrlEquals, zoomIn);
    Keybinder.bind(_ctrlMinus, zoomOut);

    _leftKey = Keybinding([
      KeyCode.from(LogicalKeyboardKey.arrowLeft),
    ], inclusive: true);
    _rightKey = Keybinding([
      KeyCode.from(LogicalKeyboardKey.arrowRight),
    ], inclusive: true);
    _upKey = Keybinding([
      KeyCode.from(LogicalKeyboardKey.arrowUp),
    ], inclusive: true);
    _downKey = Keybinding([
      KeyCode.from(LogicalKeyboardKey.arrowDown),
    ], inclusive: true);
    Keybinder.bind(_leftKey, (bool pressed) => arrowKeyPan(.left, pressed));
    Keybinder.bind(_rightKey, (bool pressed) => arrowKeyPan(.right, pressed));
    Keybinder.bind(_upKey, (bool pressed) => arrowKeyPan(.up, pressed));
    Keybinder.bind(_downKey, (bool pressed) => arrowKeyPan(.down, pressed));

    _setupKeybindings = true;
  }

  void _removeKeybindings() {
    if (!_setupKeybindings) return;
    _setupKeybindings = false;

    Keybinder.remove(_ctrlPlus);
    Keybinder.remove(_ctrlEquals);
    Keybinder.remove(_ctrlMinus);

    Keybinder.remove(_leftKey);
    Keybinder.remove(_rightKey);
    Keybinder.remove(_upKey);
    Keybinder.remove(_downKey);
    _arrowKeyPanTimers.forEach((_, timer) => timer.cancel());
  }

  @override
  void initState() {
    setInitialTransform();
    widget._transformationController.addListener(onTransformChanged);
    _assignKeybindings();
    super.initState();
  }

  /// When the widget is created, we still have an empty coreInfo.
  /// Wait for note to be loaded before setting the initial transform.
  @override
  void didUpdateWidget(CanvasGestureDetector oldWidget) {
    if (oldWidget.initialPageIndex != widget.initialPageIndex ||
        oldWidget.filePath != widget.filePath) {
      setInitialTransform();
    }
    super.didUpdateWidget(oldWidget);
  }

  /// Sets the initial transform so that we're scrolled to the correct page.
  /// Has no effect if note hasn't yet loaded or if the user has already scrolled.
  void setInitialTransform() {
    // wait for note to be loaded
    if (widget.filePath.isEmpty) return;

    // don't override user's scroll
    if (!widget._transformationController.value.isIdentity()) return;

    final transformCacheItem = CanvasTransformCache.get(widget.filePath);

    if (transformCacheItem != null) {
      // if we're opening the same note, restore the last transform
      widget._transformationController.value = transformCacheItem.transform;
      if (zoomLockedValue != null) {
        zoomLockedValue = transformCacheItem.transform.approxScale;
      }
    } else if (widget.initialPageIndex != null) {
      // if we're opening a different note, scroll to the last recorded page
      CanvasGestureDetector.scrollToPage(
        pageIndex: widget.initialPageIndex!,
        pages: widget.pages,
        screenWidth: MediaQuery.sizeOf(context).width,
        transformationController: widget._transformationController,
      );
    }
  }

  Timer? _snapZoomTimer;

  /// Corrects the transform if it's out of bounds: while they fit across,
  /// the pages are centred; otherwise they may go past the sides of the view
  /// by [CanvasGestureDetector.sidewaysOverscrollAt] of it. Above and below
  /// the pages, by [CanvasGestureDetector.overscrollFraction] of it.
  void onTransformChanged() {
    final scale = widget._transformationController.value.approxScale;
    final translation = widget._transformationController.value.getTranslation();

    // snap to 1.0x zoom
    _snapZoomTimer?.cancel();
    final diffFrom1 = (scale - 1).abs();
    if (diffFrom1 < 0.05 && diffFrom1 > _scaleEpsilon && !isAtRealSize)
      _snapZoomTimer = Timer(const Duration(milliseconds: 200), resetZoom);

    final view = containerBounds.biggest;
    if (!view.isFinite) return;

    /// [value] within the range between [a] and [b] (either way round).
    double clampBetween(double value, double a, double b) =>
        value.clamp(min(a, b), max(a, b));

    // The widest page, centred in the pages' column (see
    // [CanvasGestureDetector.columnWidth]).
    final pageWidth =
        widget.pages
            .map(
              (page) => CanvasGestureDetector.laidOutSize(
                page.size,
                view.width,
              ).width,
            )
            .fold(0.0, max) *
        scale;
    final column =
        CanvasGestureDetector.columnWidth(widget.pages, view.width) * scale;
    final pageInColumn = (column - pageWidth) / 2;
    final roomX =
        view.width *
        CanvasGestureDetector.sidewaysOverscrollAt(pageWidth / view.width);
    final roomY = view.height * CanvasGestureDetector.overscrollFraction;
    final x = pageWidth <= view.width
        // centred across while the pages fit (e.g. zoomed out)
        ? (view.width - column) / 2
        // their left edge no further right than [roomX] into the view, their
        // right edge no further left than [roomX] from its right
        : clampBetween(
                translation.x + pageInColumn,
                roomX,
                view.width - roomX - pageWidth,
              ) -
              pageInColumn;
    // The first page's top and the last one's bottom, under the gaps
    // around them (see [_PagesBuilder]).
    final gaps = 2 * Editor.gapBetweenPages * scale;
    final pagesHeight =
        CanvasGestureDetector.heightOfPages(
              pages: widget.pages,
              containerWidth: view.width,
            ) *
            scale -
        2 * gaps;
    // The top no lower than [roomY] down the view, the bottom no higher
    // than [roomY] up from its bottom (for short notes: anywhere in it).
    final y =
        clampBetween(
          translation.y + gaps,
          roomY,
          view.height - roomY - pagesHeight,
        ) -
        gaps;

    final adjustmentX = x - translation.x;
    final adjustmentY = y - translation.y;
    if (adjustmentX.abs() > 0.1 || adjustmentY.abs() > 0.1) {
      widget._transformationController.value.leftTranslateByDouble(
        adjustmentX,
        adjustmentY,
        0,
        1,
      );
    }
  }

  /// The zoom level at which a default-sized page is shown at its physical
  /// size ([Stows.realSizeWidthMm]) on this screen.
  double get realSizeScale => CanvasGestureDetector.realSizeScaleFor(
    containerWidth: containerBounds.maxWidth,
    logicalPixelsPerMm: ScreenDensity.logicalPixelsPerMm,
    widthMm: stows.realSizeWidthMm.value,
  );

  /// Whether the zoom level is (close to) [realSizeScale].
  bool get isAtRealSize =>
      (widget._transformationController.value.approxScale - realSizeScale)
          .abs() <
      _scaleEpsilon;

  /// Zooms so that pages are shown at their physical size, see [realSizeScale].
  Future<void> zoomToRealSize() async {
    // The window may have moved to another monitor.
    await ScreenDensity.refresh();
    if (!mounted) return;
    final transformation = widget._transformationController.value;
    widget._transformationController.value =
        setZoom(
          scaleDelta: realSizeScale - transformation.approxScale,
          transformation: transformation,
          containerBounds: containerBounds,
        ) ??
        transformation;
  }

  /// With zoom locked, keeps pages as big on screen when the container goes
  /// from [oldWidth] to [newWidth] wide (e.g. split screen), so a locked
  /// real size stays real (see [CanvasGestureDetector.scaleKeepingSize]).
  void _keepLockedZoom(double oldWidth, double newWidth) {
    final locked = zoomLockedValue;
    if (locked == null || oldWidth == newWidth) return;
    if (!oldWidth.isFinite || oldWidth <= 0 || !newWidth.isFinite) return;
    final scale = CanvasGestureDetector.scaleKeepingSize(
      scale: locked,
      oldWidth: oldWidth,
      newWidth: newWidth,
    );
    if (scale < CanvasGestureDetector.kMinScale ||
        scale > CanvasGestureDetector.kMaxScale) {
      return;
    }
    zoomLockedValue = scale;
    // Not while building: the viewer listens to the controller.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final transformation = widget._transformationController.value;
      widget._transformationController.value =
          setZoom(
            scaleDelta: scale - transformation.approxScale,
            transformation: transformation,
            containerBounds: containerBounds,
          ) ??
          transformation;
      setState(() {});
    });
  }

  /// Leeway for floating point error when comparing zoom levels.
  static const _scaleEpsilon = 0.001;

  /// Resets the zoom level to 1.0x
  void resetZoom() {
    final transformation = widget._transformationController.value;
    final scale = transformation.approxScale;
    if (scale == 1) return;

    widget._transformationController.value =
        setZoom(
          scaleDelta: 1 - scale,
          transformation: transformation,
          containerBounds: containerBounds,
        ) ??
        transformation;
  }

  /// The pointer down that may become a tap, and the last tap: to recognise
  /// double taps (see [CanvasGestureDetector.onDoubleTap]).
  ({int pointer, Offset position, Duration time})? _tapDown;
  ({Offset position, Duration downTime, Duration time, PointerDeviceKind kind})?
  _lastTap;

  /// Where (globally) the last pointer went down: a gesture only starts
  /// once it has moved a little, but what it's for (e.g. a selection's
  /// handle) is where it was pressed.
  Offset? get pressPosition => _pressPosition;
  Offset? _pressPosition;

  void _trackTap(PointerEvent event) {
    if (event is PointerDownEvent) _pressPosition = event.position;
    switch (event) {
      case PointerDownEvent():
        // A second finger (e.g. pinching) isn't a tap.
        if (_tapDown != null) {
          _tapDown = null;
          _lastTap = null;
          return;
        }
        _tapDown = (
          pointer: event.pointer,
          position: event.position,
          time: event.timeStamp,
        );
      case PointerMoveEvent():
        final down = _tapDown;
        if (down?.pointer == event.pointer &&
            (event.position - down!.position).distance > kTouchSlop) {
          _tapDown = null;
        }
      case PointerUpEvent():
        final down = _tapDown;
        _tapDown = null;
        if (down == null ||
            down.pointer != event.pointer ||
            event.timeStamp - down.time > kLongPressTimeout) {
          return;
        }
        widget.onTap?.call(event.kind, event.position);
        final last = _lastTap;
        if (last != null &&
            last.kind == event.kind &&
            event.timeStamp - last.time <= kDoubleTapTimeout &&
            (event.position - last.position).distance <=
                DoubleTapToErase.slop(event.kind)) {
          _lastTap = null;
          widget.onDoubleTap?.call(event.kind, event.position, last.downTime);
        } else {
          _lastTap = (
            position: event.position,
            downTime: down.time,
            time: event.timeStamp,
            kind: event.kind,
          );
        }
      case PointerCancelEvent():
        _tapDown = null;
      default:
    }
  }

  void _listenerPointerEvent(PointerEvent event) {
    _trackTap(event);
    final isStylus =
        event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
    if (isStylus && event is PointerDownEvent) {
      _detectStylusButton(event);
    }

    widget.updatePointerData(
      event.kind,
      CanvasGestureDetector.pressureOf(event),
    );

    if (isStylus &&
        stows.autoDisableFingerDrawingWhenStylusDetected.value &&
        // Don't change if the user has a fixed value for finger drawing
        !stows.hideFingerDrawingToggle.value) {
      stows.editorFingerDrawing.value = false;
    }
  }

  var stylusButtonWasPressed = false;

  void _listenerPointerHoverEvent(PointerEvent event) {
    if (event.kind == .mouse ||
        event.kind == .stylus ||
        event.kind == .invertedStylus) {
      widget.onHoverAt?.call(event.synthesized ? null : event.position);
    }
    if (event.kind != .stylus && event.kind != .invertedStylus) return;

    // Apparently flutter synthesizes a hover event on pointer down,
    // so these are used to detect when hovering ends
    if (event.synthesized) {
      widget.onHoveringEnd();
    } else {
      widget.onHovering();
    }

    _detectStylusButton(event);
  }

  void _detectStylusButton(PointerEvent event) {
    final pressed =
        event.buttons == kSecondaryButton || event.kind == .invertedStylus;
    if (stylusButtonWasPressed != pressed) {
      stylusButtonWasPressed = pressed;
      widget.onStylusButtonChanged(pressed);
    }
  }

  void _listenerPointerUpEvent(PointerEvent event) {
    _trackTap(event);
    widget.updatePointerData(event.kind, null);
    if (stylusButtonWasPressed) {
      stylusButtonWasPressed = false;
      widget.onStylusButtonChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        MouseRegion(
          opaque: false,
          // A pen or mouse that leaves the canvas stops hovering over it.
          onExit: (_) => widget.onHoverAt?.call(null),
          child: Listener(
            onPointerDown: _listenerPointerEvent,
            onPointerMove: _listenerPointerEvent,
            onPointerUp: _listenerPointerUpEvent,
            onPointerCancel: _trackTap,
            onPointerHover: _listenerPointerHoverEvent,
            onPointerSignal: (_) => _wakeHud(),
            child: GestureDetector(
              child: LayoutBuilder(
                builder:
                    (BuildContext context, BoxConstraints containerBounds) {
                      _keepLockedZoom(
                        this.containerBounds.maxWidth,
                        containerBounds.maxWidth,
                      );
                      this.containerBounds = containerBounds;

                      final lockedScale = widget.lockPosition
                          ? widget._transformationController.value.approxScale
                          : zoomLockedValue;
                      return InteractiveCanvasViewer.builder(
                        minScale:
                            lockedScale ?? CanvasGestureDetector.kMinScale,
                        maxScale:
                            lockedScale ?? CanvasGestureDetector.kMaxScale,
                        panEnabled:
                            !singleFingerPanLock &&
                            !positionLock &&
                            !widget.lockPosition,
                        followFocalPoint: !positionLock,
                        panAxis: axisAlignedPanLock
                            ? PanAxis.aligned
                            : PanAxis.free,

                        // Smoother scrolling fling gesture than the default
                        interactionEndFrictionCoefficient: 0.1,

                        // Kept within bounds by [onTransformChanged].
                        boundaryMargin: const .all(double.infinity),

                        transformationController:
                            widget._transformationController,

                        isDrawGesture: (details) {
                          final draws = widget.isDrawGesture(details);
                          if (!draws) _wakeHud();
                          return draws;
                        },
                        onInteractionEnd: widget.onInteractionEnd,
                        onDrawStart: widget.onDrawStart,
                        onDrawUpdate: widget.onDrawUpdate,
                        onDrawEnd: widget.onDrawEnd,

                        builder: (BuildContext context, Quad viewport) {
                          return _PagesBuilder(
                            pages: widget.pages,
                            pageBuilder: widget.pageBuilder,
                            placeholderPageBuilder:
                                widget.placeholderPageBuilder,
                            boundingBox: _axisAlignedBoundingBox(viewport),
                            containerWidth: containerBounds.maxWidth,
                          );
                        },
                      );
                    },
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: RulerOverlay(
            ruler: widget.ruler,
            zoom: widget._transformationController,
            view: () => widget._transformationController.value,
            pixelsPerMm: () =>
                ScreenDensity.logicalPixelsPerMm *
                widget._transformationController.value.approxScale /
                realSizeScale,
          ),
        ),
        Positioned.fill(
          child: CanvasHud(
            transformationController: widget._transformationController,
            zoomLock: zoomLockedValue != null,
            setZoomLock: (bool zoomLock) => setState(() {
              zoomLockedValue = zoomLock
                  ? widget._transformationController.value.approxScale
                  : null;
              stows.lastZoomLock.value = zoomLock;
            }),
            resetZoom: zoomLockedValue != null ? null : resetZoom,
            zoomToRealSize: zoomLockedValue != null ? null : zoomToRealSize,
            isAtRealSize: () => isAtRealSize,
            singleFingerPanLock: singleFingerPanLock,
            setSingleFingerPanLock: (bool singleFingerPanLock) => setState(() {
              this.singleFingerPanLock = singleFingerPanLock;
              stows.lastSingleFingerPanLock.value = singleFingerPanLock;
            }),
            panMode: panMode,
            axisAligned: axisAlignedPanLock,
            setPositionLock: (lock) => setState(() {
              positionLock = lock;
              stows.lastPositionLock.value = lock;
            }),
            setAxisAligned: (aligned) => setState(() {
              axisAlignedPanLock = aligned;
              stows.lastAxisAlignedPanLock.value = aligned;
            }),
            wake: _hudWake,
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    CanvasTransformCache.add(
      widget.filePath,
      widget._transformationController.value,
    );
    widget._transformationController.removeListener(onTransformChanged);
    widget._transformationController.dispose();
    _hudWake.dispose();
    _removeKeybindings();
    super.dispose();
  }

  /// Returns the axis aligned bounding box for the given Quad,
  /// which might not be axis aligned.
  /// From https://api.flutter.dev/flutter/widgets/InteractiveViewer/builder.html
  static Rect _axisAlignedBoundingBox(Quad quad) {
    final List<Vector3> points = [
      quad.point0,
      quad.point1,
      quad.point2,
      quad.point3,
    ];

    final left = points.map((point) => point.x).reduce(min);
    final right = points.map((point) => point.x).reduce(max);
    final top = points.map((point) => point.y).reduce(min);
    final bottom = points.map((point) => point.y).reduce(max);

    return .fromLTRB(left, top, right, bottom);
  }
}

class _PagesBuilder extends StatelessWidget {
  const new({
    required this.pages,
    required this.pageBuilder,
    required this.placeholderPageBuilder,
    required this.boundingBox,
    required this.containerWidth,
  });

  final List<EditorPage> pages;
  final Widget Function(BuildContext context, int pageIndex) pageBuilder;
  final Widget Function(BuildContext context, int pageIndex)
  placeholderPageBuilder;
  final Rect boundingBox;
  final double containerWidth;

  @override
  Widget build(BuildContext context) {
    final List<Widget> children = [
      const SizedBox.square(dimension: Editor.gapBetweenPages),
      const SizedBox.square(dimension: Editor.gapBetweenPages),
    ];

    double topOfPage = Editor.gapBetweenPages * 2;
    for (int pageIndex = 0; pageIndex < pages.length; pageIndex++) {
      final page = pages[pageIndex];
      final size = CanvasGestureDetector.laidOutSize(page.size, containerWidth);
      final bottomOfPage = topOfPage + size.height;

      final isFocused = page.quill.focusNode.hasFocus;
      final isInViewport =
          boundingBox.bottom >= topOfPage && boundingBox.top <= bottomOfPage;
      final shouldRender = isFocused || isInViewport;

      page.isRendered = shouldRender;
      children.add(
        SizedBox.fromSize(
          size: size,
          child: shouldRender
              ? pageBuilder(context, pageIndex)
              : placeholderPageBuilder(context, pageIndex),
        ),
      );

      children.add(const SizedBox.square(dimension: Editor.gapBetweenPages));

      topOfPage = bottomOfPage + Editor.gapBetweenPages;
    }

    children.add(const SizedBox.square(dimension: Editor.gapBetweenPages));
    // As wide as the widest page, so all of it can be drawn on.
    return SizedBox(
      width: CanvasGestureDetector.columnWidth(pages, containerWidth),
      child: Column(children: children),
    );
  }
}

@visibleForTesting
class CanvasTransformCache {
  static const _maxCacheSize = 5;
  static final _cache = LinkedList<CanvasTransformCacheItem>();

  new _();

  static void add(String filePath, Matrix4 transform) {
    for (final entry in _cache) {
      if (entry.filePath != filePath) continue;
      entry.unlink();
      break;
    }
    _cache.add(CanvasTransformCacheItem(filePath, transform));

    if (_cache.length > _maxCacheSize) {
      _cache.first.unlink();
    }
  }

  static CanvasTransformCacheItem? get(String filePath) {
    try {
      return _cache.firstWhere((item) => item.filePath == filePath);
    } on StateError {
      return null;
    }
  }

  @visibleForTesting
  static void clear() {
    _cache.clear();
  }
}

@visibleForTesting
base class CanvasTransformCacheItem
    extends LinkedListEntry<CanvasTransformCacheItem> {
  final String filePath;
  final Matrix4 transform;

  new(this.filePath, this.transform);
}

double _inverseLerp(num value, {required num min, required num max}) {
  assert(max >= min, 'Max ($max) must be >= min ($min)');
  assert(
    value >= min && value <= max,
    'Value ($value) must be between $min and $max',
  );
  return (value - min) / (max - min);
}

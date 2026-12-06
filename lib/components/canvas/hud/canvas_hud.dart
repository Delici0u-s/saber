import 'dart:async';

import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/hud/canvas_gesture_lock_btn.dart';
import 'package:saber/components/canvas/hud/canvas_zoom_indicator.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/extensions/matrix4_extensions.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';

class CanvasHud extends HookWidget {
  const new({
    super.key,
    required this.transformationController,
    required this.zoomLock,
    required this.setZoomLock,
    required this.resetZoom,
    required this.zoomToRealSize,
    required this.isAtRealSize,
    required this.singleFingerPanLock,
    required this.setSingleFingerPanLock,
    required this.panMode,
    required this.setPanMode,
    required this.wake,
  });

  final TransformationController transformationController;
  final bool zoomLock;
  final ValueChanged<bool> setZoomLock;
  final VoidCallback? resetZoom;

  /// Zooms so pages show at their physical size, or null if zoom is locked.
  final VoidCallback? zoomToRealSize;
  final bool Function() isAtRealSize;
  final bool singleFingerPanLock;
  final ValueChanged<bool> setSingleFingerPanLock;
  final PanMode panMode;
  final ValueChanged<PanMode> setPanMode;

  /// Shows the HUD when it notifies, e.g. when the user tries to move a view
  /// that's locked (which doesn't change [transformationController]).
  final Listenable wake;

  /// Distance of the HUD from the canvas edges, and between its buttons.
  static const _margin = 5.0;
  static const _spacing = 5.0;

  static const _iconDuration = Duration(milliseconds: 200);

  /// How long the buttons stay after the view last moved (or was woken).
  static const hideDelay = Duration(seconds: 5);

  @override
  Widget build(BuildContext context) {
    /// The opacity of the HUD
    final opacity = useState(0.0);

    /// A timer to set the opacity to 0 after inactivity
    final hideTimer = useRef<Timer?>(null);
    useEffect(() => hideTimer.value?.cancel, [hideTimer.value]);

    void onTransform() {
      opacity.value = 1;
      hideTimer.value?.cancel();
      hideTimer.value = Timer(hideDelay, () => opacity.value = 0);
    }

    useOnListenableChange(transformationController, onTransform);
    useOnListenableChange(wake, onTransform);

    return IgnorePointer(
      ignoring: opacity.value < 0.5,
      child: AnimatedOpacity(
        opacity: opacity.value,
        duration: const Duration(milliseconds: 200),
        child: Stack(
          children: [
            Positioned(
              top: _margin,
              left: _margin,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: _spacing,
                children: [
                  CanvasGestureLockBtn(
                    lock: zoomLock,
                    setLock: setZoomLock,
                    icon: zoomLock ? Icons.lock : Icons.lock_open,
                    tooltip: zoomLock
                        ? t.editor.hud.unlockZoom
                        : t.editor.hud.lockZoom,
                  ),
                  CanvasGestureLockBtn(
                    lock: singleFingerPanLock,
                    setLock: setSingleFingerPanLock,
                    icon: singleFingerPanLock ? Icons.pinch : Icons.swipe_up,
                    tooltip: singleFingerPanLock
                        ? t.editor.hud.unlockSingleFingerPan
                        : t.editor.hud.lockSingleFingerPan,
                  ),
                  CanvasGestureLockBtn(
                    lock: panMode != .free,
                    setLock: (_) => setPanMode(panMode.next),
                    tooltip: switch (panMode) {
                      .free => t.editor.hud.lockAxisAlignedPan,
                      .aligned => t.editor.hud.lockPosition,
                      .locked => t.editor.hud.unlockPosition,
                    },
                    child: AnimatedSwitcher(
                      duration: _iconDuration,
                      child: panMode == .locked
                          ? const Icon(
                              Symbols.push_pin,
                              key: ValueKey(PanMode.locked),
                            )
                          : AnimatedRotation(
                              key: const ValueKey(PanMode.free),
                              duration: _iconDuration,
                              turns: panMode == .aligned ? 0 : 1 / 8,
                              child: const Icon(Symbols.drag_pan),
                            ),
                    ),
                  ),
                  if (zoomToRealSize != null)
                    AnimatedBuilder(
                      animation: transformationController,
                      builder: (context, _) => CanvasGestureLockBtn(
                        lock: isAtRealSize(),
                        setLock: (_) => zoomToRealSize!(),
                        icon: Symbols.straighten,
                        tooltip: t.editor.hud.realSize(
                          paper: EditorPage.paperName(
                            stows.realSizeWidthMm.value,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              top: _margin,
              right: _margin,
              child: AnimatedBuilder(
                animation: transformationController,
                builder: (context, _) => CanvasZoomIndicator(
                  scale: transformationController.value.approxScale,
                  resetZoom: resetZoom,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How the canvas can be moved; the pan button cycles through these.
enum PanMode {
  /// Panning in any direction.
  free,

  /// Panning only horizontally or vertically.
  aligned,

  /// No panning or scrolling; zooming stays around where the pinch started.
  locked;

  /// The mode the pan button switches to next.
  PanMode get next => values[(index + 1) % values.length];
}

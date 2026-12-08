import 'package:material_ui/material_ui.dart';

class CanvasGestureLockBtn extends StatelessWidget {
  /// Either [icon] or [child] must be provided.
  /// If both are provided, [child] will be used.
  /// If [child] is provided, you are required to handle the animation.
  const new({
    super.key,
    required this.lock,
    required this.setLock,
    required this.tooltip,
    this.icon,
    this.child,
    this.onLongPress,
  }) : assert(icon != null || child != null);

  final bool lock;
  final ValueChanged<bool> setLock;
  final String tooltip;
  final IconData? icon;
  final Widget? child;

  /// What holding it does, if anything (its tooltip then shows on hover
  /// only, as holding is taken).
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return GestureDetector(
      onTap: () => setLock(!lock),
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: colorScheme.surface.withValues(alpha: 0.5),
          borderRadius: const .all(.circular(16)),
        ),
        padding: const .all(5),
        child: Tooltip(
          message: tooltip,
          triggerMode: onLongPress != null ? .manual : null,
          child:
              child ??
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Icon(icon, color: colorScheme.onSurface),
              ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

/// What [SharpPdfPage] renders: the whole page at [wholeScale] and, when
/// that isn't sharp enough for how it's shown, [tile] (a part of it, in the
/// widget's units) at [tileScale]. Scales are device pixels per unit.
typedef PdfRenderPlan = ({double wholeScale, Rect? tile, double tileScale});

/// A PDF page as sharp as it's shown, at any zoom: the whole page at the
/// resolution it covers on screen, but never more than a screenful of pixels;
/// zoomed in further, the part on screen is also rendered at full sharpness,
/// on top. Both follow the zoom once it settles.
class SharpPdfPage extends StatefulWidget {
  const new({super.key, required this.document, required this.pageIndex});

  final PdfDocument document;

  /// The page's index in [document], from 0.
  final int pageIndex;

  /// How long zooming or scrolling pauses before the page is rendered again.
  static const settleDelay = Duration(milliseconds: 150);

  /// How far off a render's sharpness may be (as a fraction) before it's
  /// rendered again, so tiny zoom changes don't re-render.
  static const tolerance = 0.15;

  /// How much of the view around the visible part a [PdfRenderPlan.tile]
  /// takes in too (as a fraction of the view, on each side), so a little
  /// scrolling stays sharp.
  static const tileMargin = 0.25;

  /// What to render for a page laid out at [size] and shown at [scale]
  /// device pixels per unit, of which [visible] is on screen, with at most
  /// [budget] pixels for the whole page.
  static PdfRenderPlan plan({
    required Size size,
    required double scale,
    required Rect visible,
    required double budget,
  }) {
    if (size.isEmpty || !(scale > 0) || !(budget > 0)) {
      return (wholeScale: 0, tile: null, tileScale: 0);
    }
    final maxWhole = sqrt(budget / (size.width * size.height));
    final wholeScale = min(scale, maxWhole);
    final page = Offset.zero & size;
    final shown = visible.intersect(page);
    if (scale <= maxWhole * (1 + tolerance) || shown.isEmpty) {
      return (wholeScale: wholeScale, tile: null, tileScale: 0);
    }
    final tile = shown
        .inflate(max(shown.width, shown.height) * tileMargin)
        .intersect(page);
    return (wholeScale: wholeScale, tile: tile, tileScale: scale);
  }

  @override
  State<SharpPdfPage> createState() => _SharpPdfPageState();
}

class _SharpPdfPageState extends State<SharpPdfPage> {
  ui.Image? _whole, _tile;
  var _wholeScale = 0.0, _tileScale = 0.0;
  var _tileRect = Rect.zero;
  Timer? _settle;
  PdfPageRenderCancellationToken? _wholeToken, _tileToken;

  /// The layout size the images are for.
  var _size = Size.zero;

  @override
  void didUpdateWidget(SharpPdfPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document != widget.document ||
        oldWidget.pageIndex != widget.pageIndex) {
      _clear();
    }
  }

  void _clear() {
    _wholeToken?.cancel();
    _tileToken?.cancel();
    _whole?.dispose();
    _tile?.dispose();
    _whole = _tile = null;
    _wholeScale = _tileScale = 0;
  }

  @override
  void dispose() {
    _settle?.cancel();
    _clear();
    super.dispose();
  }

  /// Whether [current] is within [SharpPdfPage.tolerance] of [wanted].
  static bool _near(double current, double wanted) =>
      (current - wanted).abs() <= wanted * SharpPdfPage.tolerance;

  /// The plan for how the page is shown now, or null if it isn't laid out.
  PdfRenderPlan? _currentPlan() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    // The tree it's drawn in: the screen, or an export's (which has no
    // [View] and its own resolution).
    final root = box.owner?.rootNode;
    if (root is! RenderView || root.size.isEmpty) return null;
    final pixelRatio = root.configuration.devicePixelRatio;
    final toScreen = box.getTransformTo(null);
    final screen = Offset.zero & root.size;
    final Rect visible;
    try {
      visible = MatrixUtils.inverseTransformRect(toScreen, screen);
    } on Object {
      return null; // e.g. scaled to nothing
    }
    return SharpPdfPage.plan(
      size: box.size,
      scale: toScreen.getMaxScaleOnAxis() * pixelRatio,
      visible: visible,
      budget: root.size.width * root.size.height * pixelRatio * pixelRatio,
    );
  }

  void _check() {
    if (!mounted) return;
    final plan = _currentPlan();
    if (plan == null) return;
    final wholeOk = _whole != null && _near(_wholeScale, plan.wholeScale);
    final tile = plan.tile;
    final tileOk =
        tile == null ||
        (_tile != null &&
            _near(_tileScale, plan.tileScale) &&
            _tileRect.contains(tile.topLeft) &&
            _tileRect.contains(tile.bottomRight));
    if (tile == null && _tile != null) {
      setState(() {
        _tile?.dispose();
        _tile = null;
      });
    }
    if (wholeOk && tileOk) return;
    _settle?.cancel();
    // The first render straight away, later ones once the zoom settles.
    _settle = Timer(
      _whole == null ? Duration.zero : SharpPdfPage.settleDelay,
      () => _render(wholeOk: wholeOk, tileOk: tileOk),
    );
  }

  Future<void> _render({required bool wholeOk, required bool tileOk}) async {
    if (!mounted) return;
    final plan = _currentPlan();
    if (plan == null) return;
    final size = _size;
    final page = widget.document.pages[widget.pageIndex];
    if (!wholeOk && plan.wholeScale > 0) {
      _wholeToken?.cancel();
      final token = _wholeToken = page.createCancellationToken();
      final scale = plan.wholeScale;
      final image = await page.renderForDisplay(
        fullWidth: size.width * scale,
        fullHeight: size.height * scale,
        cancellationToken: token,
      );
      if (image != null) {
        if (!mounted || token.isCanceled) {
          image.dispose();
        } else {
          setState(() {
            _whole?.dispose();
            _whole = image;
            _wholeScale = scale;
          });
        }
      }
    }
    final tile = plan.tile;
    if (!tileOk && tile != null && mounted) {
      _tileToken?.cancel();
      final token = _tileToken = page.createCancellationToken();
      final scale = plan.tileScale;
      final left = (tile.left * scale).floor();
      final top = (tile.top * scale).floor();
      final right = (tile.right * scale).ceil();
      final bottom = (tile.bottom * scale).ceil();
      final image = await page.renderForDisplay(
        x: left,
        y: top,
        width: right - left,
        height: bottom - top,
        fullWidth: size.width * scale,
        fullHeight: size.height * scale,
        cancellationToken: token,
      );
      if (image != null) {
        if (!mounted || token.isCanceled) {
          image.dispose();
        } else {
          setState(() {
            _tile?.dispose();
            _tile = image;
            _tileScale = scale;
            _tileRect = Rect.fromLTRB(
              left / scale,
              top / scale,
              right / scale,
              bottom / scale,
            );
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      if (size != _size) {
        _size = size;
        _clear();
      }
      // After layout, when where it's shown is known. Pages are built again
      // as the view zooms or scrolls, so this follows them.
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
      return Stack(
        fit: .expand,
        // Placed by position only, needing no text direction.
        alignment: Alignment.topLeft,
        children: [
          if (_whole case final whole?)
            RawImage(image: whole, fit: .fill, filterQuality: .medium),
          if (_tile case final tile?)
            Positioned.fromRect(
              rect: _tileRect,
              child: RawImage(image: tile, fit: .fill, filterQuality: .medium),
            ),
        ],
      );
    },
  );
}

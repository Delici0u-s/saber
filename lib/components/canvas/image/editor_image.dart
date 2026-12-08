import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meta/meta.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/canvas_image.dart';
import 'package:saber/components/canvas/image/sharp_pdf_page.dart';
import 'package:saber/components/canvas/invert_widget.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/editor.dart';

part 'pdf_editor_image.dart';
part 'png_editor_image.dart';
part 'svg_editor_image.dart';

/// The data for an image in the editor.
/// This is listenable for changes to the image's position ([dstRect]).
sealed class EditorImage extends ChangeNotifier {
  /// id for this image, unique within a note
  int id;

  /// The image's file extension, e.g. [".jpg"].
  /// This is used when "downloading" the image to the user's photo gallery.
  final String extension;

  final AssetCache assetCache;

  var _isThumbnail = false;
  bool get isThumbnail => _isThumbnail;
  @mustCallSuper
  set isThumbnail(bool isThumbnail) {
    _isThumbnail = isThumbnail;
  }

  int pageIndex;
  void Function(EditorImage, Rect)? onMoveImage;
  void Function(EditorImage)? onDeleteImage;
  void Function()? onMiscChange;

  /// Called once a change of [setting] is done, with what it was before for
  /// each picture changed (one undo step).
  void Function(ImageSetting setting, Map<EditorImage, double> before)?
  onSettingChange;

  /// Replaces this image on its page with [replacement] (e.g. a cropped copy).
  void Function(EditorImage original, EditorImage replacement)? onReplaceImage;
  final VoidCallback? onLoad;

  Rect srcRect = .zero;

  late var _dstRect = Rect.fromLTWH(
    0,
    0,
    CanvasImage.minImageSize,
    CanvasImage.minImageSize,
  );
  Rect get dstRect => _dstRect;
  set dstRect(Rect dstRect) {
    _dstRect = dstRect;
    if (_dstRect.width < CanvasImage.minImageSize ||
        _dstRect.height < CanvasImage.minImageSize) {
      final scale = max(
        CanvasImage.minImageSize / _dstRect.width,
        CanvasImage.minImageSize / _dstRect.height,
      );
      _dstRect = .fromLTWH(
        _dstRect.left,
        _dstRect.top,
        _dstRect.width * scale,
        _dstRect.height * scale,
      );
    }
    notifyListeners();
  }

  /// Where a new image goes on its page (e.g. the middle of the view when
  /// it was added): its middle, once its size is known (see [placedRect]).
  /// Null for its top left at [dstRect]'s.
  Offset? placeAt;

  /// [dstRect] with its first [size]: around [placeAt] and within the page
  /// (as far as it fits), or from [dstRect]'s top left without [placeAt].
  Rect placedRect(Size size) {
    final placeAt = this.placeAt;
    if (placeAt == null) return dstRect.topLeft & size;
    final rect = Rect.fromCenter(
      center: placeAt,
      width: size.width,
      height: size.height,
    );
    final page = pageSize;
    if (page == null) return rect;
    return rect.shift(
      Offset(
        _shiftInto(rect.left, rect.right, page.width),
        _shiftInto(rect.top, rect.bottom, page.height),
      ),
    );
  }

  /// How far to move something from [start] to [end] to be within 0 to
  /// [length] (its start at 0 if it's longer).
  static double _shiftInto(double start, double end, double length) {
    if (start < 0 || end - start > length) return -start;
    if (end > length) return length - end;
    return 0;
  }

  /// Defines the aspect ratio of the image.
  Size naturalSize;

  /// The size of the page this image is on,
  /// used to make sure the image isn't too big.
  Size? pageSize;

  /// If the image is new, it will be [active] (draggable) when loaded
  var newImage = false;

  /// Whether this image is inverted if Prefs.editorAutoInvert.value
  bool invertible;

  /// The BoxFit used if this is a page's background image
  BoxFit backgroundFit;

  /// How many quarter turns clockwise the image is drawn turned by (0 to 3),
  /// e.g. a page's background when the page is turned (see
  /// [EditorState.rotatePage]). [dstRect] is the turned image's box;
  /// [naturalSize] and [srcRect] are the image's own, before turning.
  var quarterTurns = 0;

  /// How far it's turned, in radians clockwise, around the middle of
  /// [dstRect] (which is its box before turning). Saved; older versions show
  /// it unturned.
  var rotation = 0.0;

  /// How opaque it's drawn, from 0 (invisible) to 1. Saved under
  /// [opacityKey]; older versions show it opaque.
  var opacity = 1.0;

  static const opacityKey = 'op';

  /// How strongly the page's pattern (lines, grid, dots) is drawn on top of
  /// it, from 0 (not at all) to 1, e.g. to write on lines across a picture.
  /// Saved under [patternAboveKey]; older versions don't draw it.
  var patternAbove = 0.0;

  static const patternAboveKey = 'pa';

  /// The box it takes up on the page, turned by [rotation].
  Rect get bounds {
    if (rotation == 0) return dstRect;
    final c = cos(rotation).abs(), s = sin(rotation).abs();
    final w = dstRect.width, h = dstRect.height;
    return Rect.fromCenter(
      center: dstRect.center,
      width: w * c + h * s,
      height: w * s + h * c,
    );
  }

  @protected
  new({
    required this.id,
    required this.assetCache,
    required this.extension,
    required this.pageIndex,
    required this.pageSize,
    this.naturalSize = .zero,
    this.invertible = true,
    this.backgroundFit = .contain,
    required this.onMoveImage,
    required this.onDeleteImage,
    required this.onMiscChange,
    this.onLoad,
    this.newImage = true,
    this._dstRect = .zero,
    this.srcRect = .zero,
    this._isThumbnail = false,
  }) : assert(extension.startsWith('.'));

  factory fromJson(
    Map<String, dynamic> json, {
    required List<Uint8List>? inlineAssets,
    bool isThumbnail = false,
    required String sbnPath,
    required AssetCache assetCache,
  }) {
    final extension = json['e'] as String?;
    final EditorImage image;
    if (extension == '.svg') {
      image = SvgEditorImage.fromJson(
        json,
        inlineAssets: inlineAssets,
        isThumbnail: isThumbnail,
        sbnPath: sbnPath,
        assetCache: assetCache,
      );
    } else if (extension == '.pdf') {
      image = PdfEditorImage.fromJson(
        json,
        inlineAssets: inlineAssets,
        isThumbnail: isThumbnail,
        sbnPath: sbnPath,
        assetCache: assetCache,
      );
    } else {
      image = PngEditorImage.fromJson(
        json,
        inlineAssets: inlineAssets,
        isThumbnail: isThumbnail,
        sbnPath: sbnPath,
        assetCache: assetCache,
      );
    }
    return image
      ..quarterTurns = json['qt'] ?? 0
      ..rotation = (json[Stroke.rotationKey] as num?)?.toDouble() ?? 0
      ..opacity = (json[opacityKey] as num?)?.toDouble() ?? 1
      ..patternAbove = (json[patternAboveKey] as num?)?.toDouble() ?? 0;
  }

  @mustBeOverridden
  @mustCallSuper
  Map<String, dynamic> toJson(OrderedAssetCache assets) => {
    'id': id,
    'e': extension,
    'i': pageIndex,
    'v': invertible,
    'f': backgroundFit.index,
    'x': dstRect.left,
    'y': dstRect.top,
    'w': dstRect.width,
    'h': dstRect.height,
    if (srcRect.left != 0) 'sx': srcRect.left,
    if (srcRect.top != 0) 'sy': srcRect.top,
    if (srcRect.width != 0) 'sw': srcRect.width,
    if (srcRect.height != 0) 'sh': srcRect.height,
    if (naturalSize.width != 0) 'nw': naturalSize.width,
    if (naturalSize.height != 0) 'nh': naturalSize.height,
    if (quarterTurns != 0) 'qt': quarterTurns,
    if (rotation != 0) Stroke.rotationKey: rotation,
    if (opacity != 1) opacityKey: opacity,
    if (patternAbove != 0) patternAboveKey: patternAbove,
  };

  /// Images are loaded out after 5 seconds of not being visible.
  ///
  /// Set this to true to load out immediately.
  ///
  /// This is useful for tests that can't have pending timers.
  @visibleForTesting
  static var shouldLoadOutImmediately = false;

  Completer? _firstLoadCompleter;
  Completer<bool>? _shouldLoadOut;
  var _loadedIn = false;
  bool get loadedIn => _loadedIn;

  Future<void> firstLoad();

  /// Called when the image becomes visible,
  /// and often involves loading the image from disk.
  ///
  /// The [firstLoad] method is called the first time this is called.
  /// Subsequent calls will wait for the first load to complete.
  ///
  /// See also:
  /// * [loadOut], which unloads the image from memory
  /// * [precache], which adds the image to Flutter's image cache
  /// * [loadedIn], which is true after [loadIn] and false after [loadOut]
  @mustBeOverridden
  @mustCallSuper
  Future<void> loadIn() async {
    if (_shouldLoadOut?.isCompleted == false) _shouldLoadOut?.complete(false);

    if (_firstLoadCompleter == null) {
      _firstLoadCompleter = Completer();
      firstLoad().then(
        _firstLoadCompleter!.complete,
        onError: _firstLoadCompleter!.completeError,
      );
    } else if (!_firstLoadCompleter!.isCompleted) {
      await _firstLoadCompleter!.future;
    }

    _loadedIn = true;
  }

  /// Free up resources when the image is no longer visible.
  ///
  /// See also:
  /// * [loadIn], which will be called again when the image is visible again.
  /// * [loadedIn], which is true after [loadIn] and false after [loadOut]
  @mustBeOverridden
  @mustCallSuper
  Future<bool> loadOut() async {
    if (_shouldLoadOut == null) {
      _shouldLoadOut = Completer();
      if (shouldLoadOutImmediately) {
        _shouldLoadOut!.complete(true);
      } else {
        Future.delayed(const Duration(seconds: 5)).then((_) {
          // load out if [loadIn] isn't called again in 5 seconds
          if (_shouldLoadOut == null) return;
          if (_shouldLoadOut!.isCompleted) return;
          _shouldLoadOut!.complete(true);
        });
      }
    }

    final shouldLoadOut = await _shouldLoadOut!.future;
    _shouldLoadOut = null;
    if (shouldLoadOut) {
      _loadedIn = false;
    }
    return shouldLoadOut;
  }

  /// Adds the image to Flutter's image cache.
  Future<void> precache(BuildContext context);

  Widget buildImageWidget({
    required BuildContext context,
    required BoxFit? overrideBoxFit,
    required bool isBackground,
    required bool invert,
  });

  EditorImage copy();

  /// Resizes [before] to fit inside [max] while maintaining aspect ratio.
  ///
  /// The image is allowed to be 1px over [max] for rounding tolerance.
  @visibleForTesting
  static Size resize(Size before, Size max) {
    double width = before.width,
        height = before.height,
        aspectRatio = width / height;

    if (width > max.width + 1) {
      width = max.width;
      height = width / aspectRatio;
    }
    if (height > max.height + 1) {
      height = max.height;
      width = height * aspectRatio;
    }

    return Size(width, height);
  }
}

/// A setting of a picture set with a slider, from 0 to 1.
enum ImageSetting {
  /// [EditorImage.patternAbove].
  patternAbove,

  /// [EditorImage.opacity].
  opacity;

  /// What's drawn on top of the picture, in the wide cell of its options.
  static const layering = [patternAbove];

  double of(EditorImage image) => switch (this) {
    patternAbove => image.patternAbove,
    opacity => image.opacity,
  };

  void set(EditorImage image, double value) => switch (this) {
    patternAbove => image.patternAbove = value,
    opacity => image.opacity = value,
  };

  String get label => switch (this) {
    patternAbove => t.editor.imageOptions.patternAbove,
    opacity => t.editor.imageOptions.opacity,
  };
}

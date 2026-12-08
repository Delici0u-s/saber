part of 'editor_image.dart';

class PngEditorImage extends EditorImage {
  ImageProvider imageProvider;

  /// The picture's file as it's shown (e.g. for exports), or null if it
  /// isn't held as one.
  Future<Uint8List?> fileBytes() async => switch (imageProvider) {
    final MemoryImage memory => memory.bytes,
    final FileImage file => await file.file.readAsBytes(),
    _ => null,
  };

  new({
    required super.id,
    required super.assetCache,
    required super.extension,
    required this.imageProvider,
    required super.pageIndex,
    required super.pageSize,
    super.invertible,
    super.backgroundFit,
    required super.onMoveImage,
    required super.onDeleteImage,
    required super.onMiscChange,
    super.onLoad,
    super.newImage,
    super.dstRect,
    super.srcRect,
    super.naturalSize,
    super.isThumbnail,
  });

  factory fromJson(
    Map<String, dynamic> json, {
    required List<Uint8List>? inlineAssets,
    bool isThumbnail = false,
    required String sbnPath,
    required AssetCache assetCache,
  }) {
    final assetIndex = json['a'] as int?;
    final Uint8List? bytes;
    File? imageFile;
    if (assetIndex != null) {
      if (inlineAssets == null) {
        imageFile = assetCache.noteAsset(
          FileManager.getFile('$sbnPath${Editor.extension}.$assetIndex'),
          assetIndex,
        );
        bytes = assetCache.get(imageFile);
      } else {
        bytes = inlineAssets[assetIndex];
      }
    } else if (json['b'] != null) {
      bytes = Uint8List.fromList((json['b'] as List<dynamic>).cast<int>());
    } else {
      if (kDebugMode) {
        throw Exception('EditorImage.fromJson: image bytes not found');
      }
      bytes = Uint8List(0);
    }
    assert(
      bytes != null || imageFile != null,
      'Either bytes or imageFile must be non-null',
    );

    return PngEditorImage(
      // -1 will be replaced by [EditorCoreInfo._handleEmptyImageIds()]
      id: json['id'] ?? -1,
      assetCache: assetCache,
      extension: json['e'] ?? '.jpg',
      imageProvider: bytes != null
          ? MemoryImage(bytes) as ImageProvider
          : FileImage(imageFile!),
      pageIndex: json['i'] ?? 0,
      pageSize: .infinite,
      invertible: json['v'] ?? true,
      backgroundFit: json['f'] != null ? .values[json['f']] : .contain,
      onMoveImage: null,
      onDeleteImage: null,
      onMiscChange: null,
      onLoad: null,
      newImage: false,
      dstRect: .fromLTWH(
        json['x'] ?? 0,
        json['y'] ?? 0,
        json['w'] ?? 0,
        json['h'] ?? 0,
      ),
      srcRect: .fromLTWH(
        json['sx'] ?? 0,
        json['sy'] ?? 0,
        json['sw'] ?? 0,
        json['sh'] ?? 0,
      ),
      naturalSize: Size(json['nw'] ?? 0, json['nh'] ?? 0),
      isThumbnail: isThumbnail,
    );
  }

  @override
  Map<String, dynamic> toJson(OrderedAssetCache assets) {
    final json = super.toJson(assets);
    assert(!json.containsKey('a'));

    json['a'] = assets.addImage(imageProvider);

    return json;
  }

  @override
  Future<void> firstLoad() async {
    assert(Isolate.current.debugName == 'main');

    if (srcRect.shortestSide == 0 || dstRect.shortestSide == 0) {
      final bytes = await getBytes();

      naturalSize = await ui.ImmutableBuffer.fromUint8List(bytes)
          .then((buffer) => ui.ImageDescriptor.encoded(buffer))
          .then(
            (descriptor) =>
                Size(descriptor.width.toDouble(), descriptor.height.toDouble()),
          );

      // Shown (and placed) straight away, as it is; a large image is then
      // swapped for a smaller copy, which takes a while to make.
      if (srcRect.shortestSide == 0) {
        srcRect = srcRect.topLeft & naturalSize;
      }
      if (dstRect.shortestSide == 0) {
        final Size dstSize = pageSize != null
            ? EditorImage.resize(naturalSize, pageSize!)
            : naturalSize;
        dstRect = placedRect(dstSize);
      }

      if (!stows.maxImageSize.loaded) await stows.maxImageSize.waitUntilRead();
      final reducedSize = EditorImage.resize(
        naturalSize,
        .square(stows.maxImageSize.value),
      );
      if (naturalSize.width != reducedSize.width && !isThumbnail) {
        await null; // wait for next event-loop iteration

        final resizedImage = await _resizeImage(
          bytes,
          width: reducedSize.width.round(),
          height: reducedSize.height.round(),
        );
        if (resizedImage != null) {
          // The same part of the image, in the smaller copy's pixels.
          final scale = reducedSize.width / naturalSize.width;
          srcRect = Rect.fromLTRB(
            srcRect.left * scale,
            srcRect.top * scale,
            srcRect.right * scale,
            srcRect.bottom * scale,
          );
          imageProvider = MemoryImage(resizedImage);
          naturalSize = reducedSize;
          notifyListeners();
        }
      }
    }

    if (naturalSize.shortestSide == 0) {
      naturalSize = Size(srcRect.width, srcRect.height);
    }

    if (isThumbnail) {
      isThumbnail = true; // updates bytes and srcRect
    }
  }

  /// The encoded bytes of this image.
  Future<Uint8List> getBytes() async => switch (imageProvider) {
    MemoryImage(:final bytes) => bytes,
    FileImage(:final file) => await file.readAsBytes(),
    final provider => throw ArgumentError.value(
      provider,
      'imageProvider',
      'Unknown image provider type',
    ),
  };

  /// A copy of this image cropped to [crop], given as a fraction of the image
  /// (0 to 1 on each axis). The copy covers the area of the page that the
  /// cropped part did. Its [id] still needs to be set by the caller.
  Future<PngEditorImage> cropped(Rect crop) async {
    final (bytes, size) = await _cropBytes(await getBytes(), crop);
    return PngEditorImage(
      id: id,
      assetCache: assetCache,
      extension: '.png',
      imageProvider: MemoryImage(bytes),
      pageIndex: pageIndex,
      pageSize: pageSize,
      invertible: invertible,
      backgroundFit: backgroundFit,
      onMoveImage: onMoveImage,
      onDeleteImage: onDeleteImage,
      onMiscChange: onMiscChange,
      onLoad: onLoad,
      dstRect: .fromLTWH(
        dstRect.left + crop.left * dstRect.width,
        dstRect.top + crop.top * dstRect.height,
        crop.width * dstRect.width,
        crop.height * dstRect.height,
      ),
      srcRect: Offset.zero & size,
      naturalSize: size,
    )..onReplaceImage = onReplaceImage;
  }

  /// Crops encoded image [bytes] to [crop] (a fraction of the image)
  /// and returns the result as PNG bytes, with its size in pixels.
  static Future<(Uint8List, Size)> _cropBytes(
    Uint8List bytes,
    Rect crop,
  ) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final source = (await codec.getNextFrame()).image;
    codec.dispose();

    // Whole pixels (at least one), so the crop is an exact copy.
    final left = (crop.left * source.width).round().clamp(0, source.width - 1);
    final top = (crop.top * source.height).round().clamp(0, source.height - 1);
    final right = (crop.right * source.width).round().clamp(
      left + 1,
      source.width,
    );
    final bottom = (crop.bottom * source.height).round().clamp(
      top + 1,
      source.height,
    );
    final cropRect = Rect.fromLTRB(
      left.toDouble(),
      top.toDouble(),
      right.toDouble(),
      bottom.toDouble(),
    );
    final width = right - left;
    final height = bottom - top;

    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      source,
      cropRect,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint(),
    );
    final picture = recorder.endRecording();
    final result = await picture.toImage(width, height);
    final data = await result.toByteData(format: .png);
    picture.dispose();
    source.dispose();
    result.dispose();

    return (
      data!.buffer.asUint8List(),
      Size(width.toDouble(), height.toDouble()),
    );
  }

  @override
  Future<void> loadIn() async => await super.loadIn();
  @override
  Future<bool> loadOut() async => await super.loadOut();

  @override
  Future<void> precache(BuildContext context) async {
    return await precacheImage(imageProvider, context);
  }

  @override
  Widget buildImageWidget({
    required BuildContext context,
    required BoxFit? overrideBoxFit,
    required bool isBackground,
    required bool invert,
  }) {
    final BoxFit boxFit;
    if (overrideBoxFit != null) {
      boxFit = overrideBoxFit;
    } else if (isBackground) {
      boxFit = backgroundFit;
    } else {
      boxFit = .fill;
    }

    return InvertWidget(
      invert: invert,
      child: Image(image: imageProvider, fit: boxFit),
    );
  }

  @override
  PngEditorImage copy() =>
      PngEditorImage(
          id: id,
          assetCache: assetCache,
          extension: extension,
          imageProvider: imageProvider,
          pageIndex: pageIndex,
          pageSize: .infinite,
          invertible: invertible,
          backgroundFit: backgroundFit,
          onMoveImage: onMoveImage,
          onDeleteImage: onDeleteImage,
          onMiscChange: onMiscChange,
          onLoad: onLoad,
          newImage: true,
          dstRect: dstRect,
          srcRect: srcRect,
          naturalSize: naturalSize,
          isThumbnail: isThumbnail,
        )
        ..onReplaceImage = onReplaceImage
        ..quarterTurns = quarterTurns
        ..rotation = rotation
        ..opacity = opacity
        ..patternAbove = patternAbove
        ..onSettingChange = onSettingChange;
}

/// Resizes the image [rawImage] to [width] and [height].
Future<Uint8List?> _resizeImage(
  Uint8List rawImage, {
  required int width,
  required int height,
}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(rawImage);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final codec = await descriptor.instantiateCodec(
        targetWidth: width,
        targetHeight: height,
      );
      try {
        final resizedImage = (await codec.getNextFrame()).image;
        try {
          final byteData = await resizedImage.toByteData(
            format: ui.ImageByteFormat.png,
          );
          return byteData?.buffer.asUint8List();
        } finally {
          resizedImage.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

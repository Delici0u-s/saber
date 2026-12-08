import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:saber/components/canvas/_asset_cache.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/editor_exporter.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/selection_transform.dart';
import 'package:super_clipboard/super_clipboard.dart';

/// Strokes and pictures copied (or cut) from a note, to paste into any note
/// while Saber is open. Kept as they're saved, pictures' files included, so
/// they can be pasted after the note they came from is closed.
class SelectionClipboard {
  const new _({
    required this.strokes,
    required this.images,
    required this.assets,
    required this.bounds,
  });

  /// What was copied last, if anything.
  static SelectionClipboard? current;

  /// Marks the system clipboard as holding a picture of [current], so
  /// pasting in Saber pastes the strokes and pictures themselves.
  static const systemFormat = CustomValueFormat<String>(
    applicationId: 'com.adilhanney.saber.selection',
  );

  /// How many pixels per page unit the picture for other apps has.
  static const pictureRatio = 2.0;

  /// As saved (see [Stroke.toJson] and [EditorImage.toJson]).
  final List<Map<String, dynamic>> strokes, images;

  /// The files [images] use, by their numbers in them.
  final List<Uint8List> assets;

  /// Where they were on their page, together.
  final Rect bounds;

  /// [strokes] and [images] as they are now, or null if there are none.
  static Future<SelectionClipboard?> of(
    List<Stroke> strokes,
    List<EditorImage> images,
  ) async {
    final bounds = SelectionBox.boundsOf(strokes, images);
    if (bounds == null) return null;
    final cache = OrderedAssetCache();
    final imagesJson = [for (final image in images) image.toJson(cache)];
    return SelectionClipboard._(
      strokes: [for (final stroke in strokes) stroke.toJson()],
      images: imagesJson,
      assets: [
        for (var i = 0; i < cache.length; i++)
          Uint8List.fromList(await cache.getBytes(i)),
      ],
      bounds: bounds,
    );
  }

  /// New copies for page [pageIndex] of [note], centred on [at] but kept on
  /// the page where they fit. Pictures get new ids from [note].
  ({List<Stroke> strokes, List<EditorImage> images}) pasteInto(
    EditorCoreInfo note, {
    required int pageIndex,
    required Offset at,
  }) {
    final page = note.pages[pageIndex];
    final offset =
        keptOnPage(bounds.shift(at - bounds.center), page.size) -
        bounds.topLeft;
    final pasted = (
      strokes: [
        for (final json in strokes)
          Stroke.fromJson(
            {...json, 'i': pageIndex},
            fileVersion: EditorCoreInfo.sbnVersion,
            pageIndex: pageIndex,
            page: page,
          )..shift(offset),
      ],
      images: [
        for (final json in images)
          _placed(
            EditorPage.parseImageJson(
              {...json, 'i': pageIndex, 'id': note.nextImageId++},
              inlineAssets: assets,
              isThumbnail: false,
              sbnPath: note.filePath,
              assetCache: note.assetCache,
            ),
            page.size,
            offset,
          ),
      ],
    );
    return pasted;
  }

  /// A picture of these on a page of their own, without a pattern, in
  /// [from] (the note they came from, which is left as it is).
  Future<ui.Image> picture(EditorCoreInfo from) async {
    final page = EditorPage(size: bounds.size);
    final note = from.copyWith(backgroundPattern: .none, pages: [page]);
    try {
      final pasted = pasteInto(
        note,
        pageIndex: 0,
        at: bounds.size.center(.zero),
      );
      note.pages.single
        ..strokes.addAll(pasted.strokes)
        ..images.addAll(pasted.images);
      return await EditorExporter.screenshotPage(
        coreInfo: note,
        pageIndex: 0,
        rasterizeAllStrokes: true,
        pixelRatio: pictureRatio,
      );
    } finally {
      page.dispose();
    }
  }

  /// Puts [picture] on the system clipboard for other apps, marked by
  /// [systemFormat]; does nothing where there's no system clipboard.
  Future<void> putOnSystemClipboard(EditorCoreInfo from) async {
    final clipboard = SystemClipboard.instance;
    if (clipboard == null) return;
    final image = await picture(from);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (png == null) return;
    await clipboard.write([
      DataWriterItem()
        ..add(Formats.png(png.buffer.asUint8List()))
        ..add(systemFormat('')),
    ]);
  }

  /// [image] on a page of [pageSize], moved by [offset] from where it was.
  static EditorImage _placed(EditorImage image, Size pageSize, Offset offset) =>
      image
        ..pageSize = pageSize
        ..dstRect = image.dstRect.shift(offset);

  /// The top left for [rect] so it's on a page of [pageSize], as far as it
  /// fits (from the top left, if it doesn't).
  @visibleForTesting
  static Offset keptOnPage(Rect rect, Size pageSize) => Offset(
    rect.left.clamp(0, (pageSize.width - rect.width).clamp(0, double.infinity)),
    rect.top.clamp(
      0,
      (pageSize.height - rect.height).clamp(0, double.infinity),
    ),
  );
}

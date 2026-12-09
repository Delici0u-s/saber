import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:collapsible/collapsible.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show ValueListenable, kDebugMode;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as flutter_quill;
import 'package:keybinder/keybinder.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';
import 'package:saber/components/canvas/_stroke.dart';
import 'package:saber/components/canvas/canvas.dart';
import 'package:saber/components/canvas/canvas_gesture_detector.dart';
import 'package:saber/components/canvas/canvas_image.dart';
import 'package:saber/components/canvas/image/editor_image.dart';
import 'package:saber/components/canvas/image_setting_slider.dart';
import 'package:saber/components/canvas/inner_canvas.dart';
import 'package:saber/components/canvas/ruler.dart';
import 'package:saber/components/canvas/save_indicator.dart';
import 'package:saber/components/canvas/select_result.dart';
import 'package:saber/components/canvas/stroke_shape.dart';
import 'package:saber/components/canvas/zoom_window.dart';
import 'package:saber/components/editor/read_only_banner.dart';
import 'package:saber/components/home/search_notes_button.dart';
import 'package:saber/components/theming/adaptive_alert_dialog.dart';
import 'package:saber/components/theming/adaptive_icon.dart';
import 'package:saber/components/theming/dynamic_material_app.dart';
import 'package:saber/components/theming/saber_theme.dart';
import 'package:saber/components/toolbar/color_bar.dart';
import 'package:saber/components/toolbar/editor_bottom_sheet.dart';
import 'package:saber/components/toolbar/editor_page_manager.dart';
import 'package:saber/components/toolbar/toolbar.dart';
import 'package:saber/data/editor/divide_and_array.dart';
import 'package:saber/data/editor/editor_core_info.dart';
import 'package:saber/data/editor/editor_exporter.dart';
import 'package:saber/data/editor/editor_history.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/page_pattern.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:saber/data/editor/pdf_quality.dart';
import 'package:saber/data/editor/printer_setup.dart';
import 'package:saber/data/editor/selection_clipboard.dart';
import 'package:saber/data/editor/selection_transform.dart';
import 'package:saber/data/editor/shape_handles.dart';
import 'package:saber/data/extensions/color_extensions.dart';
import 'package:saber/data/extensions/matrix4_extensions.dart';
import 'package:saber/data/file_manager/file_manager.dart';
import 'package:saber/data/nextcloud/saber_syncer.dart';
import 'package:saber/data/nextcloud/sync_scheduler.dart';
import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/double_tap_to_erase.dart';
import 'package:saber/data/tools/eraser.dart';
import 'package:saber/data/tools/fill.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/laser_pointer.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/data/tools/scribble_erase.dart';
import 'package:saber/data/tools/select.dart';
import 'package:saber/data/tools/select_box.dart';
import 'package:saber/data/tools/select_lasso.dart';
import 'package:saber/data/tools/shape_placer.dart';
import 'package:saber/data/tools/tape.dart';
import 'package:saber/data/tools/tool_tabs.dart';
import 'package:saber/i18n/strings.g.dart';
import 'package:saber/pages/editor/pdf_page_chooser.dart';
import 'package:saber/pages/editor/side_by_side.dart';
import 'package:saber/pages/home/whiteboard.dart';
import 'package:sbn/change.dart';
import 'package:super_clipboard/super_clipboard.dart';

typedef _PhotoInfo = ({Uint8List bytes, String extension});

/// How an [Editor] is shown inside another (side by side): the other's
/// toolbar picks the tool, and this one can be kept still or read-only.
@immutable
class EditorEmbedding {
  const new({
    required this.getTool,
    required this.setTool,
    required this.changed,
    this.lockPosition = false,
    this.writable = false,
  });

  /// The other editor's tool, and changing it (e.g. the stylus button
  /// switching to the eraser here).
  final Tool Function() getTool;
  final ValueChanged<Tool> setTool;

  /// Called when what the other editor's toolbar shows may have changed,
  /// e.g. a selection was made here.
  final VoidCallback changed;

  /// Whether it can't be scrolled or zoomed.
  final bool lockPosition;

  /// Whether it can be written in, rather than only looked at.
  final bool writable;
}

class Editor extends StatefulWidget {
  new({super.key, String? path, this.customTitle, this.pdfPath, this.embedding})
    : initialPath = path != null
          ? Future.value(path)
          : FileManager.newFilePath('/'),
      needsNaming = path == null;

  /// Set when shown inside another editor (side by side): then it's only
  /// the canvas, without its own app bar and toolbar.
  final EditorEmbedding? embedding;

  final Future<String> initialPath;
  final bool needsNaming;

  final String? customTitle;
  final String? pdfPath;

  /// The file extension used by the app.
  /// Files with this extension are
  /// encoded in BSON format.
  static const extension = '.sbn2';

  /// The old file extension used by the app.
  /// Files with this extension are
  /// encoded in JSON format.
  static const extensionOldJson = '.sbn';

  static const double gapBetweenPages = 16;

  /// Returns true if [path] belongs to a hidden file
  /// used by other functions of the app
  static bool isReservedPath(String path) {
    return _reservedFilePaths.any((regex) => regex.hasMatch(path));
  }

  static final _reservedFilePaths = <RegExp>[
    RegExp(RegExp.escape(Whiteboard.filePath)),
  ];

  /// Whether the platform can rasterize a pdf
  static var canRasterPdf = true;

  @override
  State<Editor> createState() => EditorState();
}

class EditorState extends State<Editor> {
  final log = Logger('EditorState');

  late var coreInfo = EditorCoreInfo.placeholder;

  final _canvasGestureDetectorKey = GlobalKey<CanvasGestureDetectorState>();
  final _transformationController = TransformationController();

  /// The sizes of what's laid out before the canvas on the toolbar's side,
  /// when that's the top (see [_keepPageInPlace]).
  final _sizesBeforeCanvas = <(AxisDirection, String), Size>{};

  /// How far the canvas was from the toolbar's edge (with the toolbar on
  /// that side) when the view was last kept in place.
  ({AxisDirection side, double extent})? _canvasOffset;

  /// Moves the view against a change in how far the canvas starts from the
  /// top (e.g. the toolbar's options opening above it), so the page
  /// doesn't move on screen. Called while laying out the canvas, after
  /// what's before it.
  void _keepPageInPlace(AxisDirection side) {
    final vertical = side == .up || side == .down;
    final extent = _sizesBeforeCanvas.entries
        .where((entry) => entry.key.$1 == side)
        .fold(
          0.0,
          (sum, entry) =>
              sum + (vertical ? entry.value.height : entry.value.width),
        );
    final previous = _canvasOffset;
    _canvasOffset = (side: side, extent: extent);
    if (previous == null || previous.side != side) return;
    final change = extent - previous.extent;
    if (change == 0) return;
    _transformationController.value = _transformationController.value.clone()
      ..leftTranslateByDouble(
        vertical ? 0.0 : -change,
        vertical ? -change : 0.0,
        0,
        1,
      );
  }

  /// A straight edge to draw along, toggled in the toolbar.
  final ruler = Ruler();

  /// A magnified view of part of a page to write in, toggled in the
  /// toolbar.
  final zoomWindow = ZoomWindow();

  /// A note or PDF shown next to this one, opened from the menu.
  final sideBySide = SideBySide();

  /// Whether the export bar is open, toggled by the share button.
  final _showExportOptions = ValueNotifier(false);

  /// The pointer drawing in the [zoomWindow]'s panel, if any.
  int? _zoomWindowPointer;

  /// Whether the stylus button is held, as last seen in the zoom window.
  var _zoomWindowStylusButton = false;

  /// Whether the stroke being drawn comes from the zoom window (so it isn't
  /// drawn along the ruler, which is on the canvas).
  var _drawingInZoomWindow = false;

  /// The ruler side the current stroke is drawn along, while the pen is
  /// against it (see [Ruler.snapFor]).
  RulerSnap? _rulerSnap;

  double get scrollY {
    final transformation = _transformationController.value;
    final scale = transformation.approxScale;
    final translation = transformation.getTranslation();
    final gestureDetector = _canvasGestureDetectorKey.currentState;

    if (gestureDetector == null) {
      log.warning('scrollY: Could not find CanvasGestureDetectorState');
      return translation.y / scale;
    } else {
      final middle = gestureDetector.containerBounds.maxHeight / 2;
      return (translation.y - middle) / scale + middle;
    }
  }

  var history = EditorHistory();

  late bool needsNaming = widget.needsNaming && stows.editorPromptRename.value;

  late Tool _currentTool = () {
    switch (stows.lastTool.value) {
      // The shape pen is now the shapes' Auto, which notes don't open with.
      case .fountainPen || .shapePen:
        if (Pen.currentPen.toolId != .fountainPen) {
          Pen.currentPen = Pen.fountainPen();
        }
        return Pen.currentPen;
      case .ballpointPen:
        if (Pen.currentPen.toolId != stows.lastTool.value) {
          Pen.currentPen = Pen.ballpointPen();
        }
        return Pen.currentPen;
      case .highlighter:
        return Tape.highlighterTab;
      case .pencil:
        return Pencil.currentPencil;
      case .eraser:
        return Eraser.currentEraser;
      case .select || .selectBox:
        return Select.current;
      case .textEditing:
        return Tool.textEditing;
      case .laserPointer:
        return LaserPointer.currentLaserPointer;
      // Not saved as the last tool (see [currentTool]), but if it was.
      case .fill:
        return Fill.currentFill;
    }
  }();
  Tool get currentTool => widget.embedding?.getTool() ?? _currentTool;
  set currentTool(Tool tool) {
    _currentTool = tool;
    // What the pen's and highlighter's buttons pick next.
    ToolTabs.remember(tool);
    if (tool is Eraser) {
      Eraser.currentEraser = tool;
    } else {
      _lastNonEraserTool = tool;
    }
    // Not the shape placer, whose id is the shape pen's (see
    // [ShapePlacer.toolId]), nor the Fill tool: notes open with the pen
    // instead.
    if (tool is! ShapePlacer && tool is! Fill) {
      stows.lastTool.value = tool.toolId;
    }
    widget.embedding?.setTool(tool);
  }

  ValueNotifier<SavingState> savingState = ValueNotifier(SavingState.saved);
  Timer? _delayedSaveTimer;
  Timer? _watchServerTimer;
  StreamSubscription<SaberSyncFile>? _noteDownloadSubscription;

  // used to prevent accidentally drawing when pinch zooming
  var lastSeenPointerCount = 0;

  /// The last change before the current one-finger stroke started, so a
  /// second finger (zooming) takes back only that stroke (see
  /// [EditorHistory.removeAccidentalStroke]).
  EditorHistoryItem? _historyBeforeStroke;
  Timer? _lastSeenPointerCountTimer;

  ValueNotifier<QuillStruct?> quillFocus = ValueNotifier(null);

  /// The last non-Eraser [currentTool] value.
  late Tool _lastNonEraserTool = Pen.currentPen;

  /// If the stylus button is pressed, or was pressed, during the current draw gesture.
  ///
  /// For now, this also includes when an [PointerDeviceKind.inverseStylus] is
  /// used since the stylus rear-end and stylus button currently act the same.
  /// If we add customized button bindings, we may have to separate this again.
  var stylusButtonWasPressed = false;

  @override
  void initState() {
    DynamicMaterialApp.addFullscreenListener(_setState);
    zoomWindow.addListener(_onZoomWindowChanged);
    sideBySide.addListener(_setState);

    _initAsync();
    _assignKeybindings();
    _noteDownloadSubscription = syncer.downloader.transferStream.listen(
      _onFileDownloaded,
    );
    Pen.onDetectedShapeChanged = _setState;
    Pen.onHeldStill = _showHeldStill;

    super.initState();
  }

  void _initAsync() async {
    final filePath = await widget.initialPath;
    filenameTextEditingController.text = p.basename(filePath);

    if (needsNaming) {
      filenameTextEditingController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: filenameTextEditingController.text.length,
      );
    }

    await _loadCoreInfo(filePath);

    if (widget.pdfPath != null) {
      await importPdfFromFilePath(widget.pdfPath!);
    }
  }

  Future _loadCoreInfo(String filePath) async {
    await _applyCoreInfo(await EditorCoreInfo.loadFromFilePath(filePath));
  }

  Future _applyCoreInfo(EditorCoreInfo loaded) async {
    coreInfo = loaded;
    if (coreInfo.readOnly) {
      log.info('Loaded file as read-only: ${coreInfo.readOnlyReason}');
    }

    for (int pageIndex = 0; pageIndex < coreInfo.pages.length; pageIndex++) {
      listenToQuillChanges(coreInfo.pages[pageIndex].quill, pageIndex);
    }

    if (coreInfo.isEmpty) {
      createPage(-1);
    } else {
      for (final page in coreInfo.pages) {
        if (page.backgroundImage case final image?) _attachImage(image);
        page.images.forEach(_attachImage);
      }
    }

    if (currentTool == Tool.textEditing) {
      int pageIndex;
      if (coreInfo.initialPageIndex != null) {
        pageIndex = coreInfo.initialPageIndex!;
      } else {
        pageIndex = 0;
      }
      assert(pageIndex < coreInfo.pages.length);

      quillFocus.value = coreInfo.pages[pageIndex].quill
        ..focusNode.requestFocus();
    }

    if (coreInfo.filePath == Whiteboard.filePath &&
        stows.autoClearWhiteboardOnExit.value &&
        Whiteboard.needsToAutoClearWhiteboard) {
      // clear whiteboard (and add to history)
      clearAllPages();

      // save cleared whiteboard
      await saveToFile();
      Whiteboard.needsToAutoClearWhiteboard = false;
    } else {
      setState(() {});
    }
  }

  void _setState() => setState(() {});

  Keybinding? _ctrlZ, _ctrlY, _ctrlShiftZ, _ctrlC, _ctrlX;
  void _assignKeybindings() {
    _ctrlZ = Keybinding([
      KeyCode.ctrl,
      KeyCode.from(LogicalKeyboardKey.keyZ),
    ], inclusive: true);
    _ctrlY = Keybinding([
      KeyCode.ctrl,
      KeyCode.from(LogicalKeyboardKey.keyY),
    ], inclusive: true);
    _ctrlShiftZ = Keybinding([
      KeyCode.ctrl,
      KeyCode.shift,
      KeyCode.from(LogicalKeyboardKey.keyZ),
    ], inclusive: true);
    _ctrlC = Keybinding([
      KeyCode.ctrl,
      KeyCode.from(LogicalKeyboardKey.keyC),
    ], inclusive: true);
    _ctrlX = Keybinding([
      KeyCode.ctrl,
      KeyCode.from(LogicalKeyboardKey.keyX),
    ], inclusive: true);
    // Every editor binds them; only one acts on them, see [_shortcutTarget].
    void ifTarget(VoidCallback action) {
      final target = _shortcutTarget;
      if (target == this ||
          (widget.embedding == null && !(target?.mounted ?? false))) {
        action();
      }
    }

    Keybinder.bind(_ctrlZ!, () => ifTarget(undo));
    Keybinder.bind(_ctrlY!, () => ifTarget(redo));
    Keybinder.bind(_ctrlShiftZ!, () => ifTarget(redo));
    // Only with something selected (typed text copies itself).
    Keybinder.bind(_ctrlC!, () => ifTarget(() => copySelection()));
    Keybinder.bind(_ctrlX!, () => ifTarget(() => copySelection(cut: true)));
  }

  /// The editor keyboard shortcuts (undo, redo) act on, when two are open
  /// side by side: the one last drawn in, or else the main one.
  static EditorState? _shortcutTarget;

  void _removeKeybindings() {
    if (_ctrlZ != null) Keybinder.remove(_ctrlZ!);
    if (_ctrlY != null) Keybinder.remove(_ctrlY!);
    if (_ctrlShiftZ != null) Keybinder.remove(_ctrlShiftZ!);
    if (_ctrlC != null) Keybinder.remove(_ctrlC!);
    if (_ctrlX != null) Keybinder.remove(_ctrlX!);
  }

  /// Creates pages until the given page index exists,
  /// plus an extra blank page
  void createPage(int pageIndex) {
    while (pageIndex >= coreInfo.pages.length - 1) {
      final page = EditorPage();
      coreInfo.pages.add(page);
      listenToQuillChanges(page.quill, coreInfo.pages.length - 1);
    }
  }

  void removeExcessPages() {
    bool removedAPage = false;

    // remove excess pages if all pages >= this one are empty
    for (int i = coreInfo.pages.length - 1; i >= 1; --i) {
      final thisPage = coreInfo.pages[i];
      final prevPage = coreInfo.pages[i - 1];
      if (thisPage.isEmpty && prevPage.isEmpty) {
        final page = coreInfo.pages.removeAt(i);
        page.dispose();
        removedAPage = true;
      } else {
        break;
      }
    }

    if (removedAPage) {
      // scroll to the last page (only if we're below the last page)

      final scrollY = this.scrollY;
      late final topOfLastPage = -CanvasGestureDetector.getTopOfPage(
        pageIndex: coreInfo.pages.length - 1,
        pages: coreInfo.pages,
        screenWidth: MediaQuery.sizeOf(context).width,
      );
      final bottomOfLastPage = -CanvasGestureDetector.getTopOfPage(
        pageIndex: coreInfo.pages.length,
        pages: coreInfo.pages,
        screenWidth: MediaQuery.sizeOf(context).width,
      );

      if (scrollY < bottomOfLastPage) {
        _transformationController.value = Matrix4.translationValues(
          0,
          // Slight upwards offset so that the page is not flush with the top of the screen
          topOfLastPage + 50,
          0,
        );
      }
    }
  }

  void undo([EditorHistoryItem? item]) {
    if (item == null) {
      if (!history.canUndo) return;

      // if we disabled redo, re-enable it
      if (!history.canRedo) {
        // no redo is possible, so clear the redo stack
        history.clearRedo();
        // don't disable redoing anymore
        history.canRedo = true;
      }

      item = history.undo();
    }

    setState(() {
      switch (item!.type) {
        case .draw:
          for (final stroke in item.strokes) {
            coreInfo.pages[stroke.pageIndex].strokes.remove(stroke);
          }
          for (final image in item.images) {
            coreInfo.pages[image.pageIndex].images.remove(image);
          }
          removeExcessPages();

        case .erase:
          for (final stroke in item.strokes) {
            createPage(stroke.pageIndex);
            coreInfo.pages[stroke.pageIndex].insertStroke(stroke);
          }
          for (final image in item.images) {
            createPage(image.pageIndex);
            coreInfo.pages[image.pageIndex].images.add(image);
            image.newImage = true;
          }

        case .eraseArea:
          for (final stroke in item.replacementStrokes) {
            coreInfo.pages[stroke.pageIndex].strokes.remove(stroke);
          }
          for (final stroke in item.strokes) {
            createPage(stroke.pageIndex);
            coreInfo.pages[stroke.pageIndex].insertStroke(stroke);
          }
          for (final image in item.images) {
            createPage(image.pageIndex);
            coreInfo.pages[image.pageIndex].images.add(image);
            image.newImage = true;
          }

        case .deletePage:
          // make sure we already have a (blank/otherwise) page at this index
          createPage(item.pageIndex - 1);

          // insert the page at the correct index
          coreInfo.pages.insert(item.pageIndex, item.page!);

          // fix the page indices of all pages after this one
          for (int i = item.pageIndex + 1; i < coreInfo.pages.length; ++i) {
            final page = coreInfo.pages[i];
            page.updatePageIndex(i);
          }

        case .insertPage:
          // remove the page that was added, wherever it has moved to since
          final at = coreInfo.pages.indexOf(item.page!);
          final index = at >= 0 ? at : item.pageIndex;
          coreInfo.pages.removeAt(index);

          // fix the page indices of all pages after this one
          for (int i = index; i < coreInfo.pages.length; ++i) {
            final page = coreInfo.pages[i];
            page.updatePageIndex(i);
          }

        case .deletePages:
          // make sure we already have a (blank/otherwise) page at this index
          createPage(item.pageIndex - 1);
          coreInfo.pages.insertAll(item.pageIndex, item.pages);
          for (var i = item.pageIndex; i < coreInfo.pages.length; ++i) {
            coreInfo.pages[i].updatePageIndex(i);
          }

        case .insertPages:
          coreInfo.pages.removeRange(
            item.pageIndex,
            item.pageIndex + item.pages.length,
          );
          for (var i = item.pageIndex; i < coreInfo.pages.length; ++i) {
            coreInfo.pages[i].updatePageIndex(i);
          }

        case .move:
          for (final stroke in item.strokes) {
            stroke.shift(Offset(-item.offset!.left, -item.offset!.top));
            if (item.pageIndex != item.pageIndexStart) {
              moveStrokeToPage(stroke, item.pageIndex, item.pageIndexStart!);
            }
          }
          final select = Select.current;
          if (select.doneSelecting && select.selectResult.owner == this) {
            select.selectResult.path = select.selectResult.path.shift(
              Offset(-item.offset!.left, -item.offset!.top),
            );
            if (item.pageIndex != item.pageIndexStart) {
              select.selectResult.pageIndexStart = item.pageIndexStart!;
              select.selectResult.pageIndex = item.pageIndexStart!;
            }
            _fitSelectionBox(select);
          }
          for (final image in item.images) {
            image.dstRect = .fromLTRB(
              image.dstRect.left - item.offset!.left,
              image.dstRect.top - item.offset!.top,
              image.dstRect.right - item.offset!.right,
              image.dstRect.bottom - item.offset!.bottom,
            );
            if (item.pageIndex != item.pageIndexStart) {
              moveImageToPage(image, item.pageIndex, item.pageIndexStart!);
            }
          }

        case .quillChange:
          final quill = coreInfo.pages[item.pageIndex].quill;
          quill.controller.undo();

        case .quillUndoneChange:
          final quill = coreInfo.pages[item.pageIndex].quill;
          quill.controller.redo();

        case .changeColor:
          for (final stroke in item.strokes) {
            stroke.color = item.colorChange![stroke]!.previous;
          }

        case .backgroundPattern:
          coreInfo.backgroundPattern = item.backgroundPatternChange!.previous;

        case .pagePattern:
          // The page itself, wherever it has moved to since.
          item.page!.pattern = item.pagePatternChange!.previous;

        case .backgroundImage:
          _swapBackground(item.page!, item.backgroundImageChange!.previous);

        case .replaceImage:
          for (var i = 0; i < item.images.length; ++i) {
            _swapImage(item.replacementImages[i], item.images[i]);
          }

        case .transform:
          _swapStrokes(item.replacementStrokes, item.strokes);
          for (final MapEntry(key: image, value: change)
              in item.imageRectChange!.entries) {
            image.dstRect = change.previous;
          }
          for (final MapEntry(key: image, value: change)
              in (item.imageRotationChange ?? const {}).entries) {
            image.rotation = change.previous;
          }

        case .imageSetting:
          for (final MapEntry(key: image, value: change)
              in item.imageSettingChange!.entries) {
            item.imageSetting!.set(image, change.previous);
          }

        case .reshapePage:
          _reshapePage(_reversedPageReshape(item));
      }

      if (item.type != .move) {
        SelectLasso.currentSelect.unselect();
        SelectBox.currentSelect.unselect();
      }
    });

    autosaveAfterDelay();
  }

  void redo() {
    if (!history.canRedo) return;
    final item = history.redo();

    switch (item.type) {
      case .draw:
        undo(item.copyWith(type: .erase));
      case .erase:
        undo(item.copyWith(type: .draw));
      case .eraseArea:
        for (final stroke in item.strokes) {
          coreInfo.pages[stroke.pageIndex].strokes.remove(stroke);
        }
        for (final stroke in item.replacementStrokes) {
          createPage(stroke.pageIndex);
          coreInfo.pages[stroke.pageIndex].insertStroke(stroke);
        }
      case .deletePage:
        undo(item.copyWith(type: .insertPage));
      case .insertPage:
        undo(item.copyWith(type: .deletePage));
      case .deletePages:
        undo(item.copyWith(type: .insertPages));
      case .insertPages:
        undo(item.copyWith(type: .deletePages));
      case .move:
        undo(
          item.copyWith(
            pageIndex: item.pageIndexStart,
            pageIndexStart: item.pageIndex,
            offset: .fromLTRB(
              -item.offset!.left,
              -item.offset!.top,
              -item.offset!.right,
              -item.offset!.bottom,
            ),
          ),
        );
      case .quillChange:
        undo(item.copyWith(type: .quillUndoneChange));
      case .quillUndoneChange: // this will never happen
        throw Exception('history should not contain quillUndoneChange items');
      case .changeColor:
        undo(
          item.copyWith(
            colorChange: item.colorChange!.map(
              (key, value) => MapEntry(key, value.reverse()),
            ),
          ),
        );
      case .backgroundPattern:
        undo(
          item.copyWith(
            backgroundPatternChange: item.backgroundPatternChange!.reverse(),
          ),
        );
      case .pagePattern:
        undo(
          item.copyWith(pagePatternChange: item.pagePatternChange!.reverse()),
        );
      case .backgroundImage:
        undo(
          item.copyWith(
            backgroundImageChange: item.backgroundImageChange!.reverse(),
          ),
        );
      case .replaceImage:
        undo(
          item.copyWith(
            images: item.replacementImages,
            replacementImages: item.images,
          ),
        );
      case .transform:
        undo(
          item.copyWith(
            strokes: item.replacementStrokes,
            replacementStrokes: item.strokes,
            imageRectChange: item.imageRectChange!.map(
              (image, change) => MapEntry(image, change.reverse()),
            ),
            imageRotationChange: item.imageRotationChange?.map(
              (image, change) => MapEntry(image, change.reverse()),
            ),
          ),
        );
      case .imageSetting:
        undo(
          item.copyWith(
            imageSettingChange: item.imageSettingChange!.map(
              (image, change) => MapEntry(image, change.reverse()),
            ),
          ),
        );
      case .reshapePage:
        undo(_reversedPageReshape(item));
    }
  }

  int? onWhichPageIsFocalPoint(Offset focalPoint) {
    for (int i = 0; i < coreInfo.pages.length; ++i) {
      if (coreInfo.pages[i].renderBox == null) continue;
      final pageBounds = Offset.zero & coreInfo.pages[i].size;
      if (pageBounds.contains(
        coreInfo.pages[i].renderBox!.globalToLocal(focalPoint),
      ))
        return i;
    }
    return null;
  }

  /// The page that a gesture or tap at [focalPoint] is for: the page of the
  /// current selection if it's on one of the selection's handles (which can
  /// stick out past the page, e.g. the move handle below it), otherwise the
  /// page under it (see [onWhichPageIsFocalPoint]).
  int? pageForGestureAt(Offset focalPoint) =>
      _selectionHandlePageAt(focalPoint) ?? onWhichPageIsFocalPoint(focalPoint);

  /// The page of the current selection, if [focalPoint] is on one of its
  /// box's or shape's handles.
  int? _selectionHandlePageAt(Offset focalPoint) {
    final select = currentTool;
    if (select is! Select || !select.doneSelecting) return null;
    final result = select.selectResult;
    if (result.owner != this) return null;
    final pageIndex = result.pageIndex;
    if (pageIndex < 0 || pageIndex >= coreInfo.pages.length) return null;
    final page = coreInfo.pages[pageIndex];
    final renderBox = page.renderBox;
    if (renderBox == null) return null;
    final position = renderBox.globalToLocal(focalPoint);
    final pixel = 1 / _screenScaleOf(page);
    final onBox = result.box?.copyWith(pixel: pixel).handleAt(position);
    final onShape = switch (result.shape) {
      final shape? => ShapeHandles(
        shape: shape,
        pixel: pixel,
      ).handleAt(position),
      null => null,
    };
    return onBox != null || onShape != null ? pageIndex : null;
  }

  /// The position of the previous draw gesture event.
  /// Used to move a selection.
  Offset previousPosition = .zero;

  /// The total offset of the current move gesture.
  /// Used to record a move in the history.
  Offset moveOffset = .zero;

  var isHovering = true;
  int? dragPageIndex;
  PointerDeviceKind? currentPointerKind;
  double? currentPressure;
  bool isDrawGesture(ScaleStartDetails details) {
    if (coreInfo.readOnly) return false;
    if (widget.embedding case final embedding? when !embedding.writable) {
      return false;
    }

    _lastSeenPointerCountTimer?.cancel();
    if (lastSeenPointerCount >= 2) {
      // was a zoom gesture, ignore
      lastSeenPointerCount = lastSeenPointerCount;
      return false;
    } else if (details.pointerCount >= 2) {
      // is a zoom gesture, remove accidental stroke
      if (lastSeenPointerCount == 1 &&
          stows.editorFingerDrawing.value &&
          (currentTool is Pen || currentTool is Eraser)) {
        final item = history.removeAccidentalStroke(
          before: _historyBeforeStroke,
        );
        if (item != null) undo(item);
      }
      lastSeenPointerCount = details.pointerCount;
      return false;
    } else {
      // is a stroke
      lastSeenPointerCount = details.pointerCount;
      _historyBeforeStroke = history.lastChange;
    }

    if (_pickingColor.value) {
      // Any pointer picks a colour, also a finger that doesn't draw.
      dragPageIndex = pageForGestureAt(details.focalPoint);
      return dragPageIndex != null;
    }

    if (currentTool == Tool.textEditing) return false;

    if (!stows.editorFingerDrawing.value &&
        currentPointerKind != .stylus &&
        currentPointerKind != .invertedStylus &&
        currentPressure == null) {
      log.fine('Non-stylus found, rejected stroke');
      return false;
    }

    dragPageIndex = pageForGestureAt(details.focalPoint);
    return dragPageIndex != null;
  }

  static const changePageThreshold = 50.0;

  /// [offset] cut short so [bounds] moved by it keeps some of itself on a
  /// page of [pageSize] (see [CanvasImage.keptOnPage]), but free to go past
  /// the top or bottom if there's a page above ([pageAbove]) or below
  /// ([pageBelow]) to go onto.
  @visibleForTesting
  static Offset keptOnPage(
    Rect bounds,
    Offset offset,
    Size pageSize, {
    required bool pageAbove,
    required bool pageBelow,
  }) {
    final moved = bounds.shift(offset);
    final kept = CanvasImage.keptOnPage(moved, pageSize);
    final freeUp = pageAbove && moved.top < kept.top;
    final freeDown = pageBelow && moved.top > kept.top;
    return Offset(
      kept.left - bounds.left,
      freeUp || freeDown ? offset.dy : kept.top - bounds.top,
    );
  }

  /// Outlines the eraser on [page] at [center], or hides it if null.
  void _setEraserOutline(EditorPage page, Offset? center) {
    page.eraserOutline = center == null
        ? null
        : (center: center, radius: (currentTool as Eraser).size);
    page.redrawStrokes();
  }

  /// [globalPosition] moved onto [_rulerSnap], if the pen is against the
  /// ruler, so that the stroke runs along it and touches it.
  Offset _alongRuler(Offset globalPosition, EditorPage page) {
    final snap = _rulerSnap;
    if (snap == null) return globalPosition;
    final halfWidth =
        (currentTool as Pen).options.size / 2 * _screenScaleOf(page);
    return snap.project(globalPosition, gap: halfWidth);
  }

  void onDrawStart(ScaleStartDetails details) {
    _shortcutTarget = this;
    _showHoverOutline(null);
    if (details.sourceTimeStamp case final time?) {
      _recentDrawStarts.add((time: time, historyLength: history.length));
      if (_recentDrawStarts.length > _recentDrawStartsKept) {
        _recentDrawStarts.removeAt(0);
      }
    }
    // The shape preview updates the editor being drawn in.
    Pen.onDetectedShapeChanged = _setState;
    Pen.onHeldStill = _showHeldStill;
    final page = coreInfo.pages[dragPageIndex!];
    if (_pickingColor.value) {
      // Previews the colour under the pointer, taken when it's lifted
      // (see [onDrawEnd]); draws nothing.
      _startColorPick(page, details.focalPoint, details.kind);
      return;
    }
    _rulerSnap = currentTool is Pen && !_drawingInZoomWindow
        ? ruler.snapFor(details.focalPoint)
        : null;
    final position = page.renderBox!.globalToLocal(
      currentTool is Select
          // What's grabbed is where it was pressed (see
          // [CanvasGestureDetectorState.pressPosition]): e.g. the middle of
          // a selection too small to grab past its handles.
          ? _canvasGestureDetectorKey.currentState?.pressPosition ??
                details.focalPoint
          : _alongRuler(details.focalPoint, page),
    );
    history.canRedo = false;

    if (currentTool is Pen) {
      (currentTool as Pen).onDragStart(
        position,
        page,
        dragPageIndex!,
        currentPressure,
      );
    } else if (currentTool is Eraser) {
      _setEraserOutline(page, position);
      for (final stroke in (currentTool as Eraser).checkForOverlappingStrokes(
        position,
        page.strokes,
      )) {
        page.strokes.remove(stroke);
      }
      removeExcessPages();
    } else if (currentTool is SelectLasso || currentTool is SelectBox) {
      final Select select = currentTool as Select;
      final result = select.selectResult;
      final selectedHere =
          select.doneSelecting &&
          result.owner == this &&
          result.pageIndex == dragPageIndex!;
      final pixel = 1 / _screenScaleOf(page);
      final box = selectedHere ? result.box?.copyWith(pixel: pixel) : null;
      final boxHandle = box?.handleAt(position);
      final shapeHandles = switch (result.shape) {
        final shape? when selectedHere => ShapeHandles(
          shape: shape,
          pixel: pixel,
        ),
        _ => null,
      };
      final shapeHandle = shapeHandles?.handleAt(position);
      if (shapeHandle != null &&
          (boxHandle == null ||
              shapeHandle.$2 <=
                  (box!.handlePosition(boxHandle) - position).distance)) {
        // reshape in onDrawUpdate
        _selectionChange = _SelectionChange(
          select,
          shapeHandles: shapeHandles,
          shapeHandle: shapeHandle.$1,
          start: position,
        );
      } else if (boxHandle == .move) {
        // drag selection in onDrawUpdate, like dragging it inside
      } else if (boxHandle case final handle?) {
        // resize or rotate in onDrawUpdate
        _selectionChange = _SelectionChange(
          select,
          handle: handle,
          box: box,
          start: position,
        );
      } else if (selectedHere &&
          (result.path.contains(position) ||
              (box?.rect.contains(position) ?? false))) {
        // drag selection in onDrawUpdate
      } else {
        select.onDragStart(position, dragPageIndex!);
        select.selectResult.owner = this;
        history.canRedo = true; // selection doesn't affect history
      }
    } else if (currentTool is LaserPointer) {
      (currentTool as LaserPointer).onDragStart(position, page, dragPageIndex!);
    }

    previousPosition = position;
    moveOffset = .zero;

    if (currentTool is! SelectLasso) {
      SelectLasso.currentSelect.unselect();
    }
    if (currentTool is! SelectBox) {
      SelectBox.currentSelect.unselect();
    }

    // setState to let canvas know about currentStroke
    setState(() {});
  }

  void onDrawUpdate(ScaleUpdateDetails details) {
    if (dragPageIndex == null) {
      return;
    }
    final page = coreInfo.pages[dragPageIndex!];
    if (_colorPick case final pick?) {
      pick.position = page.renderBox!.globalToLocal(details.focalPoint);
      _pickPointer.value = details.focalPoint;
      _previewPickedColor();
      return;
    }
    if (currentTool is Pen && !_drawingInZoomWindow) {
      _rulerSnap = ruler.snapFor(details.focalPoint, current: _rulerSnap);
    }
    Offset position = page.renderBox!.globalToLocal(
      _alongRuler(details.focalPoint, page),
    );
    Offset offset = position - previousPosition;

    if (currentTool is Pen) {
      (currentTool as Pen).onDragUpdate(position, currentPressure);
      _showScribbleErasing(currentTool as Pen, page);
      page.redrawStrokes();
    } else if (currentTool is Eraser) {
      for (final stroke in (currentTool as Eraser).checkForOverlappingStrokes(
        position,
        page.strokes,
      )) {
        page.strokes.remove(stroke);
      }
      _setEraserOutline(page, position);
      removeExcessPages();
    } else if (_selectionChange case final change?
        when change.shapeHandle != null) {
      _reshapeSelection(change, page, details.focalPoint, position);
    } else if (_selectionChange case final change? when change.handle != null) {
      change.update(
        page,
        change.box!.drag(change.handle!, change.start!, position),
      );
    } else if (currentTool is SelectLasso || currentTool is SelectBox) {
      final Select select = currentTool as Select;
      if (select.doneSelecting) {
        // Between -1 and 1
        int pageOffset = 0;
        // The selection's middle, moved with the finger: once it's past the
        // middle of the gap between pages, it's on the next page.
        final selected =
            select.selectResult.box?.rect ??
            select.selectResult.path.getBounds();
        // Some of it stays on the page, unless it's going onto another.
        offset = keptOnPage(
          // What's selected, not its box's margin.
          SelectionBox.boundsOf(
                select.selectResult.strokes,
                select.selectResult.images,
              ) ??
              selected,
          offset,
          page.size,
          pageAbove: select.selectResult.pageIndex > 0,
          pageBelow: select.selectResult.pageIndex < coreInfo.pages.length - 1,
        );
        final selectionY = selected.center.dy + offset.dy;
        if (selectionY > page.size.height + changePageThreshold / 2) {
          // Selection is dragged past the bottom of the original page
          if (coreInfo.pages.length > select.selectResult.pageIndex + 1) {
            offset = Offset(
              offset.dx,
              offset.dy - (page.size.height + changePageThreshold),
            );
            pageOffset = 1;
          }
        } else if (selectionY < -changePageThreshold / 2) {
          // Selection is dragged past the top of the original page
          if (select.selectResult.pageIndex > 0) {
            offset = Offset(
              offset.dx,
              offset.dy + (page.size.height + changePageThreshold),
            );
            pageOffset = -1;
          }
        }
        for (final stroke in select.selectResult.strokes) {
          stroke.shift(offset);
        }
        for (final image in select.selectResult.images) {
          image.dstRect = image.dstRect.shift(offset);
        }
        select.selectResult.path = select.selectResult.path.shift(offset);
        if (select.selectResult.box case final box?) {
          select.selectResult.box = box.copyWith(rect: box.rect.shift(offset));
        }

        if (pageOffset != 0) {
          offset = position - previousPosition;
          selectionOffsetPage(pageOffset);
          // The selection's new page (the finger may be off it, e.g. on
          // the move handle below it).
          dragPageIndex = select.selectResult.pageIndex;
          final pageNew = coreInfo.pages[dragPageIndex!];
          // Recalculate position according new drag page
          position = pageNew.renderBox!.globalToLocal(details.focalPoint);
          // Recalculate the offset as if the selection were always moving to one page. Important for undo/redo
          offset = Offset(
            offset.dx,
            offset.dy - pageOffset * (page.size.height + changePageThreshold),
          );
          pageNew.redrawStrokes();
        }
      } else {
        select.onDragUpdate(position);
      }
      page.redrawStrokes();
    } else if (currentTool is LaserPointer) {
      (currentTool as LaserPointer).onDragUpdate(position);
      page.redrawStrokes();
    }
    previousPosition = position;
    moveOffset += offset;
  }

  bool moveStrokeToPage(Stroke stroke, int pageIndexOrig, int pageIndexDest) {
    if (pageIndexOrig == pageIndexDest ||
        pageIndexOrig == -1 ||
        pageIndexDest == -1) {
      return false;
    }
    if (pageIndexOrig < 0 || pageIndexOrig > coreInfo.pages.length - 1) {
      return false;
    }
    if (pageIndexDest < 0 || pageIndexDest > coreInfo.pages.length - 1) {
      return false;
    }
    final pageOrig = coreInfo.pages[pageIndexOrig];
    final pageDest = coreInfo.pages[pageIndexDest];

    pageOrig.strokes.remove(stroke);
    stroke.pageIndex = pageIndexDest;
    stroke.page = pageDest;
    pageDest.insertStroke(stroke);
    return true;
  }

  bool moveImageToPage(
    EditorImage image,
    int pageIndexOrig,
    int pageIndexDest,
  ) {
    if (pageIndexOrig == pageIndexDest ||
        pageIndexOrig == -1 ||
        pageIndexDest == -1) {
      return false;
    }
    if (pageIndexOrig < 0 || pageIndexOrig > coreInfo.pages.length - 1) {
      return false;
    }
    if (pageIndexDest < 0 || pageIndexDest > coreInfo.pages.length - 1) {
      return false;
    }
    final pageOrig = coreInfo.pages[pageIndexOrig];
    final pageDest = coreInfo.pages[pageIndexDest];

    pageOrig.images.remove(image);
    image.pageIndex = pageIndexDest;
    image.pageSize = pageDest.size;
    pageDest.images.add(image);
    return true;
  }

  void selectionOffsetPage(int pageOffset) {
    Select select = currentTool as Select;
    final int oldPage = select.selectResult.pageIndex;
    final int newPage = select.selectResult.pageIndex + pageOffset;
    if (oldPage < 0 || oldPage > coreInfo.pages.length - 1) {
      return;
    }
    if (newPage < 0 || newPage > coreInfo.pages.length - 1) {
      return;
    }
    final strokes = select.selectResult.strokes;
    final images = select.selectResult.images;

    setState(() {
      for (Stroke stroke in strokes) {
        moveStrokeToPage(stroke, oldPage, newPage);
      }
      for (EditorImage image in images) {
        moveImageToPage(image, oldPage, newPage);
      }
      select.selectResult.pageIndex += pageOffset;
    });
  }

  /// The canvas on screen, in global coordinates.
  Rect? get _canvasArea {
    final box = _canvasGestureDetectorKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Shows the [zoomWindow] at the top left of the page in the middle of
  /// the screen, or hides it.
  void _toggleZoomWindow() {
    if (zoomWindow.visible) return zoomWindow.hide();
    final area = _canvasArea;
    if (area == null) return;
    final pageIndex =
        onWhichPageIsFocalPoint(area.center) ??
        coreInfo.pages.indexWhere((page) => page.renderBox != null);
    if (pageIndex == -1) return;
    final page = coreInfo.pages[pageIndex];
    final box = page.renderBox!;
    zoomWindow.show(
      pageIndex: pageIndex,
      pageSize: page.size,
      onScreen: Rect.fromPoints(
        box.globalToLocal(area.topLeft),
        box.globalToLocal(area.bottomRight),
      ).intersect(Offset.zero & page.size),
      lineHeight: coreInfo.patternOf(page).lineHeight.toDouble(),
    );
  }

  void _onZoomWindowChanged() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _keepZoomBoxOnScreen());
  }

  /// Scrolls the canvas so the zoom window's box is on screen.
  void _keepZoomBoxOnScreen() {
    if (!mounted || !zoomWindow.visible) return;
    final canvas = _canvasGestureDetectorKey.currentContext?.findRenderObject();
    final box = coreInfo.pages.elementAtOrNull(zoomWindow.pageIndex)?.renderBox;
    if (canvas is! RenderBox || !canvas.hasSize || box == null) return;
    // In the canvas's coordinates, which the transformation moves in.
    final area = Offset.zero & canvas.size;
    Offset onCanvas(Offset onPage) =>
        canvas.globalToLocal(box.localToGlobal(onPage));
    final rect = Rect.fromPoints(
      onCanvas(zoomWindow.rect.topLeft),
      onCanvas(zoomWindow.rect.bottomRight),
    );
    double into(double start, double end, double areaStart, double areaEnd) =>
        start < areaStart
        ? areaStart - start
        : end > areaEnd
        ? areaEnd - end
        : 0;
    final dx = into(rect.left, rect.right, area.left, area.right);
    final dy = into(rect.top, rect.bottom, area.top, area.bottom);
    if (dx == 0 && dy == 0) return;
    _transformationController.value =
        Matrix4.translationValues(dx, dy, 0) * _transformationController.value;
  }

  /// [main] with the [sideBySide] pane next to it (right, or below when the
  /// space is taller than wide), when something is open in it.
  Widget _withSideBySide(Widget main) {
    if (sideBySide.path == null) return main;
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth >= constraints.maxHeight;
        final length = horizontal
            ? constraints.maxWidth
            : constraints.maxHeight;
        final colorScheme = ColorScheme.of(context);
        return Flex(
          direction: horizontal ? Axis.horizontal : Axis.vertical,
          children: [
            Expanded(child: main),
            // The divider, dragged to share the space differently.
            MouseRegion(
              cursor: horizontal
                  ? SystemMouseCursors.resizeColumn
                  : SystemMouseCursors.resizeRow,
              child: GestureDetector(
                behavior: .opaque,
                onHorizontalDragUpdate: horizontal
                    ? (details) =>
                          sideBySide.fraction -= details.delta.dx / length
                    : null,
                onVerticalDragUpdate: horizontal
                    ? null
                    : (details) =>
                          sideBySide.fraction -= details.delta.dy / length,
                child: SizedBox(
                  width: horizontal ? _dividerThickness : null,
                  height: horizontal ? null : _dividerThickness,
                  child: Center(
                    child: ColoredBox(
                      color: colorScheme.outlineVariant,
                      child: SizedBox(
                        width: horizontal ? 1 : null,
                        height: horizontal ? null : 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: horizontal ? length * sideBySide.fraction : null,
              height: horizontal ? null : length * sideBySide.fraction,
              child: SideBySidePane(
                sideBySide: sideBySide,
                getTool: () => currentTool,
                setTool: (tool) => setState(() => currentTool = tool),
                changed: _setState,
              ),
            ),
          ],
        );
      },
    );
  }

  /// How wide the divider between side-by-side panes is to grab.
  static const _dividerThickness = kMinInteractiveDimension / 4;

  /// Lets the user pick a note to open side by side.
  Future<void> _openNoteSideBySide() async {
    final path = await showSearch(
      context: context,
      delegate: NotesSearchDelegate(FileManager.getAllFiles()),
    );
    if (path == null || !mounted) return;
    if (path == coreInfo.filePath) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(t.editor.sideBySide.alreadyOpen)));
      return;
    }
    sideBySide.openNote(path);
  }

  /// Lets the user pick a PDF file to open side by side.
  Future<void> _openPdfSideBySide() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (file?.path case final path?) sideBySide.openPdf(path);
  }

  /// [canvas] with the zoom window's panel below it, when it's shown.
  Widget _withZoomWindow(Widget canvas) => LayoutBuilder(
    builder: (context, constraints) => Column(
      children: [
        Expanded(child: canvas),
        if (zoomWindow.visible)
          SizedBox(
            height: constraints.maxHeight * zoomWindow.panelFraction,
            child: ZoomWindowPanel(
              zoomWindow: zoomWindow,
              coreInfo: coreInfo,
              currentStroke:
                  identical(
                    Pen.currentStroke?.page,
                    coreInfo.pages.elementAtOrNull(zoomWindow.pageIndex),
                  )
                  ? Pen.currentStroke
                  : null,
              onPointer: _onZoomWindowPointer,
              onResize: (dy) =>
                  zoomWindow.panelFraction -= dy / constraints.maxHeight,
            ),
          ),
      ],
    ),
  );

  /// Draws with a pointer in the zoom window's panel, at [onPage] on the
  /// box's page, like on the canvas; a stroke ending [inMargin] moves the box
  /// on (if it auto-advances).
  void _onZoomWindowPointer(PointerEvent event, Offset onPage, bool inMargin) {
    final pageIndex = zoomWindow.pageIndex;
    final box = coreInfo.pages.elementAtOrNull(pageIndex)?.renderBox;
    if (box == null) return;
    final global = box.localToGlobal(onPage);
    final isStylus =
        event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;

    // The stylus button switches to the eraser, as on the canvas.
    if (isStylus) {
      final pressed =
          event.buttons == kSecondaryButton ||
          event.kind == PointerDeviceKind.invertedStylus;
      if (event is PointerHoverEvent) {
        event.synthesized ? onHoveringEnd() : onHovering();
      }
      if (pressed != _zoomWindowStylusButton) {
        _zoomWindowStylusButton = pressed;
        onStylusButtonChanged(pressed);
      }
    }

    switch (event) {
      case PointerDownEvent():
        if (_zoomWindowPointer != null || coreInfo.readOnly) return;
        if (currentTool is! Pen && currentTool is! Eraser) return;
        if (!isStylus && !stows.editorFingerDrawing.value) return;
        _zoomWindowPointer = event.pointer;
        _drawingInZoomWindow = true;
        updatePointerData(event.kind, CanvasGestureDetector.pressureOf(event));
        dragPageIndex = pageIndex;
        onDrawStart(
          ScaleStartDetails(focalPoint: global, localFocalPoint: global),
        );
      case PointerMoveEvent() when event.pointer == _zoomWindowPointer:
        updatePointerData(event.kind, CanvasGestureDetector.pressureOf(event));
        onDrawUpdate(
          ScaleUpdateDetails(focalPoint: global, localFocalPoint: global),
        );
      case PointerUpEvent() || PointerCancelEvent()
          when event.pointer == _zoomWindowPointer:
        final wasPen = currentTool is Pen;
        onDrawEnd(ScaleEndDetails());
        updatePointerData(event.kind, null);
        _zoomWindowPointer = null;
        _drawingInZoomWindow = false;
        if (_zoomWindowStylusButton) {
          _zoomWindowStylusButton = false;
          onStylusButtonChanged(false);
        }
        if (event is PointerUpEvent &&
            wasPen &&
            inMargin &&
            zoomWindow.autoAdvance) {
          zoomWindow.forward(
            coreInfo.lineHeightOn(zoomWindow.pageIndex).toDouble(),
          );
        }
      default:
    }
  }

  /// The editor whose selection the toolbar's selection actions act on:
  /// this one, or the one side by side if the selection was made there.
  EditorState get _selectionOwner {
    final owner = switch (currentTool) {
      final Select select => select.selectResult.owner,
      _ => null,
    };
    return owner is EditorState && owner.mounted ? owner : this;
  }

  /// Lets this editor know when [image] is moved, deleted, replaced or
  /// changed.
  EditorImage _attachImage(EditorImage image) => image
    ..onMoveImage = onMoveImage
    ..onDeleteImage = onDeleteImage
    ..onMiscChange = autosaveAfterDelay
    ..onReplaceImage = onReplaceImage
    ..onSettingChange = _onImageSettingChange;

  /// Records pictures' [setting] going from [before] to what it is now (one
  /// undo step per drag of a slider), and saves.
  void _onImageSettingChange(
    ImageSetting setting,
    Map<EditorImage, double> before,
  ) {
    final changes = {
      for (final MapEntry(key: image, value: previous) in before.entries)
        if (setting.of(image) != previous)
          image: Change(previous: previous, current: setting.of(image)),
    };
    if (changes.isEmpty) return;
    history.recordChange(
      EditorHistoryItem(
        type: .imageSetting,
        pageIndex: changes.keys.first.pageIndex,
        strokes: const [],
        images: changes.keys.toList(),
        imageSetting: setting,
        imageSettingChange: changes,
      ),
    );
    autosaveAfterDelay();
  }

  /// Puts what's selected on [SelectionClipboard], to paste into any note,
  /// and a picture of it on the system clipboard; with [cut], also deletes
  /// it.
  @visibleForTesting
  Future<void> copySelection({bool cut = false}) async {
    final owner = _selectionOwner;
    if (owner != this) return owner.copySelection(cut: cut);
    final select = currentTool;
    if (select is! Select || !select.doneSelecting) return;
    final clip = await SelectionClipboard.of(
      select.selectResult.strokes,
      select.selectResult.images,
    );
    if (clip == null || !mounted) return;
    SelectionClipboard.current = clip;
    if (cut) _deleteSelection();
    unawaited(
      clip
          .putOnSystemClipboard(coreInfo)
          .catchError(
            (Object e) => log.warning('Picture not copied for other apps: $e'),
          ),
    );
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          cut ? t.editor.selectionBar.cutDone : t.editor.selectionBar.copied,
        ),
      ),
    );
  }

  /// Pastes [SelectionClipboard.current] in the middle of the view,
  /// selected.
  @visibleForTesting
  void pasteSelection() {
    final clip = SelectionClipboard.current;
    if (clip == null || coreInfo.readOnly) return;
    final (pageIndex, middle) = _middleOfView;
    createPage(pageIndex);
    final page = coreInfo.pages[pageIndex];
    final pasted = clip.pasteInto(coreInfo, pageIndex: pageIndex, at: middle);
    pasted.images.forEach(_attachImage);
    setState(() {
      pasted.strokes.forEach(page.insertStroke);
      page.images.addAll(pasted.images);
      final select = Select.current;
      currentTool = select;
      select.selectResult = SelectResult(
        pageIndex: pageIndex,
        strokes: pasted.strokes,
        images: pasted.images,
        path: Path()
          ..addRect(SelectionBox.boundsOf(pasted.strokes, pasted.images)!),
        pageIndexStart: pageIndex,
      )..owner = this;
      select.doneSelecting = true;
      _fitSelectionBox(select);
    });
    history.recordChange(
      EditorHistoryItem(
        type: .draw,
        pageIndex: pageIndex,
        strokes: pasted.strokes,
        images: pasted.images,
      ),
    );
    autosaveAfterDelay();
  }

  void _duplicateSelection() {
    final Select select = currentTool as Select;
    if (!select.doneSelecting) return;

    setState(() {
      final pageIndex = select.selectResult.pageIndex;
      final page = coreInfo.pages[pageIndex];
      final strokes = select.selectResult.strokes;
      final images = select.selectResult.images;

      const duplicationFeedbackOffset = Offset(25, -25);

      final List<Stroke> duplicatedStrokes = strokes.map((stroke) {
        return stroke.copy()..shift(duplicationFeedbackOffset);
      }).toList();

      final duplicatedImages = images.map((image) {
        return image.copy()
          ..id = coreInfo.nextImageId++
          ..dstRect = image.dstRect.shift(duplicationFeedbackOffset);
      }).toList();

      page.strokes.addAll(duplicatedStrokes);
      page.images.addAll(duplicatedImages);

      select.selectResult = select.selectResult.copyWith(
        strokes: duplicatedStrokes,
        images: duplicatedImages,
        path: select.selectResult.path.shift(duplicationFeedbackOffset),
      );
      _fitSelectionBox(select);

      history.recordChange(
        EditorHistoryItem(
          type: .draw,
          pageIndex: select.selectResult.pageIndex,
          strokes: duplicatedStrokes,
          images: duplicatedImages,
        ),
      );
      autosaveAfterDelay();
    });
  }

  /// What the selection can be divided as (see [Divisible]), if it can.
  /// Makes [image] [page]'s background, the one before going back to being
  /// a picture on it: one undo step.
  void _setAsBackground(EditorPage page, EditorImage? image) {
    final previous = page.backgroundImage;
    if (previous == image) return;
    setState(() => _swapBackground(page, image));
    history.recordChange(
      EditorHistoryItem(
        type: .backgroundImage,
        pageIndex: coreInfo.pages.indexOf(page),
        page: page,
        backgroundImageChange: Change(previous: previous, current: image),
        strokes: const [],
        images: const [],
      ),
    );
    autosaveAfterDelay();
  }

  /// Makes [image] (a picture on [page], or null for none) [page]'s
  /// background, and the one before a picture on it again.
  void _swapBackground(EditorPage page, EditorImage? image) {
    if (page.backgroundImage case final previous?) page.images.add(previous);
    if (image != null) page.images.remove(image);
    page.backgroundImage = image;
    // The background isn't moved as a selection.
    if (currentTool case final Select select
        when select.selectResult.images.contains(image)) {
      select.unselect();
    }
  }

  /// Opens the options of the selected picture (see
  /// [CanvasImage.showOptions]) if that's all that's selected, the settings
  /// of the selected pictures if there are several ([ImageSettingsDialog]); null
  /// if no pictures are, or strokes are too.
  VoidCallback? get _selectedImageOptions {
    final select = currentTool;
    if (select is! Select || !select.doneSelecting) return null;
    final result = select.selectResult;
    // Only for pictures alone.
    if (result.images.isEmpty || result.strokes.isNotEmpty) return null;
    // Several pictures: their settings, together.
    if (result.images.length != 1) {
      final images = result.images.toList();
      return () => showDialog<void>(
        context: context,
        builder: (context) =>
            ImageSettingsDialog(images: images, redraw: () => setState(() {})),
      );
    }
    final image = result.images.single;
    final page = coreInfo.pages[result.pageIndex];
    return () async {
      await CanvasImage.showOptions(
        context,
        filePath: coreInfo.filePath,
        image: image,
        redraw: () => setState(() {}),
        setAsBackground: (image) => _setAsBackground(page, image),
      );
      if (!mounted || !identical(select.selectResult, result)) return;
      // e.g. cropped or deleted there.
      setState(() {
        if (page.images.contains(image)) {
          _fitSelectionBox(select);
        } else {
          select.unselect();
        }
      });
    };
  }

  Divisible? get _divisibleSelection {
    if (currentTool case final Select select when select.doneSelecting) {
      return Divisible.of(
        select.selectResult.strokes,
        select.selectResult.images,
      );
    }
    return null;
  }

  /// How big what's repeated is (see [SelectionAdditions.repeatedSize]):
  /// the selection, or what it was before a repeat was shown.
  Size? get _repeatedSize {
    if (_additionBase case final base?) {
      return SelectionBox.boundsOf(base.strokes, base.images)?.size;
    }
    if (currentTool case final Select select when select.doneSelecting) {
      return SelectionBox.boundsOf(
        select.selectResult.strokes,
        select.selectResult.images,
      )?.size;
    }
    return null;
  }

  /// The selection before dividing or repeating it, while that's shown
  /// (see [SelectionAdditions]), and what was added for it.
  ({
    Select select,
    List<Stroke> strokes,
    List<EditorImage> images,
    Divisible? divisible,
  })?
  _additionBase;
  EditorHistoryItem? _addition;

  /// The selection as it was before [_addition], which is removed (with its
  /// undo step, if that's still the last).
  void _removeAddition() {
    final (base, addition) = (_additionBase, _addition);
    _addition = null;
    if (base == null || addition == null) return;
    if (!identical(history.lastChange, addition)) return;
    history.dropLast();
    final page = coreInfo.pages[addition.pageIndex];
    for (final stroke in addition.strokes) {
      page.strokes.remove(stroke);
    }
    for (final image in addition.images) {
      page.images.remove(image);
    }
    base.select.selectResult = base.select.selectResult.copyWith(
      strokes: base.strokes,
      images: base.images,
    );
    _fitSelectionBox(base.select);
    page.redrawStrokes();
  }

  /// Shows [strokes] and [images] added to the selection as it was when
  /// dividing or repeating started, instead of what was shown before.
  void _showAddition(
    List<Stroke> Function(List<Stroke> strokes, Divisible? divisible) strokes,
    List<EditorImage> Function(List<EditorImage> images) images,
  ) {
    if (coreInfo.readOnly) return;
    final Select select = currentTool as Select;
    if (!select.doneSelecting) return;
    setState(() {
      _removeAddition();
      final base = _additionBase ??= (
        select: select,
        strokes: select.selectResult.strokes,
        images: select.selectResult.images,
        divisible: Divisible.of(
          select.selectResult.strokes,
          select.selectResult.images,
        ),
      );
      final newStrokes = strokes(base.strokes, base.divisible);
      final newImages = images(base.images);
      if (newStrokes.isEmpty && newImages.isEmpty) return;
      final result = select.selectResult;
      final page = coreInfo.pages[result.pageIndex];
      for (final stroke in newStrokes) {
        stroke.pageIndex = result.pageIndex;
        page.insertStroke(stroke);
      }
      for (final image in newImages) {
        image.pageIndex = result.pageIndex;
        page.images.add(image);
      }
      select.selectResult = result.copyWith(
        strokes: [...base.strokes, ...newStrokes],
        images: [...base.images, ...newImages],
      );
      _fitSelectionBox(select);
      page.redrawStrokes();
      history.recordChange(
        _addition = EditorHistoryItem(
          type: .draw,
          pageIndex: result.pageIndex,
          strokes: newStrokes,
          images: newImages,
        ),
      );
      autosaveAfterDelay();
    });
  }

  late final _selectionAdditions = (
    previewDivide: (DivideOptions options) {
      // Where the parts meet along a [length], as fractions of it.
      List<double> fractions(int parts, double mm, double length) =>
          options.byLength
          ? Divisible.fractionsEvery(EditorPage.mmToExactUnits(mm), length)
          : Divisible.equalFractions(parts);
      _showAddition(
        (_, divisible) => switch (divisible) {
          final DivisibleLine line => line.strokesFor(
            line.marksAt(fractions(options.parts, options.partMm, line.length)),
          ),
          final DivisibleBox box => box.strokesFor(
            box.linesAt(
              columns: fractions(options.parts, options.partMm, box.width),
              rows: fractions(options.rows, options.rowMm, box.height),
            ),
          ),
          null => const [],
        },
        (_) => const [],
      );
    },
    previewRepeat: (RepeatOptions options) {
      List<Offset> offsets(List<Stroke> strokes, List<EditorImage> images) {
        final bounds = SelectionBox.boundsOf(strokes, images);
        if (bounds == null) return const [];
        return arrayOffsets(
          bounds: bounds,
          across: options.across,
          down: options.down,
          leftward: options.leftward,
          upward: options.upward,
          gap: EditorPage.mmToExactUnits(options.gapMm),
        );
      }

      _showAddition(
        (strokes, _) => [
          for (final offset in offsets(strokes, _additionBase!.images))
            for (final stroke in strokes) stroke.copy()..shift(offset),
        ],
        (images) => [
          for (final offset in offsets(_additionBase!.strokes, images))
            for (final image in images)
              image.copy()
                ..id = coreInfo.nextImageId++
                ..dstRect = image.dstRect.shift(offset),
        ],
      );
    },
    finish: ({required bool keep}) {
      if (!keep) setState(_removeAddition);
      _additionBase = null;
      _addition = null;
    },
  );

  void _deleteSelection() {
    final Select select = currentTool as Select;
    if (!select.doneSelecting) {
      return;
    }

    setState(() {
      final pageIndex = select.selectResult.pageIndex;
      final page = coreInfo.pages[pageIndex];
      final strokes = select.selectResult.strokes;
      final images = select.selectResult.images;

      for (final stroke in strokes) {
        page.strokes.remove(stroke);
      }
      for (final image in images) {
        page.images.remove(image);
      }

      select.unselect();

      history.recordChange(
        EditorHistoryItem(
          type: .erase,
          // Not from the strokes: a selection can be only pictures.
          pageIndex: pageIndex,
          strokes: strokes,
          images: images,
        ),
      );
      autosaveAfterDelay();
    });
  }

  /// Changes the colour of the selected strokes to [color].
  void _recolorSelection(Color color) {
    final Select select = currentTool as Select;
    if (!select.doneSelecting) return;
    // Only strokes have a colour (a selection can be only pictures).
    if (select.selectResult.strokes.isEmpty) return;
    setState(() {
      final strokes = select.selectResult.strokes;

      final colorChange = <Stroke, Change<Color>>{};
      for (final stroke in strokes) {
        // Each stroke keeps its own opacity (e.g. highlighter's).
        final newColor = color.withValues(alpha: stroke.color.a);
        colorChange[stroke] = Change(previous: stroke.color, current: newColor);
        stroke.color = newColor;
      }

      history.recordChange(
        EditorHistoryItem(
          type: .changeColor,
          pageIndex: select.selectResult.pageIndex,
          strokes: strokes,
          colorChange: colorChange,
          images: [],
        ),
      );
      autosaveAfterDelay();
    });
  }

  /// The tape on [page] at [point], if any (the top one).
  static Stroke? _tapeAt(EditorPage page, Offset point) => page.strokes
      .where((stroke) => stroke.isTape && stroke.lowQualityPath.contains(point))
      .lastOrNull;

  /// Tapping tape (with anything) shows what's under it, or hides it again.
  /// Otherwise, a selection tool selects what's tapped (see [_tapSelect]).
  void _onTap(PointerDeviceKind kind, Offset position) {
    // After the tap's own gesture, which may have drawn a dot (see
    // [onDrawEnd]).
    scheduleMicrotask(() {
      if (!mounted) return;
      final pageIndex = pageForGestureAt(position);
      if (pageIndex == null) return;
      final page = coreInfo.pages[pageIndex];
      if (currentTool case final Fill fill) {
        _fillAt(fill, pageIndex, page.renderBox!.globalToLocal(position));
        return;
      }
      if (_tapAnchor(page, position)) return;
      final tape = _tapeAt(page, page.renderBox!.globalToLocal(position));
      if (tape == null) {
        _tapSelect(pageIndex, position);
        return;
      }
      tape.tapeRevealed = !tape.tapeRevealed;
      page.redrawStrokes();
    });
  }

  /// Fills the closed shape around [position] on page [pageIndex] with
  /// [fill], or takes its fill away (see [Fill.filled]): one undo step.
  void _fillAt(Fill fill, int pageIndex, Offset position) {
    final page = coreInfo.pages[pageIndex];
    final shape = Fill.shapeAt(page, position);
    if (shape == null) return;
    final filled = fill.filled(shape);
    _swapStrokes([shape], [filled]);
    history.recordChange(
      EditorHistoryItem(
        type: .transform,
        pageIndex: pageIndex,
        strokes: [shape],
        replacementStrokes: [filled],
        images: [],
        imageRectChange: {},
      ),
    );
    autosaveAfterDelay();
    setState(() {});
  }

  /// When recent drawing gestures started (as pointer event time stamps)
  /// and how much there was to undo then, so a double tap can take back
  /// what its taps did (see [_onDoubleTap]).
  final _recentDrawStarts = <({Duration time, int historyLength})>[];

  /// How many [_recentDrawStarts] are kept: a double tap is two gestures.
  static const _recentDrawStartsKept = 2;

  /// Switches to the eraser, or back, if [kind] double-tapping does so (see
  /// [Stows.doubleTapToErase]), taking back what the taps (starting [since])
  /// drew or erased. Not on tape at [position], whose taps open and close it
  /// (see [_onTap]), nor on a selected shape's anchor (see [_tapAnchor]).
  void _onDoubleTap(PointerDeviceKind kind, Offset position, Duration since) {
    if (!DoubleTapToErase.fromJson(stows.doubleTapToErase.value)
        .accepts(kind)) {
      return;
    }
    if (pageForGestureAt(position) case final pageIndex?) {
      final page = coreInfo.pages[pageIndex];
      if (_tapeAt(page, page.renderBox!.globalToLocal(position)) != null) {
        return;
      }
      // Taps on a selected shape's anchors open their menus instead.
      if (_anchorAt(page, position) != null) return;
    }
    // The gesture of the second tap may end after this.
    scheduleMicrotask(() {
      if (!mounted) return;
      final firstTap = _recentDrawStarts
          .where((start) => start.time >= since)
          .firstOrNull;
      if (firstTap != null) {
        while (history.length > firstTap.historyLength) {
          undo(history.dropLast());
        }
      }
      _recentDrawStarts.clear();
      setState(() {
        currentTool = currentTool is Eraser
            ? _lastNonEraserTool
            : Eraser.currentEraser;
      });
    });
  }

  /// A resize, rotation, reshape or thickness change of the selection in
  /// progress.
  _SelectionChange? _selectionChange;

  /// Reshapes the selected shape by dragging [change]'s handle to
  /// [position] on [page] ([globalPosition] on screen): along the ruler
  /// when it's against it, else snapped to other anchors and angles (see
  /// [ShapeHandles.drag]).
  void _reshapeSelection(
    _SelectionChange change,
    EditorPage page,
    Offset globalPosition,
    Offset position,
  ) {
    final selected = change.select.selectResult.strokes;
    final handles = change.shapeHandles!, handle = change.shapeHandle!;
    final start = change.start!;
    // Not until the pen has moved further than a tap may (see
    // [CanvasGestureDetector.onTap]), so a gesture is either a tap, which
    // opens the anchor's menu (see [_tapAnchor]), or a reshape, never both.
    if (!change.reshaping) {
      if ((position - start).distance * _screenScaleOf(page) <= kTouchSlop) {
        return;
      }
      change.reshaping = true;
    }
    // The handle moves with the pen, wherever on it it was grabbed.
    position += handles.positionOf(handle) - start;
    final snap = change.rulerSnap = ruler.snapFor(
      page.renderBox!.localToGlobal(position),
      current: change.rulerSnap,
    );
    if (snap != null) {
      final halfWidth =
          change.strokes.single.options.size / 2 * _screenScaleOf(page);
      position = page.renderBox!.globalToLocal(
        snap.project(page.renderBox!.localToGlobal(position), gap: halfWidth),
      );
    }
    final (shape, _) = handles.drag(
      handle,
      position,
      targets: [
        for (final stroke in page.strokes)
          if (!selected.contains(stroke)) ...?StrokeShape.of(stroke)?.anchors,
      ],
      snapped: snap != null,
    );
    change.reshape(page, shape);
  }

  /// With a selection tool, tapping a stroke or image (at [globalPosition]
  /// on page [pageIndex]) selects it, unless it's on what's selected already
  /// (its box or handles, which a drag there moves or changes); tapping
  /// nothing unselects.
  void _tapSelect(int pageIndex, Offset globalPosition) {
    final select = currentTool;
    if (select is! Select) return;
    final page = coreInfo.pages[pageIndex];
    final position = page.renderBox!.globalToLocal(globalPosition);
    final result = select.selectResult;
    final box = result.box?.copyWith(pixel: 1 / _screenScaleOf(page));
    if (select.doneSelecting &&
        result.owner == this &&
        result.pageIndex == pageIndex &&
        box != null &&
        (box.rect.contains(position) || box.handleAt(position) != null)) {
      return;
    }
    setState(() {
      final selected = select.selectAt(
        position,
        pageIndex,
        page.strokes,
        page.images,
        reach: SelectionBox.grabRadius / _screenScaleOf(page),
      );
      if (!selected) {
        select.unselect();
        return;
      }
      select.selectResult.owner = this;
      _fitSelectionBox(select);
    });
  }

  /// The selected shape (on [page]) and the index of its anchor at
  /// [globalPosition], if there is one there.
  (Select, PathShape, int)? _anchorAt(EditorPage page, Offset globalPosition) {
    final select = currentTool;
    if (select is! Select || !select.doneSelecting) return null;
    final result = select.selectResult;
    if (result.owner != this || page != coreInfo.pages[result.pageIndex]) {
      return null;
    }
    final shape = result.shape;
    if (shape is! PathShape) return null;
    final handle = ShapeHandles(
      shape: shape,
      pixel: 1 / _screenScaleOf(page),
    ).handleAt(page.renderBox!.globalToLocal(globalPosition))?.$1;
    if (handle == null || handle.middle) return null;
    return (select, shape, handle.index);
  }

  /// If [globalPosition] is on an anchor of the selected shape (on [page]),
  /// opens a menu of what can be done with it (see [_AnchorAction]) and
  /// returns true.
  bool _tapAnchor(EditorPage page, Offset globalPosition) {
    final anchor = _anchorAt(page, globalPosition);
    if (anchor == null) return false;
    final (select, shape, index) = anchor;
    final result = select.selectResult;

    final actions = [
      if (shape.canBeSmooth(index) && shape.points[index].smooth)
        _AnchorAction.corner
      else if (shape.canBeSmooth(index))
        _AnchorAction.smooth,
      if (shape.canRemoveAnchor) _AnchorAction.delete,
    ];
    if (actions.isEmpty) return false;

    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final onScreen = overlay.globalToLocal(
      page.renderBox!.localToGlobal(shape.points[index].position),
    );
    showMenu<_AnchorAction>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromCircle(center: onScreen, radius: SelectionBox.grabRadius),
        Offset.zero & overlay.size,
      ),
      items: [
        for (final action in actions)
          PopupMenuItem(value: action, child: Text(action.label)),
      ],
    ).then((action) {
      if (action == null || !mounted || !select.doneSelecting) return;
      if (select.selectResult != result || result.shape != shape) return;
      final change = _SelectionChange(select);
      setState(() {
        change.reshape(page, switch (action) {
          .corner => shape.withSmooth(index, false),
          .smooth => shape.withSmooth(index, true),
          .delete => shape.withoutAnchor(index),
        });
        _finishSelectionChange(change);
      });
      autosaveAfterDelay();
    });
    return true;
  }

  /// How many screen pixels a unit of [page] takes up (the zoom times how
  /// much the page is scaled to fit), or the zoom if it isn't laid out.
  double _screenScaleOf(EditorPage page) {
    final box = page.renderBox;
    if (box == null) return _transformationController.value.approxScale;
    return (box.localToGlobal(const Offset(1, 0)) - box.localToGlobal(.zero))
        .distance;
  }

  /// Fits [select]'s box (see [SelectionBox]) to what's selected now.
  void _fitSelectionBox(Select select) {
    final result = select.selectResult;
    final rect = select.doneSelecting
        ? SelectionBox.boundsOf(result.strokes, result.images)
        : null;
    if (rect == null) {
      result.box = null;
      return;
    }
    final pixel = 1 / _screenScaleOf(coreInfo.pages[result.pageIndex]);
    result.box = SelectionBox(
      rect: rect.inflate(SelectionBox.margin * pixel),
      pixel: pixel,
    );
  }

  /// Records [change] for undo, or puts the selection back as it was if it
  /// changed nothing, and fits the box to the result.
  void _finishSelectionChange(_SelectionChange change) {
    final result = change.select.selectResult;
    final page = coreInfo.pages[result.pageIndex];
    if (change.isUnchanged) {
      change.revert(page);
    } else {
      history.recordChange(
        EditorHistoryItem(
          type: .transform,
          pageIndex: result.pageIndex,
          strokes: change.strokes,
          replacementStrokes: List.of(result.strokes),
          images: change.imageRects.keys.toList(),
          imageRectChange: {
            for (final MapEntry(key: image, value: rect)
                in change.imageRects.entries)
              image: Change(previous: rect, current: image.dstRect),
          },
          imageRotationChange: {
            for (final MapEntry(key: image, value: rotation)
                in change.imageRotations.entries)
              image: Change(previous: rotation, current: image.rotation),
          },
        ),
      );
    }
    _fitSelectionBox(change.select);
  }

  /// How far what's selected is turned from how it was drawn or added, in
  /// degrees (-180 to 180): the first stroke's, else the first picture's
  /// (see [Stroke.rotation] and [EditorImage.rotation]). Null with nothing
  /// selected.
  double? get selectionRotation {
    final select = currentTool;
    if (select is! Select || !select.doneSelecting) return null;
    final result = select.selectResult;
    final radians =
        result.strokes.firstOrNull?.rotation ??
        result.images.firstOrNull?.rotation;
    if (radians == null) return null;
    return _normalizedDegrees(radians * 180 / pi);
  }

  /// [degrees] as the same turn from -180 (excluded) to 180.
  static double _normalizedDegrees(double degrees) {
    final turned = degrees % 360;
    return turned > 180 ? turned - 360 : turned;
  }

  /// Turns what's selected around its middle so [selectionRotation] is
  /// [degrees], as one change to undo.
  @visibleForTesting
  void rotateSelectionTo(double degrees) {
    final select = currentTool;
    final current = selectionRotation;
    if (select is! Select || current == null) return;
    final by = _normalizedDegrees(degrees - current);
    if (by == 0) return;
    final result = select.selectResult;
    // Around the average of its points and pictures' middles, which turning
    // doesn't move (unlike its box's middle), so turns add up exactly and
    // turning back puts it where it was.
    final points = [
      for (final stroke in result.strokes)
        ...stroke.pointVectors.map((point) => Offset(point.x, point.y)),
      for (final image in result.images) image.dstRect.center,
    ];
    final pivot =
        points.fold(Offset.zero, (sum, point) => sum + point) /
        points.length.toDouble();
    final change = _SelectionChange(select);
    setState(() {
      change.update(
        coreInfo.pages[result.pageIndex],
        SelectionTransform(origin: pivot, rotation: by * pi / 180),
      );
      _finishSelectionChange(change);
    });
    autosaveAfterDelay();
  }

  /// Makes the selected strokes look drawn with [pen] (e.g. as its size or
  /// kind changes in its options, see [Pen.restyle]), and makes [pen] the
  /// current one of its kind, so new strokes match. One undo step once
  /// [done].
  void _restyleSelection(Pen pen, {required bool done}) {
    _rememberPen(pen);
    final select = currentTool;
    if (select is! Select || !select.doneSelecting) return;
    if (select.selectResult.strokes.isEmpty) return;
    final change = _selectionChange ??= _SelectionChange(select);
    setState(() {
      change.restyle(coreInfo.pages[select.selectResult.pageIndex], pen);
    });
    if (!done) return;
    _selectionChange = null;
    setState(() => _finishSelectionChange(change));
    autosaveAfterDelay();
  }

  /// Makes [tool] the current one of its kind (e.g. [Pen.currentPen]), as
  /// when it's picked.
  void _rememberPen(Tool tool) {
    if (tool is Tape || tool is ShapePlacer) {
      // Their own, see [Tape.currentTape] and [ShapePlacer.currentPlacer].
    } else if (tool is Highlighter) {
      Highlighter.currentHighlighter = tool;
    } else if (tool is Pencil) {
      Pencil.currentPencil = tool;
    } else if (tool is Pen) {
      Pen.currentPen = tool;
    }
  }

  /// Unselects what's selected, as tapping where nothing is does.
  void _unselect() {
    final select = currentTool;
    if (select is! Select) return;
    setState(select.unselect);
  }

  /// Puts each of [to] in place of the stroke of [from] at the same index
  /// (in its place on its page, keeping the order strokes are drawn in).
  void _swapStrokes(List<Stroke> from, List<Stroke> to) {
    for (var i = 0; i < from.length; i++) {
      final page = coreInfo.pages[from[i].pageIndex];
      final index = page.strokes.indexOf(from[i]);
      if (index == -1) {
        page.insertStroke(to[i]);
      } else {
        page.strokes[index] = to[i];
      }
      page.redrawStrokes();
    }
  }

  /// The strokes that [stroke], drawn with [pen] on [page], scribbles over,
  /// if [Stows.scribbleToErase] is on (see [ScribbleErase]).
  List<Stroke> _scribbleErased(Pen pen, Stroke stroke, EditorPage page) {
    if (!stows.scribbleToErase.value) return const [];
    if (!pen.erasesByScribbling) return const [];
    // Shapes (e.g. from hold to shape) aren't scribbles.
    if (StrokeShape.of(stroke) != null) return const [];
    // Held still: kept as ink.
    if (Pen.heldStill) return const [];
    return ScribbleErase.erasedBy(stroke, page.strokes);
  }

  /// The pen was held still (see [Pen.heldStill]): what the stroke would
  /// have erased stops fading, as it's kept as ink.
  void _showHeldStill() {
    final index = dragPageIndex;
    if (index == null || index >= coreInfo.pages.length) return;
    final page = coreInfo.pages[index];
    if (page.strokesToBeErased.isEmpty) return;
    page.strokesToBeErased = const {};
    page.redrawStrokes();
  }

  /// How often, at most, [_showScribbleErasing] checks the stroke being
  /// drawn, since that takes longer the longer the stroke gets.
  static const _scribbleErasingInterval = Duration(milliseconds: 100);
  final _sinceScribbleErasingCheck = Stopwatch();

  /// Fades the strokes the stroke being drawn with [pen] on [page] would
  /// erase if lifted now (see [EditorPage.strokesToBeErased]).
  void _showScribbleErasing(Pen pen, EditorPage page) {
    if (!stows.scribbleToErase.value) return;
    final stroke = Pen.currentStroke;
    if (stroke == null) return;
    if (_sinceScribbleErasingCheck.isRunning &&
        _sinceScribbleErasingCheck.elapsed < _scribbleErasingInterval) {
      return;
    }
    _sinceScribbleErasingCheck
      ..reset()
      ..start();
    page.strokesToBeErased = Set.identity()
      ..addAll(_scribbleErased(pen, stroke, page));
  }

  /// Erases the strokes that [stroke], just drawn with [pen] on [page],
  /// scribbles over (see [_scribbleErased]). Returns whether it did, and so
  /// whether [stroke] is dropped.
  bool _scribbleErase(Pen pen, Stroke stroke, EditorPage page) {
    final erased = _scribbleErased(pen, stroke, page);
    if (erased.isEmpty) return false;
    for (final erasedStroke in erased) {
      page.strokes.remove(erasedStroke);
    }
    page.redrawStrokes();
    removeExcessPages();
    // As if the scribble were drawn and then erased with what it covers, so
    // one undo brings those back and keeps the scribble as ink, and another
    // takes the scribble away.
    history.recordChange(
      EditorHistoryItem(
        type: .draw,
        pageIndex: stroke.pageIndex,
        strokes: [stroke],
        images: [],
      ),
    );
    history.recordChange(
      EditorHistoryItem(
        type: .erase,
        pageIndex: stroke.pageIndex,
        strokes: [...erased, stroke],
        images: [],
      ),
    );
    return true;
  }

  void onDrawEnd(ScaleEndDetails details) {
    _rulerSnap = null;
    if (_colorPick != null) {
      _finishColorPick();
      return;
    }
    if (dragPageIndex == null) {
      return;
    }
    final page = coreInfo.pages[dragPageIndex!];
    page.strokesToBeErased = const {};
    _sinceScribbleErasingCheck
      ..stop()
      ..reset();
    bool shouldSave = true;
    setState(() {
      if (currentTool is Pen) {
        final pen = currentTool as Pen;
        final newStroke = pen.onDragEnd();
        if (newStroke == null) return;
        if (newStroke.isEmpty) return;

        if (_scribbleErase(pen, newStroke, page)) return;
        // A tap on tape opens or closes it (see [_onTap]) instead.
        if (newStroke.isDot &&
            _tapeAt(page, newStroke.pointVectors.first) != null) {
          return;
        }

        // With hold to shape on, only holding makes a line (or other shape),
        // so a stroke isn't straightened before the hold delay.
        if (stows.autoStraightenLines.value &&
            stows.holdToShapeDelay.value < 0 &&
            currentTool is! ShapePlacer &&
            newStroke.shape == null &&
            newStroke.isStraightLine()) {
          newStroke.convertToLine();
        }

        createPage(newStroke.pageIndex);
        // Made into a shape: drawn, then reshaped, so undo goes back to the
        // stroke as drawn first.
        final drawn = Pen.drawnStroke;
        Pen.drawnStroke = null;
        page.insertStroke(drawn ?? newStroke);
        history.recordChange(
          EditorHistoryItem(
            type: .draw,
            pageIndex: dragPageIndex!,
            strokes: [drawn ?? newStroke],
            images: [],
          ),
        );
        if (drawn != null) {
          _swapStrokes([drawn], [newStroke]);
          history.recordChange(
            EditorHistoryItem(
              type: .transform,
              pageIndex: dragPageIndex!,
              strokes: [drawn],
              replacementStrokes: [newStroke],
              images: [],
              imageRectChange: {},
            ),
          );
        }
      } else if (currentTool is Eraser) {
        _setEraserOutline(page, null);
        final erased = (currentTool as Eraser).onDragEnd();
        if (stylusButtonWasPressed || stows.disableEraserAfterUse.value) {
          // restore previous tool
          stylusButtonWasPressed = false;
          currentTool = _lastNonEraserTool;
        }
        if (erased.erasedStrokes.isEmpty && erased.replacementStrokes.isEmpty)
          return;
        history.recordChange(
          EditorHistoryItem(
            type: erased.replacementStrokes.isNotEmpty ? .eraseArea : .erase,
            pageIndex: dragPageIndex!,
            strokes: erased.erasedStrokes,
            replacementStrokes: erased.replacementStrokes,
            images: [],
          ),
        );
      } else if (_selectionChange case final change?
          when change.handle != null || change.shapeHandle != null) {
        _selectionChange = null;
        _finishSelectionChange(change);
      } else if (currentTool is SelectLasso || currentTool is SelectBox) {
        if (moveOffset == .zero) return;
        final Select select = currentTool as Select;
        if (select.doneSelecting) {
          history.recordChange(
            EditorHistoryItem(
              type: .move,
              pageIndexStart: select.selectResult.pageIndexStart,
              pageIndex: select.selectResult.pageIndex,
              strokes: select.selectResult.strokes,
              images: select.selectResult.images,
              offset: .fromLTRB(
                moveOffset.dx,
                moveOffset.dy,
                moveOffset.dx,
                moveOffset.dy,
              ),
            ),
          );
          select.selectResult.pageIndexStart = select.selectResult.pageIndex;
        } else {
          shouldSave = false;
          select.onDragEnd(page.strokes, page.images);

          if (select.selectResult.isEmpty) {
            SelectLasso.currentSelect.unselect();
            SelectBox.currentSelect.unselect();
          } else {
            _fitSelectionBox(select);
          }
        }
      } else if (currentTool is LaserPointer) {
        shouldSave = false;
        final newStroke = (currentTool as LaserPointer).onDragEnd(
          page.redrawStrokes,
          (Stroke stroke) {
            page.laserStrokes.remove(stroke);
          },
        );
        if (newStroke != null) page.laserStrokes.add(newStroke);
      }
    });

    if (shouldSave) autosaveAfterDelay();
    widget.embedding?.changed();
  }

  void onInteractionEnd(ScaleEndDetails details) {
    // reset after 1ms to keep track of the same gesture only
    _lastSeenPointerCountTimer?.cancel();
    _lastSeenPointerCountTimer = Timer(const Duration(milliseconds: 10), () {
      lastSeenPointerCount = 0;
    });
  }

  void updatePointerData(PointerDeviceKind kind, double? pressure) {
    currentPointerKind = kind;
    currentPressure = pressure;
  }

  /// The page [EditorPage.hoverOutline] is shown on, if any.
  EditorPage? _hoverOutlinePage;

  /// Hides the hover outline when no hover has come for
  /// [_hoverOutlineTimeout]: a pen lifted out of range isn't always
  /// reported (e.g. by some tablet drivers), and a hovering one keeps
  /// sending its position.
  Timer? _hoverOutlineTimer;
  static const _hoverOutlineTimeout = Duration(milliseconds: 750);

  /// Outlines the size of the current tool (a pen, at medium pressure, or
  /// the eraser) where the pen or mouse hovers at [globalPosition], or
  /// hides the outline if null.
  void _showHoverOutline(Offset? globalPosition) {
    final radius = switch (currentTool) {
      _ when coreInfo.readOnly || globalPosition == null => null,
      final Pen pen => pen.options.size / 2,
      final Eraser eraser => eraser.size,
      _ => null,
    };
    final pageIndex = radius == null
        ? null
        : onWhichPageIsFocalPoint(globalPosition!);
    final page = pageIndex == null ? null : coreInfo.pages[pageIndex];
    if (!identical(page, _hoverOutlinePage)) {
      // Unless that page was deleted (and disposed) since.
      if (_hoverOutlinePage case final old?
          when coreInfo.pages.any((page) => identical(page, old))) {
        old.hoverOutline.value = null;
      }
      _hoverOutlinePage = page;
    }
    _hoverOutlineTimer?.cancel();
    if (page == null) return;
    _hoverOutlineTimer = Timer(
      _hoverOutlineTimeout,
      () => _showHoverOutline(null),
    );
    page.hoverOutline.value = (
      center: page.renderBox!.globalToLocal(globalPosition!),
      radius: radius!,
    );
  }

  void onHovering() {
    isHovering = true;
  }

  void onHoveringEnd() {
    isHovering = false;
  }

  void onStylusButtonChanged(bool buttonIsPressed) {
    stylusButtonWasPressed |= buttonIsPressed;

    if (!isHovering) return;
    if (buttonIsPressed) {
      // button pressed while hovering, switch to Eraser
      if (currentTool is! Eraser) {
        currentTool = Eraser();
      }
    } else {
      // button was released while hovering, switch back to non-Eraser
      if (currentTool is Eraser) {
        currentTool = _lastNonEraserTool;
      }
    }

    if (mounted) setState(() {});
  }

  void onMoveImage(EditorImage image, Rect offset) {
    final start = Rect.fromLTRB(
      image.dstRect.left - offset.left,
      image.dstRect.top - offset.top,
      image.dstRect.right - offset.right,
      image.dstRect.bottom - offset.bottom,
    );
    final pageIndexStart = image.pageIndex;
    _dropImageOnPage(image);
    if (image.dstRect == start && image.pageIndex == pageIndexStart) return;
    history.recordChange(
      EditorHistoryItem(
        type: .move,
        pageIndex: image.pageIndex,
        pageIndexStart: pageIndexStart,
        strokes: [],
        images: [image],
        // In the new page's coordinates, so undo can shift it back before
        // moving it back to its page.
        offset: .fromLTRB(
          image.dstRect.left - start.left,
          image.dstRect.top - start.top,
          image.dstRect.right - start.right,
          image.dstRect.bottom - start.bottom,
        ),
      ),
    );
    // setState to update undo button
    setState(() {});
    autosaveAfterDelay();
  }

  /// Moves [image], just dropped with its middle past the top or bottom of
  /// its page (see [CanvasImage.dragBounds]), onto the page there, where
  /// it's shown at the same place on screen. Without a page there, moves it
  /// back onto its page.
  void _dropImageOnPage(EditorImage image) {
    final page = coreInfo.pages[image.pageIndex];
    if (identical(page.backgroundImage, image)) return;
    final middle = image.dstRect.center.dy;
    final pageOffset = middle < 0
        ? -1
        : middle > page.size.height
        ? 1
        : 0;
    if (pageOffset == 0) return;
    final destIndex = image.pageIndex + pageOffset;
    final dest = coreInfo.pages.elementAtOrNull(destIndex);
    if (dest == null) {
      image.dstRect = CanvasImage.keptOnPage(image.dstRect, page.size);
      return;
    }

    final from = page.renderBox, to = dest.renderBox;
    var rect = from != null && to != null
        ? Rect.fromPoints(
            to.globalToLocal(from.localToGlobal(image.dstRect.topLeft)),
            to.globalToLocal(from.localToGlobal(image.dstRect.bottomRight)),
          )
        // Not laid out: as if the pages touched.
        : image.dstRect.shift(
            Offset(0, pageOffset > 0 ? -page.size.height : dest.size.height),
          );
    // Its middle on the page, even if dropped in the gap between them.
    final dy =
        rect.center.dy.clamp(0, dest.size.height).toDouble() - rect.center.dy;
    rect = CanvasImage.keptOnPage(rect.shift(Offset(0, dy)), dest.size);
    image.dstRect = rect;
    moveImageToPage(image, image.pageIndex, destIndex);
    // Still picked up on its new page.
    image.newImage = true;
  }

  /// Lays the note's pattern out by [layout], also for new notes. Keeps
  /// [EditorCoreInfo.lineHeight] (for older versions and text) the nearest
  /// whole unit to its spacing.
  void _setPatternLayout(PatternLayout layout) {
    coreInfo.patternLayout = layout;
    stows.lastPatternLayout.value = layout.encode();
    if (layout.spacing case final spacing?) {
      coreInfo.lineHeight = spacing.round();
      stows.lastLineHeight.value = coreInfo.lineHeight;
    }
  }

  void onReplaceImage(EditorImage original, EditorImage replacement) {
    replacement.id = coreInfo.nextImageId++;
    history.recordChange(
      EditorHistoryItem(
        type: .replaceImage,
        pageIndex: original.pageIndex,
        strokes: [],
        images: [original],
        replacementImages: [replacement],
      ),
    );
    setState(() => _swapImage(original, replacement));
    autosaveAfterDelay();
  }

  /// Puts [to] in place of [from] on its page, keeping its stacking order.
  void _swapImage(EditorImage from, EditorImage to) {
    final images = coreInfo.pages[from.pageIndex].images;
    final index = images.indexOf(from);
    if (index == -1) {
      images.add(to);
    } else {
      images[index] = to;
    }
    to.newImage = true;
  }

  void onDeleteImage(EditorImage image) {
    history.recordChange(
      EditorHistoryItem(
        type: .erase,
        pageIndex: image.pageIndex,
        strokes: [],
        images: [image],
      ),
    );
    setState(() {
      coreInfo.pages[image.pageIndex].images.remove(image);
    });
    autosaveAfterDelay();
  }

  void listenToQuillChanges(QuillStruct quill, int pageIndex) {
    quill.changeSubscription?.cancel();
    quill.changeSubscription = quill.controller.changes.listen((event) {
      final undoRedoButtonsNeedUpdating = !history.canUndo || history.canRedo;
      _addQuillChangeToHistory(
        quill: quill,
        pageIndex: pageIndex,
        event: event,
      );
      createPage(pageIndex); // create empty last page
      if (undoRedoButtonsNeedUpdating) {
        setState(() {});
      }
      autosaveAfterDelay();
    });
    quill.focusNode.addListener(_onQuillFocusChange);
  }

  void _onQuillFocusChange() {
    for (final page in coreInfo.pages) {
      if (!page.quill.focusNode.hasFocus) continue;
      quillFocus.value = page.quill;
    }
  }

  void _addQuillChangeToHistory({
    required QuillStruct quill,
    required int pageIndex,
    required flutter_quill.DocChange event,
  }) {
    final eventWasUndo = quill.controller.hasRedo;
    if (eventWasUndo) return;

    // the change subscription sometimes fires multiple times for the same change
    // so compare the "before" of each change to merge them
    if (history.canUndo && !history.canRedo) {
      final lastChange = history.peekUndo();
      if (lastChange.type == .quillChange &&
          lastChange.pageIndex == pageIndex &&
          lastChange.quillChange!.before == event.before) {
        history.undo(); // remove the last change, to be replaced
      }
    }

    history.recordChange(
      EditorHistoryItem(
        type: .quillChange,
        pageIndex: pageIndex,
        strokes: const [],
        images: const [],
        quillChange: event,
      ),
    );
  }

  void _refreshCurrentNote() async {
    if (coreInfo.readOnlyReason != .watchingServer) return;
    if (!stows.loggedIn) return;

    final relativeFilePath = coreInfo.filePath;
    assert(relativeFilePath.isNotEmpty, 'Cannot refresh unnamed file');
    final syncFile = await SaberSyncFile.relative(
      relativeFilePath + Editor.extension,
    );

    final bestFile = await SaberSyncInterface.getBestFile(
      syncFile,
      onLocalFileNotFound: .local,
      onEqualFiles: .local,
      preferCache: false,
    );
    if (bestFile != .remote) return;

    late final StreamSubscription<SaberSyncFile> subscription;
    void listener(SaberSyncFile transferred) {
      if (transferred != syncFile) return;
      subscription.cancel();
      log.info('Reloading $relativeFilePath while watching the server');
      unawaited(_reloadInPlace());
    }

    subscription = syncer.downloader.transferStream.listen(listener);

    await syncer.downloader.enqueue(syncFile: syncFile);
    syncer.downloader.bringToFront(syncFile);
  }

  /// Reloads the open note once a newer version of it (and its assets) has
  /// been downloaded, unless it has unsaved changes, which win when saved.
  void _onFileDownloaded(SaberSyncFile file) {
    // Watching the server reloads the note itself, see [_refreshCurrentNote].
    if (coreInfo.readOnlyReason == .watchingServer) return;

    final notePath = coreInfo.filePath + Editor.extension;
    bool isOfThisNote(SaberSyncFile f) =>
        f.relativeLocalPath == notePath ||
        f.relativeLocalPath.startsWith('$notePath.');
    if (!isOfThisNote(file)) return;
    // Wait until the rest of the note has been downloaded too.
    if (syncer.downloader.pending.any(isOfThisNote)) return;
    if (!_canReload) return;

    log.info('Reloading $notePath after it changed on another device');
    unawaited(_reloadInPlace());
  }

  bool get _canReload =>
      savingState.value == .saved && Pen.currentStroke == null;

  /// Replaces the open note with its version on disk without flashing blank:
  /// pages keep their canvases, unchanged PDFs stay open and rendered, and
  /// the images on screen are loaded before the swap.
  ///
  /// If the note on disk doesn't load (e.g. it was cut short), the open note
  /// stays as it is until the next download of it.
  Future<void> _reloadInPlace() async {
    final old = coreInfo;
    final reloaded = await EditorCoreInfo.loadFromFilePath(old.filePath);
    if (reloaded.readOnlyReason == .corrupted ||
        (reloaded.isEmpty && old.isNotEmpty)) {
      log.warning('Reload of ${old.filePath} failed, keeping the open note');
      reloaded.dispose();
      return;
    }
    final oldPdfs = old.assetCache.pdfDocumentCache;
    final reloadedPdfs = reloaded.assetCache.pdfDocumentCache;
    final pdfsOpen = oldPdfs.fileDocumentCount;
    final pdfsKept = await reloadedPdfs.adoptUnchanged(oldPdfs);
    final imagesLoaded = await _loadInShownImages(old: old, reloaded: reloaded);
    log.info(
      'Reload: kept $pdfsKept of $pdfsOpen open PDFs, '
      'loaded $imagesLoaded shown images before swapping',
    );

    // Something changed while loading: keep the note as it is.
    if (!mounted || coreInfo != old || !_canReload) {
      await oldPdfs.adoptUnchanged(reloadedPdfs);
      reloaded.dispose();
      return;
    }

    for (var i = 0; i < old.pages.length && i < reloaded.pages.length; i++) {
      reloaded.pages[i].takeOverCanvasOf(old.pages[i]);
    }
    // Keep watching the server, see [_refreshCurrentNote].
    if (old.readOnlyReason == .watchingServer) {
      reloaded.readOnlyReason ??= .watchingServer;
    }
    await _applyCoreInfo(reloaded);
    history = EditorHistory();
    if (mounted) setState(() {});
    // Close the PDFs that changed, once the old pages are off screen.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => old.assetCache.dispose(),
    );
  }

  /// Loads the images of [reloaded] on the pages that are on screen,
  /// so they appear straight away when [reloaded] replaces [old].
  /// Returns how many it loaded.
  Future<int> _loadInShownImages({
    required EditorCoreInfo old,
    required EditorCoreInfo reloaded,
  }) async {
    final toLoad = <EditorImage>[
      for (var i = 0; i < old.pages.length && i < reloaded.pages.length; i++)
        if (old.pages[i].isRendered) ...[
          ?reloaded.pages[i].backgroundImage,
          ...reloaded.pages[i].images,
        ],
    ];

    await Future.wait([
      for (final image in toLoad)
        image
            .loadIn()
            .then((_) => mounted ? image.precache(context) : null)
            .catchError((Object e) {
              // It loads again when shown, so don't hold up the reload.
              log.warning('Could not preload image ${image.id}: $e');
            }),
    ]);
    return toLoad.length;
  }

  void autosaveAfterDelay() {
    if (history.isCurrentStateSaved) return cancelAutosaveAndMarkSaved();

    late final void Function() callback;

    void startTimer() {
      _delayedSaveTimer?.cancel();
      if (stows.autosaveDelay.value < 0) return;
      _delayedSaveTimer = Timer(
        Duration(milliseconds: stows.autosaveDelay.value),
        callback,
      );
    }

    callback = () {
      if (Pen.currentStroke != null) {
        // don't save yet if the pen is currently drawing
        startTimer();
        return;
      }
      saveToFile();
    };

    savingState.value = .waitingToSave;
    startTimer();
  }

  void cancelAutosaveAndMarkSaved() {
    _delayedSaveTimer?.cancel();
    savingState.value = .saved;
    history.markLastChangeAsSaved();
  }

  /// The save in progress (see [saveToFile]), including its preview, which
  /// closing the note waits for before letting go of the note.
  Future<void>? _saving;

  /// Saves the note and then its preview (the `.p` file Recent shows), if
  /// it has changed.
  Future<void> saveToFile() {
    final saving = _saveToFile();
    _saving = saving;
    return saving.whenComplete(() {
      if (identical(_saving, saving)) _saving = null;
    });
  }

  Future<void> _saveToFile() async {
    if (coreInfo.readOnly) return;

    switch (savingState.value) {
      case .saved:
        // avoid saving if nothing has changed
        return;
      case .saving:
        // avoid saving if already saving
        log.warning('saveToFile() called while already saving');
        return;
      case .waitingToSave:
        // continue
        _delayedSaveTimer?.cancel();
        savingState.value = .saving;
    }
    if (history.isCurrentStateSaved) return cancelAutosaveAndMarkSaved();

    await _renameFileNow();

    final filePath = coreInfo.filePath + Editor.extension;
    try {
      await coreInfo.saveToFile(currentPageIndex: currentPageIndex);
      savingState.value = .saved;
      history.markLastChangeAsSaved();
      if (stows.syncOnSave.value) SyncScheduler.pull();
    } catch (e, st) {
      log.severe('Failed to save file: $e', e, st);
      savingState.value = .waitingToSave;
      if (kDebugMode) rethrow;
      return;
    }

    // Also once the note is being closed (see [_cleanUpAsync]): the note
    // counts as saved, so it may be closed while this is still being made.
    final page = coreInfo.pages.first;
    final previewHeight = page.previewHeight(
      lineHeight: coreInfo.patternOf(page).lineHeight,
    );
    final thumbnailSize = Size(720, 720 * previewHeight / page.size.width);
    final thumbnail = await EditorExporter.screenshotPage(
      coreInfo: coreInfo,
      pageIndex: 0,
      rasterizeAllStrokes: true,
      targetSize: thumbnailSize,
      cropHeight: previewHeight,
      pixelRatio: 1,
    );
    final thumbnailPng = await thumbnail.toByteData(format: .png);
    thumbnail.dispose();
    await FileManager.writeFile(
      // Note that this ends with .sbn2.p
      '$filePath.p',
      thumbnailPng!.buffer.asUint8List(),
      awaitWrite: true,
    );
  }

  late final _filenameFormKey = GlobalKey<FormState>();
  late final filenameTextEditingController = TextEditingController();
  Timer? _renameTimer;
  void renameFile([String? _]) {
    _renameTimer?.cancel();
    _renameTimer = Timer(const Duration(seconds: 5), _renameFileNow);
  }

  Future<void> _renameFileNow() async {
    final newName = filenameTextEditingController.text.trim();
    if (newName == coreInfo.fileName) return;

    if (_filenameFormKey.currentState?.validate() ??
        _validateFilenameTextField(newName) == null) {
      coreInfo.filePath = await FileManager.moveFile(
        coreInfo.filePath + Editor.extension,
        newName.trim() + Editor.extension,
      );
      coreInfo.filePath = coreInfo.filePath.substring(
        0,
        coreInfo.filePath.lastIndexOf(Editor.extension),
      );
      needsNaming = false;
    }

    final actualName = coreInfo.fileName;
    if (actualName != newName) {
      // update text field if renamed differently
      filenameTextEditingController.value = filenameTextEditingController.value
          .copyWith(
            text: actualName,
            selection: TextSelection.fromPosition(
              TextPosition(offset: actualName.length),
            ),
            composing: TextRange.empty,
          );
    }
  }

  String? _validateFilenameTextField(String? newName) {
    if (newName == null) return null;
    return FileManager.validateFilename(newName);
  }

  void updateColorBar(Color color) {
    if (stows.recentColorsDontSavePresets.value) {
      if (ColorBar.colorPresets.any(
        (colorPreset) => colorPreset.color == color,
      )) {
        return;
      }
    }

    final newColorString = color.toARGB32().toString();

    // migrate from old pref format
    if (stows.recentColorsChronological.value.length !=
        stows.recentColorsPositioned.value.length) {
      log.info(
        'MIGRATING recentColors: ${stows.recentColorsChronological.value.length} vs ${stows.recentColorsPositioned.value.length}',
      );
      stows.recentColorsChronological.value = List.of(
        stows.recentColorsPositioned.value,
      );
    }

    if (stows.pinnedColors.value.contains(newColorString)) {
      // do nothing, color is already pinned
    } else if (stows.recentColorsPositioned.value.contains(newColorString)) {
      // if it's already a recent color, move it to the top
      stows.recentColorsChronological.value.remove(newColorString);
      stows.recentColorsChronological.value.add(newColorString);
      stows.recentColorsChronological.notifyListeners();
    } else {
      if (stows.recentColorsPositioned.value.length >=
          stows.recentColorsLength.value) {
        // if full, replace the oldest color with the new one
        final removedColorString = stows.recentColorsChronological.value
            .removeAt(0);
        stows.recentColorsChronological.value.add(newColorString);
        final int removedColorPosition = stows.recentColorsPositioned.value
            .indexOf(removedColorString);
        stows.recentColorsPositioned.value[removedColorPosition] =
            newColorString;
      } else {
        // if not full, add the new color to the end
        stows.recentColorsChronological.value.add(newColorString);
        stows.recentColorsPositioned.value.insert(0, newColorString);
      }
      stows.recentColorsChronological.notifyListeners();
      stows.recentColorsPositioned.notifyListeners();
    }
  }

  /// Makes [color] the current tool's colour (or the selection's), and a
  /// recent colour.
  void _setColor(Color color) {
    setState(() {
      updateColorBar(color);

      if (currentTool is Highlighter) {
        (currentTool as Highlighter).color = color.withAlpha(Highlighter.alpha);
      } else if (currentTool is Pen) {
        (currentTool as Pen).color = color;
      } else if (currentTool case final Fill fill) {
        fill.color = color;
      } else if (currentTool is SelectLasso || currentTool is SelectBox) {
        _selectionOwner._recolorSelection(color);
      }
    });
  }

  /// Whether the next tap on a page takes the colour there (the colour
  /// bar's eyedropper), see [_startColorPick].
  final _pickingColor = ValueNotifier(false);

  /// The colour under the pointer while picking one, shown by the colour
  /// bar's eyedropper and taken when the pointer is lifted (null when
  /// there's none yet).
  final _pickedColor = ValueNotifier<Color?>(null);

  /// The colour pick in progress, between [onDrawStart] and [onDrawEnd].
  _ColorPick? _colorPick;

  /// Where the pointer picking a colour is (global), for [_Loupe].
  final _pickPointer = ValueNotifier<Offset?>(null);

  /// Starts picking a colour on [page] at [focalPoint] (global): draws the
  /// page once to read its pixels from, and previews the colour there.
  void _startColorPick(
    EditorPage page,
    Offset focalPoint,
    PointerDeviceKind? kind,
  ) {
    _pickPointer.value = focalPoint;
    final pick = _colorPick = _ColorPick(
      page: page,
      position: page.renderBox!.globalToLocal(focalPoint),
      reach:
          computeHitSlop(
            kind ?? .touch,
            MediaQuery.maybeGestureSettingsOf(context),
          ) /
          _screenScaleOf(page),
      invert: InnerCanvas.invertIn(context),
    );
    _previewPickedColor();
    _drawnPixels(page).then((pixels) {
      if (!identical(_colorPick, pick)) return;
      pick.pixels = pixels;
      _previewPickedColor();
    });
  }

  /// Shows the colour under the pointer (see [_ColorPick.color]).
  void _previewPickedColor() {
    if (_colorPick case final pick?) {
      _pickedColor.value = pick.color ?? _pickedColor.value;
    }
  }

  /// Takes the colour last under the pointer, if any, and ends picking.
  void _finishColorPick() {
    final color = _pickedColor.value;
    _colorPick = null;
    _pickedColor.value = null;
    _pickPointer.value = null;
    _pickingColor.value = false;
    dragPageIndex = null;
    if (color != null) _setColor(color);
  }

  /// [page] as it's drawn (pictures, its background, pattern, ink), in
  /// page units; null if it can't be read.
  Future<_DrawnPixels?> _drawnPixels(EditorPage page) async {
    final canvas = page.renderBox;
    if (canvas is! RenderRepaintBoundary) {
      log.warning('Eyedropper: the page canvas is a ${canvas.runtimeType}');
      return null;
    }
    try {
      final drawn = await canvas.toImage();
      try {
        final bytes = await drawn.toByteData(format: .rawStraightRgba);
        if (bytes == null) return null;
        return _DrawnPixels(bytes, drawn.width, drawn.height);
      } finally {
        drawn.dispose();
      }
    } catch (e, stackTrace) {
      log.warning('Eyedropper: reading the page failed', e, stackTrace);
      return null;
    }
  }

  /// The colour of the ink at [position] (within [reach]), topmost first,
  /// else of the fill there (fills are under all ink); opaque.
  static Color? _strokeColorAt(EditorPage page, Offset position, double reach) {
    for (final stroke in page.strokes.reversed) {
      final line = [
        for (final point in stroke.pointVectors) Offset(point.x, point.y),
      ];
      if (_distanceToLine(line, position) <= reach + stroke.options.size / 2) {
        return stroke.color.withAlpha(255);
      }
    }
    for (final stroke in page.strokes.reversed) {
      if (stroke.fill case final fill?
          when stroke.fillPath?.contains(position) ?? false) {
        return fill.withAlpha(255);
      }
    }
    return null;
  }

  /// How far [position] is from the line through [points] (infinite if
  /// there are none).
  static double _distanceToLine(List<Offset> points, Offset position) {
    if (points.isEmpty) return double.infinity;
    var nearest = (points.first - position).distance;
    for (var i = 1; i < points.length; i++) {
      final from = points[i - 1], along = points[i] - from;
      final lengthSquared = along.distanceSquared;
      final t = lengthSquared == 0
          ? 0.0
          : (((position - from).dx * along.dx +
                        (position - from).dy * along.dy) /
                    lengthSquared)
                .clamp(0.0, 1.0);
      nearest = min(nearest, (from + along * t - position).distance);
    }
    return nearest;
  }

  /// Prompts the user to pick photos from their device.
  /// Returns the number of photos picked.
  ///
  /// If [photoInfos] is provided, it will be used instead of the file picker.
  /// The page in the middle of the view and the point of it there (on the
  /// page, or the nearest on it), or the current page's middle.
  (int, Offset) get _middleOfView {
    final pageIndex = currentPageIndex;
    final canvas =
        _canvasGestureDetectorKey.currentContext?.findRenderObject()
            as RenderBox?;
    if (canvas != null && canvas.hasSize) {
      final middle = canvas.localToGlobal(canvas.size.center(Offset.zero));
      final index = onWhichPageIsFocalPoint(middle) ?? pageIndex;
      if (index < coreInfo.pages.length) {
        final page = coreInfo.pages[index];
        if (page.renderBox case final box?) {
          final onPage = box.globalToLocal(middle);
          return (
            index,
            Offset(
              onPage.dx.clamp(0, page.size.width),
              onPage.dy.clamp(0, page.size.height),
            ),
          );
        }
      }
    }
    final size = pageIndex < coreInfo.pages.length
        ? coreInfo.pages[pageIndex].size
        : EditorPage.defaultSize;
    return (pageIndex, size.center(Offset.zero));
  }

  /// Adds [photos] as [_pickPhotos] does with picked ones.
  @visibleForTesting
  Future<int> addPhotos(List<({Uint8List bytes, String extension})> photos) =>
      _pickPhotos(photos);

  Future<int> _pickPhotos([List<_PhotoInfo>? photoInfos]) async {
    if (coreInfo.readOnly) return 0;

    // Put in the middle of the view as it was when they were asked for.
    final (currentPageIndex, middle) = _middleOfView;

    photoInfos ??= await _pickPhotosWithFilePicker();
    if (photoInfos.isEmpty) return 0;

    // use the Select tool so that the user can move the new image
    currentTool = Select.current;

    var images = <EditorImage>[];
    for (final _PhotoInfo photoInfo in photoInfos) {
      if (photoInfo.extension == '.pdf') {
        //Android allows pdf selection even if not allowed
        showDialog(
          context: context,
          builder: (context) => AdaptiveAlertDialog(
            title: Text(t.editor.photoPdfError.title),
            content: Text(t.editor.photoPdfError.message),
            actions: [
              CupertinoDialogAction(
                child: Text(t.common.done),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
        continue;
      } else if (photoInfo.extension == '.svg') {
        images.add(
          _attachImage(
            SvgEditorImage(
              id: coreInfo.nextImageId++,
              svgString: utf8.decode(photoInfo.bytes),
              svgFile: null,
              pageIndex: currentPageIndex,
              pageSize: coreInfo.pages[currentPageIndex].size,
              onMoveImage: onMoveImage,
              onDeleteImage: onDeleteImage,
              onMiscChange: autosaveAfterDelay,
              onLoad: () => setState(() {}),
              assetCache: coreInfo.assetCache,
            ),
          ),
        );
      } else {
        images.add(
          _attachImage(
            PngEditorImage(
              id: coreInfo.nextImageId++,
              extension: photoInfo.extension,
              imageProvider: MemoryImage(photoInfo.bytes),
              pageIndex: currentPageIndex,
              pageSize: coreInfo.pages[currentPageIndex].size,
              onMoveImage: onMoveImage,
              onDeleteImage: onDeleteImage,
              onMiscChange: autosaveAfterDelay,
              onLoad: () => setState(() {}),
              assetCache: coreInfo.assetCache,
            ),
          ),
        );
      }
    }

    if (images.isEmpty) {
      return 0;
    }
    for (final image in images) {
      image.placeAt = middle;
    }

    history.recordChange(
      EditorHistoryItem(
        type: .draw,
        pageIndex: currentPageIndex,
        strokes: [],
        images: images,
      ),
    );
    createPage(currentPageIndex);
    // Shown straight away (the page otherwise rebuilds only on input).
    setState(() => coreInfo.pages[currentPageIndex].images.addAll(images));
    autosaveAfterDelay();

    return images.length;
  }

  Future<List<_PhotoInfo>> _pickPhotosWithFilePicker() async {
    final List<PlatformFile> files = await FilePicker.pickFiles(
      type: FileType.custom,
      // Taken from
      // https://github.com/brendan-duncan/image/blob/main/doc/formats.md
      // (plus .svg)
      allowedExtensions: [
        'jpg',
        'jpeg',
        'png',
        'gif',
        'tiff',
        'bmp',
        'tga',
        'ico',
        'pvrtc',
        'svg',
        'webp',
        'psd',
        'exr',
      ],
    );
    if (files.isEmpty) return const [];

    return Future.wait([
      for (final file in files)
        () async {
          final extension = p.extension(file.path ?? file.name);
          if (extension.isEmpty) return null;
          final bytes = await file.readAsBytes();
          return (bytes: bytes, extension: extension);
        }(),
    ]).then((list) => list.nonNulls.toList());
  }

  /// Prompts the user to pick a PDF to import.
  /// Returns whether a PDF was picked.
  Future<bool> importPdf() async {
    if (coreInfo.readOnly) return false;
    if (!Editor.canRasterPdf) return false;

    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (file == null) return false;

    return importPdfFromFilePath(file.path!);
  }

  Future<bool> importPdfFromFilePath(String path) async {
    final pdfDocument = await coreInfo.assetCache.pdfDocumentCache.load(path);
    if (pdfDocument.pages.isEmpty) {
      return false;
    }
    if (!mounted) return false;
    final pageNumbers = await choosePdfPages(context, pdfDocument);
    if (pageNumbers == null || !mounted) return false;

    // Kept in the note, not read from where it was picked (which may be
    // moved or cleaned up while the note is open), and shared by its pages.
    final pdfBytes = await File(path).readAsBytes();
    if (!mounted) return false;

    // insert before the empty page
    final startPageIndex = coreInfo.pages.length - 1;
    final newPages = <EditorPage>[];

    for (final pageNumber in pageNumbers) {
      final pdfPage = pdfDocument.pages[pageNumber - 1];
      assert(pdfPage.pageNumber >= 1, 'pdfrx page numbers start at 1');

      // Resize to a similar size to other pages
      final pageSize = EditorPage.normalizePageSize(
        pdfPage.width,
        pdfPage.height,
      );

      final pageIndex = coreInfo.pages.length - 1;
      final page = EditorPage(
        size: pageSize,
        backgroundImage: _attachImage(
          PdfEditorImage(
            id: coreInfo.nextImageId++,
            pdfBytes: pdfBytes,
            pdfFile: null,
            pdfPage: pdfPage.pageNumber - 1,
            pageIndex: pageIndex,
            pageSize: pageSize,
            naturalSize: pdfPage.size,
            onMoveImage: onMoveImage,
            onDeleteImage: onDeleteImage,
            onMiscChange: autosaveAfterDelay,
            onLoad: () => setState(() {}),
            assetCache: coreInfo.assetCache,
          ),
        ),
      );
      coreInfo.pages.insert(pageIndex, page);
      listenToQuillChanges(page.quill, pageIndex);
      newPages.add(page);
    }

    if (newPages.isEmpty) return false;
    history.recordChange(
      EditorHistoryItem(
        type: .insertPages,
        pageIndex: startPageIndex,
        strokes: const [],
        images: const [],
        pages: newPages,
      ),
    );

    if (mounted) setState(() {});

    autosaveAfterDelay();

    return true;
  }

  Future paste() async {
    /// Maps image formats to their file extension.
    const Map<SimpleFileFormat, String> formats = {
      Formats.jpeg: '.jpeg',
      Formats.png: '.png',
      Formats.gif: '.gif',
      Formats.tiff: '.tiff',
      Formats.bmp: '.bmp',
      Formats.ico: '.ico',
      Formats.svg: '.svg',
      Formats.webp: '.webp',
    };

    // Saber's own when the system clipboard holds its picture, or nothing
    // else to paste (e.g. text); never into typed text.
    final ownClip =
        SelectionClipboard.current != null && currentTool != Tool.textEditing;
    final reader = await SystemClipboard.instance?.read();
    if (reader == null) {
      if (ownClip) pasteSelection();
      return;
    }
    if (ownClip && reader.canProvide(SelectionClipboard.systemFormat)) {
      return pasteSelection();
    }

    final List<_PhotoInfo> photoInfos = [];
    final List<ReadProgress> progresses = [];

    for (final format in formats.keys) {
      if (!reader.canProvide(format)) continue;
      final progress = reader.getFile(format, (file) async {
        final builder = BytesBuilder(copy: false);
        await for (final chunk in file.getStream()) {
          builder.add(chunk);
        }

        final bytes = builder.takeBytes();
        if (bytes.isEmpty) {
          log.warning('Pasted empty file: $file (${formats[format]})');
          return;
        }

        String extension;
        if (file.fileName != null) {
          extension = file.fileName!.substring(file.fileName!.lastIndexOf('.'));
        } else {
          extension = formats[format]!;
        }

        photoInfos.add((bytes: bytes, extension: extension));
      });
      if (progress != null) progresses.add(progress);
    }

    while (progresses.isNotEmpty) {
      progresses.removeWhere((progress) => progress.fraction.value == 1);
      await Future.delayed(const Duration(milliseconds: 50));
    }

    if (photoInfos.isEmpty && ownClip) return pasteSelection();
    await _pickPhotos(photoInfos);
  }

  /// Exports the note as a PDF, as sharp as [quality] (by default, as set
  /// in [Stows.pdfQuality]).
  Future exportAsPdf(BuildContext context, [PdfQuality? quality]) async {
    if (!await _confirmUnprinted(context) || !context.mounted) return;
    final pdf = await EditorExporter.generatePdf(
      coreInfo,
      context,
      quality: quality,
    );
    final bytes = await pdf.save();
    if (!context.mounted) return;
    await FileManager.exportFile(
      '${coreInfo.fileName}.pdf',
      bytes,
      context: context,
    );
  }

  /// If any page has something where the printer set up won't print,
  /// asks whether to export anyway; *Show me* goes to the first such page.
  /// Returns whether to export.
  Future<bool> _confirmUnprinted(BuildContext context) async {
    final pages = EditorExporter.pagesWithUnprinted(
      coreInfo,
      PrinterSetup.decode(stows.printerSetup.value),
    );
    if (pages.isEmpty) return true;
    final strings = t.editor.unprinted;
    final export = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.title),
        content: Text(
          strings.message(pages: pages.map((index) => index + 1).join(', ')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.showMe),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.exportAnyway),
          ),
        ],
      ),
    );
    if (export == false && mounted) {
      CanvasGestureDetector.scrollToPage(
        pageIndex: pages.first,
        pages: coreInfo.pages,
        screenWidth: MediaQuery.sizeOf(this.context).width,
        transformationController: _transformationController,
      );
    }
    return export ?? false;
  }

  /// Exports the current note as an SBA (Saber Archive) file.
  Future exportAsSba(BuildContext context) async {
    final sba = await coreInfo.saveToSba(currentPageIndex: currentPageIndex);
    if (!context.mounted) return;
    await FileManager.exportFile(
      '${coreInfo.fileName}.sba',
      Uint8List.fromList(sba),
      context: context,
    );
  }

  /// Exports the current page as a PNG image file.
  ///
  /// This captures the canvas natively via [EditorExporter.screenshotPage],
  /// which guarantees the correct background color and omits UI elements
  /// like selection bounds or the text cursor. It computes a dynamic [pixelRatio]
  /// to ensure high quality while averting Out-Of-Memory exceptions on large canvases.
  Future exportAsPng(BuildContext context) async {
    final page = coreInfo.pages[currentPageIndex];

    const maxRasterizableSize = 3000.0;
    var targetPixelRatio = maxRasterizableSize / page.size.longestSide;
    if (targetPixelRatio > 1) targetPixelRatio = 1;

    try {
      final image = await EditorExporter.screenshotPage(
        coreInfo: coreInfo,
        pageIndex: currentPageIndex,
        rasterizeAllStrokes: true,
        pixelRatio: targetPixelRatio,
      );
      final pngBytes = await image.toByteData(format: .png);
      image.dispose();

      if (!context.mounted) return;
      await FileManager.exportFile(
        '${coreInfo.fileName}_page_${currentPageIndex + 1}.png',
        pngBytes!.buffer.asUint8List(),
        isImage: true,
        context: context,
      );
    } catch (e, st) {
      log.severe('Failed to export PNG', e, st);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    final platform = Theme.of(context).platform;
    final isToolbarVertical =
        stows.editorToolbarAlignment.value == .left ||
        stows.editorToolbarAlignment.value == .right;

    final Widget canvasAlone = CanvasGestureDetector(
      key: _canvasGestureDetectorKey,
      filePath: coreInfo.filePath,
      isDrawGesture: isDrawGesture,
      onInteractionEnd: onInteractionEnd,
      onDrawStart: onDrawStart,
      onDrawUpdate: onDrawUpdate,
      onDrawEnd: onDrawEnd,
      onHovering: onHovering,
      onHoveringEnd: onHoveringEnd,
      onHoverAt: _showHoverOutline,
      onStylusButtonChanged: onStylusButtonChanged,
      updatePointerData: updatePointerData,
      undo: undo,
      redo: redo,
      pages: coreInfo.pages,
      initialPageIndex: coreInfo.initialPageIndex,
      pageBuilder: pageBuilder,
      isTextEditing: () => currentTool == Tool.textEditing,
      ruler: ruler,
      placeholderPageBuilder: (BuildContext context, int pageIndex) {
        return Canvas(
          path: coreInfo.filePath,
          page: coreInfo.pages[pageIndex],
          pageIndex: 0,
          textEditing: false,
          coreInfo: EditorCoreInfo.placeholder,
          currentStroke: null,
          currentStrokeDetectedShape: null,
          currentSelection: null,
          placeholder: true,
          setAsBackground: null,
          currentTool: currentTool,
          currentScale: double.minPositive,
        );
      },
      transformationController: _transformationController,
      lockPosition: widget.embedding?.lockPosition ?? false,
      onTap: _onTap,
      onDoubleTap: _onDoubleTap,
    );
    // The colour under the eyedropper, beside the pointer while picking.
    final Widget canvas = Stack(
      children: [
        canvasAlone,
        Positioned.fill(
          child: IgnorePointer(
            child: _Loupe(
              pointer: _pickPointer,
              color: _pickedColor,
              invert: InnerCanvas.invertIn(context),
            ),
          ),
        ),
      ],
    );
    if (widget.embedding != null) return canvas;

    final readonlyBanner = ReadOnlyBanner(
      coreInfo.readOnlyReason,
      action: coreInfo.readOnlyReason == .versionTooNew
          ? showVersionTooNewDialog
          : null,
    );

    final Widget toolbar = Collapsible(
      axis: isToolbarVertical ? .horizontal : .vertical,
      collapsed:
          DynamicMaterialApp.isFullscreen &&
          !stows.editorToolbarShowInFullscreen.value,
      maintainState: true,
      // Pad the screen edges the toolbar touches, but not the side facing the
      // canvas: e.g. a bottom toolbar must not get the status bar's padding,
      // which it otherwise does in fullscreen (without the app bar).
      child: SafeArea(
        top: stows.editorToolbarAlignment.value != AxisDirection.down,
        bottom: stows.editorToolbarAlignment.value != AxisDirection.up,
        left: stows.editorToolbarAlignment.value != AxisDirection.right,
        right: stows.editorToolbarAlignment.value != AxisDirection.left,
        child: Toolbar(
          readOnly: coreInfo.readOnly,
          setTool: (tool) {
            if (tool is Eraser && currentTool is Eraser) {
              // setTool(Eraser) is a special case to toggle the eraser on/off
              tool = _lastNonEraserTool;
            }

            currentTool = tool;
            _rememberPen(tool);
            if (mounted) setState(() {});
          },
          restyleSelection: _restyleSelection,
          currentTool: currentTool,
          unselect: () => _selectionOwner._unselect(),
          duplicateSelection: () => _selectionOwner._duplicateSelection(),
          copySelection: copySelection,
          pasteSelection: pasteSelection,
          deleteSelection: () => _selectionOwner._deleteSelection(),
          selectedImageOptions: _selectionOwner._selectedImageOptions,
          selectionRotation: _selectionOwner.selectionRotation,
          rotateSelectionTo: (degrees) =>
              _selectionOwner.rotateSelectionTo(degrees),
          selectionAdditions: SelectionAdditions(
            divisible: _selectionOwner._divisibleSelection,
            repeatedSize: _selectionOwner._repeatedSize,
            previewDivide: _selectionOwner._selectionAdditions.previewDivide,
            previewRepeat: _selectionOwner._selectionAdditions.previewRepeat,
            finish: _selectionOwner._selectionAdditions.finish,
          ),
          setColor: _setColor,
          pickingColor: _pickingColor,
          pickedColor: _pickedColor,
          quillFocus: quillFocus,
          textEditing: currentTool == Tool.textEditing,
          toggleTextEditing: () => setState(() {
            if (currentTool == Tool.textEditing) {
              currentTool = Pen.currentPen;
              for (final page in coreInfo.pages) {
                // unselect text, but maintain cursor position
                page.quill.controller.moveCursorToPosition(
                  page.quill.controller.selection.extentOffset,
                );
                page.quill.focusNode.unfocus();
              }
            } else {
              currentTool = Tool.textEditing;
              quillFocus.value = coreInfo.pages[currentPageIndex].quill
                ..focusNode.requestFocus();
            }
          }),
          undo: undo,
          isUndoPossible: history.canUndo,
          redo: redo,
          isRedoPossible: history.canRedo,
          toggleFingerDrawing: () {
            stows.editorFingerDrawing.value = !stows.editorFingerDrawing.value;
            lastSeenPointerCount = 0;
          },
          ruler: ruler,
          zoomWindow: zoomWindow,
          toggleZoomWindow: _toggleZoomWindow,
          pickPhoto: _pickPhotos,
          paste: paste,
          exportAsSba: exportAsSba,
          exportAsPdf: exportAsPdf,
          exportAsPdfWith: exportAsPdf,
          exportAsPng: exportAsPng,
          showExportOptions: _showExportOptions,
          importPdf: Editor.canRasterPdf ? importPdf : null,
        ),
      ),
    );

    final editorToolbarAlignment = stows.editorToolbarAlignment.value;
    // What's before the canvas (above it) reports its size, so
    // the page stays where it is when that grows or shrinks, as it does
    // when the toolbar is at the bottom or on the right.
    // (Beside a toolbar on the left, zoomed-out pages are centred across
    // what's left instead, like beside one on the right.)
    Widget before(String name, Widget child) =>
        switch (editorToolbarAlignment) {
          .up => _ReportSize(
            onLayout: (size) =>
                _sizesBeforeCanvas[(editorToolbarAlignment, name)] = size,
            child: child,
          ),
          .down || .left || .right => child,
        };
    final keptCanvas = LayoutBuilder(
      builder: (context, constraints) {
        _keepPageInPlace(editorToolbarAlignment);
        return _withSideBySide(_withZoomWindow(canvas));
      },
    );

    final Widget body;
    if (isToolbarVertical) {
      body = Row(
        textDirection: editorToolbarAlignment == .left ? .ltr : .rtl,
        children: [
          before('toolbar', toolbar),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: SafeArea(
                    left: editorToolbarAlignment != .left,
                    right: editorToolbarAlignment != .right,
                    child: keptCanvas,
                  ),
                ),
                readonlyBanner,
              ],
            ),
          ),
        ],
      );
    } else {
      body = Column(
        verticalDirection: editorToolbarAlignment == .up ? .up : .down,
        children: [
          Expanded(
            child: SafeArea(
              top: editorToolbarAlignment != .up,
              bottom: editorToolbarAlignment != .down,
              child: keptCanvas,
            ),
          ),
          before('toolbar', toolbar),
          before('banner', readonlyBanner),
        ],
      );
    }

    return ValueListenableBuilder(
      valueListenable: savingState,
      builder: (context, savingState, child) {
        // don't allow user to go back until saving is done
        return PopScope(
          canPop: savingState == .saved,
          onPopInvokedWithResult: (didPop, _) {
            switch (savingState) {
              case .waitingToSave:
                assert(!didPop);
                saveToFile(); // trigger save now
                snackBarNeedsToSaveBeforeExiting();
              case .saving:
                assert(!didPop);
                snackBarNeedsToSaveBeforeExiting();
              case .saved:
                break;
            }
          },
          child: child!,
        );
      },
      child: Scaffold(
        appBar: DynamicMaterialApp.isFullscreen
            ? null
            : AppBar(
                toolbarHeight: kToolbarHeight,
                title: widget.customTitle != null
                    ? Text(widget.customTitle!)
                    : Form(
                        key: _filenameFormKey,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        child: TextFormField(
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                          ),
                          controller: filenameTextEditingController,
                          onChanged: renameFile,
                          autofocus: needsNaming,
                          validator: _validateFilenameTextField,
                        ),
                      ),
                leading: SaveIndicator(
                  savingState: savingState,
                  triggerSave: saveToFile,
                ),
                actions: [
                  IconButton(
                    icon: const AdaptiveIcon(
                      icon: Icons.insert_page_break,
                      cupertinoIcon: CupertinoIcons.add,
                    ),
                    tooltip: t.editor.menu.insertPage,
                    onPressed: () => setState(() {
                      final currentPageIndex = this.currentPageIndex;
                      insertPageAfter(currentPageIndex);
                      CanvasGestureDetector.scrollToPage(
                        pageIndex: currentPageIndex + 1,
                        pages: coreInfo.pages,
                        screenWidth: MediaQuery.sizeOf(context).width,
                        transformationController: _transformationController,
                      );
                    }),
                  ),
                  IconButton(
                    icon: const AdaptiveIcon(
                      icon: Icons.grid_view,
                      cupertinoIcon: CupertinoIcons.rectangle_grid_2x2,
                    ),
                    tooltip: t.editor.pages,
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => AdaptiveAlertDialog(
                          title: Text(t.editor.pages),
                          content: pageManager(context),
                          actions: const [],
                        ),
                      );
                    },
                  ),
                  ValueListenableBuilder(
                    valueListenable: _showExportOptions,
                    builder: (context, showExportOptions, _) => IconButton(
                      tooltip: t.editor.toolbar.export,
                      isSelected: showExportOptions,
                      onPressed: () =>
                          _showExportOptions.value = !_showExportOptions.value,
                      icon: const AdaptiveIcon(
                        icon: Icons.share,
                        cupertinoIcon: CupertinoIcons.share,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const AdaptiveIcon(
                      icon: Icons.more_vert,
                      cupertinoIcon: CupertinoIcons.ellipsis_vertical,
                    ),
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        builder: (context) => bottomSheet(context),
                        isScrollControlled: true,
                        showDragHandle: true,
                        backgroundColor: colorScheme.surface,
                        constraints: const BoxConstraints(maxWidth: 500),
                      );
                    },
                  ),
                ],
              ),
        body: body,
        floatingActionButton:
            (DynamicMaterialApp.isFullscreen &&
                !stows.editorToolbarShowInFullscreen.value)
            ? FloatingActionButton(
                shape: platform.isCupertino ? const CircleBorder() : null,
                onPressed: () {
                  DynamicMaterialApp.setFullscreen(false, updateSystem: true);
                },
                child: const Icon(Icons.fullscreen_exit),
              )
            : null,
      ),
    );
  }

  void snackBarNeedsToSaveBeforeExiting() {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(t.editor.needsToSaveBeforeExiting)));
  }

  Widget bottomSheet(BuildContext context) {
    final Brightness brightness = Theme.brightnessOf(context);
    final invert = stows.editorAutoInvert.value && brightness == .dark;
    final int currentPageIndex = this.currentPageIndex;

    return EditorBottomSheet(
      invert: invert,
      coreInfo: coreInfo,
      currentPageIndex: currentPageIndex,
      setBackgroundPattern: (pattern) => setState(() {
        if (coreInfo.readOnly) return;
        final previous = coreInfo.backgroundPattern;
        coreInfo.backgroundPattern = pattern;
        stows.lastBackgroundPattern.value = pattern;
        history.recordChange(
          EditorHistoryItem(
            type: .backgroundPattern,
            pageIndex: currentPageIndex,
            backgroundPatternChange: Change(
              previous: previous,
              current: pattern,
            ),
            strokes: [],
            images: [],
          ),
        );
        autosaveAfterDelay();
      }),
      setLineHeight: (lineHeight) => setState(() {
        if (coreInfo.readOnly) return;
        coreInfo.lineHeight = lineHeight;
        stows.lastLineHeight.value = lineHeight;
        // A whole-unit spacing replaces an exact one.
        _setPatternLayout(coreInfo.patternLayout.withoutSpacing());
        autosaveAfterDelay();
      }),
      setPatternLayout: (layout) => setState(() {
        if (coreInfo.readOnly) return;
        _setPatternLayout(layout);
        autosaveAfterDelay();
      }),
      setLineThickness: (lineThickness) => setState(() {
        if (coreInfo.readOnly) return;
        coreInfo.lineThickness = lineThickness;
        stows.lastLineThickness.value = lineThickness;
        autosaveAfterDelay();
      }),
      setPagePattern: (pattern) =>
          setState(() => setPagePattern(currentPageIndex, pattern)),
      removeBackgroundImage: () {
        if (coreInfo.readOnly) return;
        _setAsBackground(coreInfo.pages[currentPageIndex], null);
      },
      redrawImage: () => setState(() {}),
      clearPage: () {
        clearPage(currentPageIndex);
      },
      clearAllPages: clearAllPages,
      redrawAndSave: () => setState(() {
        if (coreInfo.readOnly) return;
        autosaveAfterDelay();
      }),
      pickPhotos: _pickPhotos,
      importPdf: importPdf,
      pasteSelection: pasteSelection,
      openNoteSideBySide: _openNoteSideBySide,
      openPdfSideBySide: _openPdfSideBySide,
      canRasterPdf: Editor.canRasterPdf,
      getIsWatchingServer: () => _watchServerTimer?.isActive ?? false,
      setIsWatchingServer: (bool watch) {
        if (watch) {
          _watchServerTimer ??= Timer.periodic(
            const Duration(seconds: 5),
            (_) => _refreshCurrentNote(),
          );
          if (coreInfo.readOnlyReason != .watchingServer) {
            assert(coreInfo.readOnlyReason == null);
            coreInfo.readOnlyReason = .watchingServer;
            if (mounted) setState(() {});
          }
        } else {
          _watchServerTimer?.cancel();
          _watchServerTimer = null;
          if (coreInfo.readOnlyReason == .watchingServer) {
            coreInfo.readOnlyReason = null;
            if (mounted) setState(() {});
          }
        }
      },
    );
  }

  Widget pageBuilder(BuildContext context, int pageIndex) {
    final page = coreInfo.pages[pageIndex];
    // The page itself, not its number: another editor (side by side) has
    // pages with the same numbers.
    final currentStroke = identical(Pen.currentStroke?.page, page)
        ? Pen.currentStroke
        : null;
    return Canvas(
      path: coreInfo.filePath,
      page: page,
      pageIndex: pageIndex,
      textEditing: currentTool == Tool.textEditing,
      coreInfo: coreInfo,
      currentStroke: currentStroke,
      currentStrokeDetectedShape: currentStroke != null
          ? Pen.detectedShape
          : null,
      currentSelection: () {
        final SelectResult selectResult;
        if (currentTool is SelectLasso || currentTool is SelectBox) {
          selectResult = (currentTool as Select).selectResult;
        } else {
          return null;
        }
        if (selectResult.owner != this) return null;
        if (selectResult.pageIndex != pageIndex) return null;
        return selectResult;
      }(),
      setAsBackground: (image) => _setAsBackground(page, image),
      currentTool: currentTool,
      currentScale: _transformationController.value.approxScale,
      view: _transformationController,
      overlay: zoomWindow.visible && zoomWindow.pageIndex == pageIndex
          ? (screenScale) =>
                ZoomWindowBox(zoomWindow: zoomWindow, scale: screenScale)
          : null,
    );
  }

  /// Gives page [pageIndex] its own [pattern], or the note's again if null.
  /// Changing which pattern it is, or whether it has its own, can be undone;
  /// like the note's, its spacing and layout can't.
  @visibleForTesting
  void setPagePattern(int pageIndex, PagePattern? pattern) {
    if (coreInfo.readOnly) return;
    final page = coreInfo.pages[pageIndex];
    final previous = page.pattern;
    if (previous == pattern) return;
    page.pattern = pattern;
    if (previous?.pattern != pattern?.pattern) {
      history.recordChange(
        EditorHistoryItem(
          type: .pagePattern,
          pageIndex: pageIndex,
          page: page,
          pagePatternChange: Change(previous: previous, current: pattern),
          strokes: const [],
          images: const [],
        ),
      );
    }
    autosaveAfterDelay();
  }

  Widget pageManager(BuildContext context) {
    return EditorPageManager(
      coreInfo: coreInfo,
      currentPageIndex: currentPageIndex,
      redrawAndSave: () => setState(() {
        if (coreInfo.readOnly) return;
        autosaveAfterDelay();
      }),
      insertPageAfter: insertPageAfter,
      duplicatePage: (int pageIndex) => setState(() {
        if (coreInfo.readOnly) return;
        final page = coreInfo.pages[pageIndex];
        final newPage = page.copyWith(
          strokes: page.strokes
              .map((stroke) => stroke.copy()..pageIndex += 1)
              .toList(),
          images: page.images
              .map((image) => image.copy()..pageIndex += 1)
              .toList(),
          quill: QuillStruct(
            controller: flutter_quill.QuillController(
              document: flutter_quill.Document.fromDelta(
                page.quill.controller.document.toDelta(),
              ),
              selection: const TextSelection.collapsed(offset: 0),
            ),
            focusNode: FocusNode(debugLabel: 'Quill Focus Node'),
          ),
          backgroundImage: page.backgroundImage?.copy()?..pageIndex += 1,
        );
        coreInfo.pages.insert(pageIndex + 1, newPage);
        listenToQuillChanges(newPage.quill, pageIndex + 1);
        history.recordChange(
          EditorHistoryItem(
            type: .insertPage,
            pageIndex: pageIndex + 1,
            strokes: const [],
            images: const [],
            page: newPage,
          ),
        );
        autosaveAfterDelay();
      }),
      clearPage: clearPage,
      rotatePage: rotatePage,
      stretchPage: stretchPage,
      useNotePattern: (pageIndex) =>
          setState(() => setPagePattern(pageIndex, null)),
      deletePage: (int pageIndex) => setState(() {
        if (coreInfo.readOnly) return;
        final page = coreInfo.pages.removeAt(pageIndex);
        createPage(pageIndex - 1);
        history.recordChange(
          EditorHistoryItem(
            type: .deletePage,
            pageIndex: pageIndex,
            strokes: const [],
            images: const [],
            page: page,
          ),
        );
        autosaveAfterDelay();
      }),
      transformationController: _transformationController,
    );
  }

  /// Turns page [pageIndex] a quarter turn clockwise with what's on it,
  /// keeping its scale: its width and height swap. Images move with the page
  /// but keep their own orientation (images can't be turned); typed text
  /// stays and flows across the new width.
  void rotatePage(int pageIndex) {
    if (coreInfo.readOnly) return;
    final page = coreInfo.pages[pageIndex];
    final height = page.size.height;
    final turnedSize = page.size.flipped;

    // Clockwise around (height / 2, height / 2), which takes (x, y) to
    // (height - y, x): the left side becomes the top.
    final turn = SelectionTransform(
      origin: Offset(height / 2, height / 2),
      rotation: pi / 2,
    );
    Rect turnedBox(Rect rect) => .fromLTRB(
      height - rect.bottom,
      rect.left,
      height - rect.top,
      rect.right,
    );
    // How far to shift a side from [start] to [end] to keep it on a page
    // [length] long, where it fits.
    double into(double start, double end, double length) {
      final shift = min(0.0, length - end);
      return start + shift < 0 ? -start : shift;
    }

    Rect movedImage(Rect rect) {
      final moved = Rect.fromCenter(
        center: turnedBox(rect).center,
        width: rect.width,
        height: rect.height,
      );
      return moved.shift(
        Offset(
          into(moved.left, moved.right, turnedSize.width),
          into(moved.top, moved.bottom, turnedSize.height),
        ),
      );
    }

    final imageRectChange = {
      for (final image in page.images)
        image: Change(
          previous: image.dstRect,
          current: movedImage(image.dstRect),
        ),
    };
    if (page.backgroundImage case final background?) {
      imageRectChange[background] = Change(
        previous: background.dstRect,
        current: turnedBox(background.dstRect),
      );
    }
    _recordPageReshape(
      EditorHistoryItem(
        type: .reshapePage,
        pageIndex: pageIndex,
        strokes: List.of(page.strokes),
        replacementStrokes: [
          for (final stroke in page.strokes) turn.apply(stroke)..page = page,
        ],
        images: imageRectChange.keys.toList(),
        imageRectChange: imageRectChange,
        quarterTurns: 1,
      ),
    );
  }

  /// Stretches page [pageIndex] to the other orientation (portrait to
  /// landscape or back): its width and height swap, and its background,
  /// ink and images stretch to the new edges. The background is then drawn
  /// filling the page (see [EditorImage.backgroundFit]); typed text stays and
  /// flows across the new width.
  void stretchPage(int pageIndex) {
    if (coreInfo.readOnly) return;
    final page = coreInfo.pages[pageIndex];
    final stretchedSize = page.size.flipped;
    // Pens keep their size, as when they're used on the stretched page.
    final stretch = SelectionTransform(
      scaleX: stretchedSize.width / page.size.width,
      scaleY: stretchedSize.height / page.size.height,
      widthScale: 1,
    );
    final background = page.backgroundImage;
    final imageRectChange = {
      for (final image in [...page.images, ?background])
        image: Change(
          previous: image.dstRect,
          current: stretch.applyToRect(image.dstRect),
        ),
    };
    _recordPageReshape(
      EditorHistoryItem(
        type: .reshapePage,
        pageIndex: pageIndex,
        strokes: List.of(page.strokes),
        replacementStrokes: [
          for (final stroke in page.strokes) stretch.apply(stroke)..page = page,
        ],
        images: imageRectChange.keys.toList(),
        imageRectChange: imageRectChange,
        quarterTurns: 0,
        backgroundFitChange: background == null
            ? null
            : Change(previous: background.backgroundFit, current: .fill),
      ),
    );
  }

  /// Reshapes a page as [item] says, as one undo step.
  void _recordPageReshape(EditorHistoryItem item) {
    setState(() {
      SelectLasso.currentSelect.unselect();
      SelectBox.currentSelect.unselect();
      _reshapePage(item);
    });
    history.recordChange(item);
    autosaveAfterDelay();
  }

  /// Reshapes a page as [item] (see [EditorHistoryItemType.reshapePage])
  /// says.
  void _reshapePage(EditorHistoryItem item) {
    final page = coreInfo.pages[item.pageIndex];
    // Turning and stretching both swap the page's width and height.
    page.size = page.size.flipped;
    if (page.backgroundImage case final background?) {
      background.quarterTurns =
          (background.quarterTurns + item.quarterTurns!) % 4;
      if (item.backgroundFitChange case final change?) {
        background.backgroundFit = change.current;
      }
    }
    _swapStrokes(item.strokes, item.replacementStrokes);
    for (final MapEntry(key: image, value: change)
        in item.imageRectChange!.entries) {
      image.dstRect = change.current;
    }
  }

  /// The page reshape that takes back [item]'s.
  EditorHistoryItem _reversedPageReshape(EditorHistoryItem item) =>
      item.copyWith(
        strokes: item.replacementStrokes,
        replacementStrokes: item.strokes,
        imageRectChange: item.imageRectChange!.map(
          (image, change) => MapEntry(image, change.reverse()),
        ),
        quarterTurns: -item.quarterTurns!,
        backgroundFitChange: item.backgroundFitChange?.reverse(),
      );

  void insertPageAfter(int pageIndex) => setState(() {
    if (coreInfo.readOnly) return;
    final page = EditorPage();
    coreInfo.pages.insert(pageIndex + 1, page);
    listenToQuillChanges(page.quill, pageIndex + 1);
    history.recordChange(
      EditorHistoryItem(
        type: .insertPage,
        pageIndex: pageIndex + 1,
        strokes: const [],
        images: const [],
        page: page,
      ),
    );
    autosaveAfterDelay();
  });

  void clearPage(int pageIndex) {
    if (coreInfo.readOnly) return;
    final page = coreInfo.pages[pageIndex];
    setState(() {
      final removedStrokes = page.strokes.toList();
      final removedImages = page.images.toList();
      page.strokes.clear();
      page.images.clear();
      removeExcessPages();
      history.recordChange(
        EditorHistoryItem(
          type: .erase,
          pageIndex: pageIndex,
          strokes: removedStrokes,
          images: removedImages,
        ),
      );
      autosaveAfterDelay();
    });
  }

  void clearAllPages() {
    if (coreInfo.readOnly) return;
    setState(() {
      final removedStrokes = <Stroke>[];
      final removedImages = <EditorImage>[];
      for (final page in coreInfo.pages) {
        removedStrokes.addAll(page.strokes);
        removedImages.addAll(page.images);
        page.strokes.clear();
        page.images.clear();
      }
      removeExcessPages();
      history.recordChange(
        EditorHistoryItem(
          type: .erase,
          pageIndex: 0,
          strokes: removedStrokes,
          images: removedImages,
        ),
      );
    });
    autosaveAfterDelay();
  }

  Future<void> showVersionTooNewDialog() async {
    final disableReadOnly =
        await showDialog(
          context: context,
          builder: (context) => AdaptiveAlertDialog(
            title: Text(t.editor.versionTooNew.title),
            content: Text(t.editor.versionTooNew.subtitle),
            actions: [
              CupertinoDialogAction(
                child: Text(t.common.cancel),
                onPressed: () => Navigator.pop(context, false),
              ),
              CupertinoDialogAction(
                child: Text(t.editor.versionTooNew.allowEditing),
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ) ??
        false;

    if (!mounted) return;
    if (!disableReadOnly) return;

    if (coreInfo.readOnlyReason == .versionTooNew) {
      coreInfo.readOnlyReason = null;
      if (mounted) setState(() {});
    }
  }

  late int _lastCurrentPageIndex = coreInfo.initialPageIndex ?? 0;

  /// The index of the page that is currently centered on screen.
  int get currentPageIndex {
    if (!mounted) return _lastCurrentPageIndex;

    final screenWidth = MediaQuery.sizeOf(context).width;

    return _lastCurrentPageIndex = getPageIndexFromScrollPosition(
      scrollY: -scrollY,
      screenWidth: screenWidth,
      pages: coreInfo.pages,
    );
  }

  @visibleForTesting
  static int getPageIndexFromScrollPosition({
    required double scrollY,
    required double screenWidth,
    required List<EditorPage> pages,
  }) {
    for (int pageIndex = 0; pageIndex < pages.length; pageIndex++) {
      final bottomOfPage = CanvasGestureDetector.getTopOfPage(
        pageIndex: pageIndex + 1, // top of next page
        pages: pages,
        screenWidth: screenWidth,
      );

      if (scrollY < bottomOfPage) {
        return pageIndex;
      }
    }
    // below the last page
    return pages.length - 1;
  }

  @override
  void dispose() {
    unawaited(_cleanUpAsync());

    DynamicMaterialApp.removeFullscreenListener(_setState);

    _delayedSaveTimer?.cancel();
    _watchServerTimer?.cancel();
    _hoverOutlineTimer?.cancel();
    unawaited(_noteDownloadSubscription?.cancel());
    if (Pen.onDetectedShapeChanged == _setState) {
      Pen.onDetectedShapeChanged = null;
    }
    if (Pen.onHeldStill == _showHeldStill) Pen.onHeldStill = null;
    _lastSeenPointerCountTimer?.cancel();
    ruler.dispose();
    zoomWindow.dispose();
    sideBySide.dispose();
    _showExportOptions.dispose();

    _removeKeybindings();
    if (_shortcutTarget == this) _shortcutTarget = null;

    // manually save pen properties since the listeners don't fire if a property is changed
    stows.lastFountainPenOptions.notifyListeners();
    stows.lastBallpointPenOptions.notifyListeners();
    stows.lastHighlighterOptions.notifyListeners();
    stows.lastPencilOptions.notifyListeners();

    super.dispose();
  }

  Future<void> _cleanUpAsync() async {
    try {
      if (_renameTimer?.isActive ?? false) {
        _renameTimer!.cancel();
        await _renameFileNow();
        filenameTextEditingController.dispose();
      }
      // A save may still be making the preview (see [saveToFile]).
      await _saving;
      await saveToFile();
    } finally {
      coreInfo.dispose();
    }
  }
}

/// What can be done with an anchor of a selected shape (see
/// [EditorState._tapAnchor]).
enum _AnchorAction {
  corner,
  smooth,
  delete;

  String get label => switch (this) {
    corner => t.editor.shapes.corner,
    smooth => t.editor.shapes.smooth,
    delete => t.editor.shapes.deletePoint,
  };
}

/// A resize, rotation or thickness change of a selection in progress: the
/// selection as it was when it started, which each step transforms anew.
class _SelectionChange {
  new(
    this.select, {
    this.handle,
    this.box,
    this.start,
    this.shapeHandles,
    this.shapeHandle,
  }) : strokes = List.of(select.selectResult.strokes),
       imageRects = {
         for (final image in select.selectResult.images) image: image.dstRect,
       },
       imageRotations = {
         for (final image in select.selectResult.images) image: image.rotation,
       },
       path = select.selectResult.path;

  final Select select;

  /// The handle being dragged, the box it's on and where the drag started,
  /// or null for a thickness change.
  final SelectionHandle? handle;
  final SelectionBox? box;
  final Offset? start;

  /// The handle on the selected shape being dragged and the handles it's
  /// one of, or null if it isn't a reshape.
  final ShapeHandles? shapeHandles;
  final ShapeHandle? shapeHandle;

  /// The ruler side a reshaped anchor is dragged along, if any.
  RulerSnap? rulerSnap;

  /// Whether the handle has been dragged far enough to reshape (see
  /// [EditorState._reshapeSelection]).
  var reshaping = false;

  /// The shape the selected one was changed to, if it was reshaped.
  StrokeShape? _reshaped;

  /// Whether the selection is as it was.
  bool get isUnchanged =>
      transform.isIdentity &&
      (_reshaped == null || _reshaped == StrokeShape.of(strokes.single)) &&
      !_restyled;

  /// Whether the selected strokes were restyled (see [restyle]).
  var _restyled = false;

  /// Makes the selected strokes (on [page]) look drawn with [pen] (see
  /// [Pen.restyle]).
  void restyle(EditorPage page, Pen pen) {
    final restyled = [for (final stroke in strokes) pen.restyle(stroke)];
    if (restyled.contains(null)) return;
    _restyled = true;
    _replaceSelected(page, restyled.cast());
    select.selectResult.path = path;
  }

  /// Changes the selected shape (on [page]) to [shape].
  void reshape(EditorPage page, StrokeShape shape) {
    _reshaped = shape;
    final reshaped = Pen.shapeStroke(strokes.single, shape);
    _replaceSelected(page, [reshaped]);
    select.selectResult.path = Path()..addPath(reshaped.lowQualityPath, .zero);
  }

  /// The selection as it was.
  final List<Stroke> strokes;
  final Map<EditorImage, Rect> imageRects;
  final Map<EditorImage, double> imageRotations;
  final Path path;

  /// The change so far.
  var transform = SelectionTransform.identity;

  /// Changes the selection (on [page]) as it was by [transform].
  void update(EditorPage page, SelectionTransform transform) {
    this.transform = transform;
    _replaceSelected(page, [
      for (final stroke in strokes) transform.apply(stroke),
    ]);
    for (final MapEntry(key: image, value: rect) in imageRects.entries) {
      final moved = transform.applyToImage(rect, imageRotations[image]!);
      image
        ..dstRect = moved.rect
        ..rotation = moved.rotation;
    }
    final result = select.selectResult;
    result.path = path.transform(transform.matrix);
    if (box case final box?) result.box = box.copyWith(transform: transform);
  }

  /// Puts the selection (on [page]) back as it was.
  void revert(EditorPage page) {
    transform = SelectionTransform.identity;
    _replaceSelected(page, strokes);
    for (final MapEntry(key: image, value: rect) in imageRects.entries) {
      image
        ..dstRect = rect
        ..rotation = imageRotations[image]!;
    }
    select.selectResult.path = path;
  }

  /// Puts [replacements] in place of the selected strokes on [page].
  void _replaceSelected(EditorPage page, List<Stroke> replacements) {
    final selected = select.selectResult.strokes;
    for (var i = 0; i < replacements.length; i++) {
      final index = page.strokes.indexOf(selected[i]);
      if (index != -1) page.strokes[index] = replacements[i];
    }
    selected
      ..clear()
      ..addAll(replacements);
    page.redrawStrokes();
  }
}

/// [child], telling [onLayout] its size whenever it's laid out.
class _ReportSize extends SingleChildRenderObjectWidget {
  const new({required this.onLayout, required super.child});

  final ValueChanged<Size> onLayout;

  @override
  _RenderReportSize createRenderObject(BuildContext context) =>
      _RenderReportSize(onLayout);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderReportSize renderObject,
  ) => renderObject.onLayout = onLayout;
}

class _RenderReportSize extends RenderProxyBox {
  _RenderReportSize(this.onLayout);

  ValueChanged<Size> onLayout;

  @override
  void performLayout() {
    super.performLayout();
    onLayout(size);
  }
}

/// A colour being picked with the eyedropper (see
/// [EditorState._startColorPick]).
class _ColorPick {
  new({
    required this.page,
    required this.position,
    required this.reach,
    required this.invert,
  });

  final EditorPage page;

  /// Where the pointer is on [page].
  Offset position;

  /// How far from ink a touch still takes its colour, in page units.
  final double reach;

  /// Whether the page is drawn with inverted colours (dark mode), which
  /// [pixels] are undone from.
  final bool invert;

  /// [page] as drawn, once read.
  _DrawnPixels? pixels;

  /// The colour at [position]: the ink's (within [reach]), else the fill's,
  /// else the pixel drawn there; null until the page is read.
  Color? get color =>
      EditorState._strokeColorAt(page, position, reach) ??
      pixels?.at(position)?.withInversion(invert);
}

/// A drawn page's pixels, one per page unit.
class _DrawnPixels {
  new(this.bytes, this.width, this.height);

  final ByteData bytes;
  final int width, height;

  /// The opaque colour at [position], or null outside.
  Color? at(Offset position) {
    final x = position.dx.floor(), y = position.dy.floor();
    if (x < 0 || y < 0 || x >= width || y >= height) return null;
    final i = (y * width + x) * 4;
    return Color.fromARGB(
      255,
      bytes.getUint8(i),
      bytes.getUint8(i + 1),
      bytes.getUint8(i + 2),
    );
  }
}

/// A circle filled with [color] beside (above) [pointer], while both are
/// set: the colour under the eyedropper, which a finger or the cursor would
/// otherwise hide. Inside the area it's given.
class _Loupe extends StatelessWidget {
  const new({required this.pointer, required this.color, required this.invert});

  /// Where the pointer is, globally.
  final ValueListenable<Offset?> pointer;

  /// The colour picked (as saved, see [invert]).
  final ValueListenable<Color?> color;

  /// Whether pages are drawn inverted, as the colour is shown.
  final bool invert;

  /// How big the circle is: as big as something to touch, so it shows
  /// past a finger.
  static const diameter = kMinInteractiveDimension;

  /// How thick its ring is.
  static const ring = 3.0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([pointer, color]),
      builder: (context, _) {
        final at = pointer.value, picked = color.value;
        final box = context.findRenderObject() as RenderBox?;
        if (at == null || picked == null || box == null || !box.hasSize) {
          return const SizedBox.shrink();
        }
        final local = box.globalToLocal(at);
        // Above the pointer, by a circle's height, inside the area.
        final center = Offset(
          local.dx.clamp(
            diameter / 2,
            max(diameter / 2, box.size.width - diameter / 2),
          ),
          (local.dy - diameter).clamp(
            diameter / 2,
            max(diameter / 2, box.size.height - diameter / 2),
          ),
        );
        return Stack(
          children: [
            Positioned.fromRect(
              rect: Rect.fromCircle(center: center, radius: diameter / 2),
              child: DecoratedBox(
                key: const ValueKey('eyedropperLoupe'),
                decoration: BoxDecoration(
                  color: picked.withInversion(invert),
                  shape: .circle,
                  border: Border.all(color: colorScheme.onSurface, width: ring),
                  boxShadow: kElevationToShadow[4],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

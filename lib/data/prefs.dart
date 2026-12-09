import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perfect_freehand/perfect_freehand.dart';
import 'package:saber/components/canvas/ruler.dart';
import 'package:saber/components/canvas/zoom_window.dart';
import 'package:saber/components/home/home_layout_button.dart';
import 'package:saber/components/home/sort_button.dart';
import 'package:saber/components/navbar/responsive_navbar.dart';
import 'package:saber/data/codecs/base64_codec.dart';
import 'package:saber/data/editor/page.dart';
import 'package:saber/data/editor/pattern_layout.dart';
import 'package:saber/data/editor/pdf_quality.dart';
import 'package:saber/data/flavor_config.dart';
import 'package:saber/data/quota.dart';
import 'package:saber/data/sentry/sentry_consent.dart';
import 'package:saber/data/tools/double_tap_to_erase.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/line_style.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/scribble_erase.dart';
import 'package:saber/data/tools/shape_placer.dart';
import 'package:saber/data/tools/tool_tabs.dart';
import 'package:saber/pages/editor/side_by_side.dart';
import 'package:sbn/canvas_background_pattern.dart';
import 'package:sbn/tool_id.dart';
import 'package:stow/stow.dart';
import 'package:stow_codecs/stow_codecs.dart';
import 'package:stow_plain/stow_plain.dart';
import 'package:stow_secure/stow_secure.dart';

/// If false, all stows are stuck at their default values.
var _isOnMainIsolate = false;

final stows = Stows();

class Stows {
  new() {
    recentColorsLength.addListener(() {
      // truncate if needed
      while (recentColorsLength.value < recentColorsPositioned.value.length) {
        // remove oldest color
        final removed = recentColorsChronological.value.removeAt(0);
        recentColorsPositioned.value.remove(removed);
      }
    });
  }

  /// Call this before [runApp] to set [_isOnMainIsolate] to true.
  static void markAsOnMainIsolate() {
    _isOnMainIsolate = true;
  }

  final log = Logger('Stows');

  final customDataDir = PlainStow<String?>(
    'customDataDir',
    null,
    volatile: !_isOnMainIsolate,
  );

  final allowInsecureConnections = SecureStow.bool(
    'allowInsecureConnections',
    false,
    volatile: !_isOnMainIsolate,
  );
  final url = SecureStow('url', '', volatile: !_isOnMainIsolate);
  final username = SecureStow('username', '', volatile: !_isOnMainIsolate);

  /// the password used to login to Nextcloud
  final ncPassword = SecureStow('ncPassword', '', volatile: !_isOnMainIsolate);

  /// the password used to encrypt/decrypt notes
  final encPassword = SecureStow(
    'encPassword',
    '',
    volatile: !_isOnMainIsolate,
  );

  /// Whether the user is logged in and has provided both passwords.
  /// Please ensure that the relevant Prefs are loaded before using this.
  bool get loggedIn =>
      username.value.isNotEmpty &&
      ncPassword.value.isNotEmpty &&
      encPassword.value.isNotEmpty;

  final key = SecureStow('key', '', volatile: !_isOnMainIsolate);
  final iv = SecureStow('iv', '', volatile: !_isOnMainIsolate);

  final pfp = PlainStow<Uint8List?>(
    'pfp',
    null,
    codec: const Base64StowCodec(),
    volatile: !_isOnMainIsolate,
  );
  final syncInBackground = PlainStow(
    'syncInBackground',
    true,
    volatile: !_isOnMainIsolate,
  );

  final appTheme = PlainStow(
    'appTheme',
    ThemeMode.system,
    codec: const EnumCodec(ThemeMode.values),
    volatile: !_isOnMainIsolate,
  );

  /// The type of platform to theme. Default value is [defaultTargetPlatform].
  final platform = PlainStow(
    'platform',
    defaultTargetPlatform,
    codec: const EnumCodec(TargetPlatform.values),
    volatile: !_isOnMainIsolate,
  );
  final layoutSize = PlainStow(
    'layoutSize',
    LayoutSize.auto,
    codec: LayoutSize.codec,
    volatile: !_isOnMainIsolate,
  );

  /// The accent color of the app. If 0, the system accent color will be used.
  final accentColor = PlainStow<Color?>(
    'accentColor',
    null,
    codec: const ColorCodec(),
    volatile: !_isOnMainIsolate,
  );
  final hyperlegibleFont = PlainStow(
    'hyperlegibleFont',
    false,
    volatile: !_isOnMainIsolate,
  );

  final editorToolbarAlignment = PlainStow(
    'editorToolbarAlignment',
    AxisDirection.down,
    codec: const EnumCodec(AxisDirection.values),
    volatile: !_isOnMainIsolate,
  );
  final editorToolbarShowInFullscreen = PlainStow(
    'editorToolbarShowInFullscreen',
    true,
    volatile: !_isOnMainIsolate,
  );
  final editorFingerDrawing = PlainStow(
    'editorFingerDrawing',
    true,
    volatile: !_isOnMainIsolate,
  );
  final editorAutoInvert = PlainStow(
    'editorAutoInvert',
    true,
    volatile: !_isOnMainIsolate,
  );
  final preferGreyscale = PlainStow(
    'preferGreyscale',
    false,
    volatile: !_isOnMainIsolate,
  );
  final editorPromptRename = PlainStow(
    'editorPromptRename',
    isDesktop,
    volatile: !_isOnMainIsolate,
  );
  final autosaveDelay = PlainStow(
    'autosaveDelay',
    10000,
    volatile: !_isOnMainIsolate,
  );

  /// Whether saving a note also checks the server for changes.
  final syncOnSave = PlainStow('syncOnSave', true, volatile: !_isOnMainIsolate);

  /// Logical pixels per inch of the screen for showing pages at real size,
  /// or -1 to use the value reported by the platform (or a typical one).
  final screenDpi = PlainStow('screenDpi', -1.0, volatile: !_isOnMainIsolate);

  /// The physical width (mm) that "real size" zoom shows a default page at,
  /// see [EditorPage.paperWidthsMm].
  final realSizeWidthMm = PlainStow(
    'realSizeWidthMm',
    EditorPage.defaultWidthMm,
    volatile: !_isOnMainIsolate,
  );

  /// How often (in seconds) to check the server for changes while the app is
  /// open, or -1 to only check on startup, resume and save.
  final syncPullInterval = PlainStow(
    'syncPullInterval',
    60,
    volatile: !_isOnMainIsolate,
  );

  /// How long (ms) to hold a pen still before its stroke becomes a shape,
  /// or -1 to disable "hold to shape".
  final holdToShapeDelay = PlainStow(
    'holdToShapeDelay',
    1000,
    volatile: !_isOnMainIsolate,
  );

  /// Whether recognised shapes are tidied (see `ShapeRecognizer.recognize`).
  final tidyShapes = PlainStow('tidyShapes', true, volatile: !_isOnMainIsolate);
  final shapeRecognitionDelay = PlainStow(
    'shapeRecognitionDelay',
    500,
    volatile: !_isOnMainIsolate,
  );
  final autoStraightenLines = PlainStow(
    'autoStraightenLines',
    true,
    volatile: !_isOnMainIsolate,
  );

  final printPageIndicators = PlainStow(
    'printPageIndicators',
    false,
    volatile: !_isOnMainIsolate,
  );

  final maxImageSize = PlainStow<double>(
    'maxImageSize',
    1000,
    volatile: !_isOnMainIsolate,
  );

  final autoClearWhiteboardOnExit = PlainStow(
    'autoClearWhiteboardOnExit',
    false,
    volatile: !_isOnMainIsolate,
  );

  final disableEraserAfterUse = PlainStow(
    'disableEraserAfterUse',
    false,
    volatile: !_isOnMainIsolate,
  );

  /// Whether the zoom window moves on when a stroke ends in its margin,
  /// see [ZoomWindow.autoAdvance].
  final zoomWindowAutoAdvance = PlainStow(
    'zoomWindowAutoAdvance',
    true,
    volatile: !_isOnMainIsolate,
  );

  /// How much of the canvas's height the zoom window's panel takes, see
  /// [ZoomWindow.panelFraction].
  final zoomWindowPanelFraction = PlainStow(
    'zoomWindowPanelFraction',
    1 / 3,
    volatile: !_isOnMainIsolate,
  );

  /// How much of the editor the second pane takes when two notes (or a note
  /// and a PDF) are side by side, see [SideBySide.fraction].
  final sideBySideFraction = PlainStow(
    'sideBySideFraction',
    0.5,
    volatile: !_isOnMainIsolate,
  );

  /// Which input switches to the eraser by double-tapping, by name, see
  /// [DoubleTapToErase].
  final doubleTapToErase = PlainStow(
    'doubleTapToErase',
    DoubleTapToErase.finger.name,
    volatile: !_isOnMainIsolate,
  );

  /// What was picked last in the highlighter's tab ([MarkerKind.name]),
  /// see [ToolTabs.marker].
  final lastMarkerTab = PlainStow(
    'lastMarkerTab',
    MarkerKind.highlighter.name,
    volatile: !_isOnMainIsolate,
  );

  /// Whether the pencil (rather than the fountain pen or ballpoint) was
  /// picked last in the pen's tab, see [ToolTabs.pen].
  final lastPenTabIsPencil = PlainStow(
    'lastPenTabIsPencil',
    false,
    volatile: !_isOnMainIsolate,
  );

  /// Whether the pen's tab draws as a shape pen: each stroke becomes the
  /// shape it's recognised as when lifted, see [ToolTabs.drawsShapes].
  final lastPenTabShapes = PlainStow(
    'lastPenTabShapes',
    false,
    volatile: !_isOnMainIsolate,
  );

  /// Whether the pencil's size follows the pressure, like the fountain
  /// pen's, or stays the same, like the ballpoint's.
  final lastPencilPressure = PlainStow(
    'lastPencilPressure',
    true,
    volatile: !_isOnMainIsolate,
  );

  /// [ShapeSample.name] of the shape placed last, and how many corners a
  /// polygon or star gets (see [ShapePlacer]).
  /// [ShapeSample.name]s of the shape picked last in each
  /// [ShapeCategory], see [ShapePlacer.lastIn].
  final lastShapeInCategories = PlainStow(
    'lastShapeInCategories',
    <String>[],
    volatile: !_isOnMainIsolate,
  );
  final lastShapeSample = PlainStow(
        'lastShapeSample',
        'rectangle',
        volatile: !_isOnMainIsolate,
      ),
      lastShapeCorners = PlainStow(
        'lastShapeCorners',
        5,
        volatile: !_isOnMainIsolate,
      );

  /// The Fill tool's colour (ARGB) and how opaque it fills.
  final lastFillColor = PlainStow(
        'lastFillColor',
        Colors.lightBlue.toARGB32(),
        volatile: !_isOnMainIsolate,
      ),
      lastFillOpacity = PlainStow(
        'lastFillOpacity',
        0.4,
        volatile: !_isOnMainIsolate,
      );

  /// Whether scribbling over strokes with a pen erases them,
  /// see [ScribbleErase].
  final scribbleToErase = PlainStow(
    'scribbleToErase',
    false,
    volatile: !_isOnMainIsolate,
  );
  final hideFingerDrawingToggle = PlainStow(
    'hideFingerDrawingToggle',
    false,
    volatile: !_isOnMainIsolate,
  );

  /// People don't know to turn off finger drawing when using a stylus,
  /// so we can do it automatically.
  final autoDisableFingerDrawingWhenStylusDetected = PlainStow(
    'autoDisableFingerDrawingWhenStylusDetected',
    true,
    volatile: !_isOnMainIsolate,
  );

  final recentColorsChronological = PlainStow(
    'recentColorsChronological',
    <String>[],
    volatile: !_isOnMainIsolate,
  );
  final recentColorsPositioned = PlainStow(
    'recentColorsPositioned',
    <String>[],
    volatile: !_isOnMainIsolate,
  );
  final pinnedColors = PlainStow(
    'pinnedColors',
    <String>[],
    volatile: !_isOnMainIsolate,
  );
  final recentColorsDontSavePresets = PlainStow(
    'dontSavePresetColors',
    false,
    volatile: !_isOnMainIsolate,
  );
  final recentColorsLength = PlainStow(
    'recentColorsLength',
    5,
    volatile: !_isOnMainIsolate,
  );

  final lastTool = PlainStow(
    'lastTool',
    ToolId.fountainPen,
    codec: ToolId.codec,
    volatile: !_isOnMainIsolate,
  );
  final lastEraserSize = PlainStow(
    'lastEraserSize',
    5.0,
    volatile: !_isOnMainIsolate,
  );
  final lastEraserAreaMode = PlainStow(
    'lastEraserAreaMode',
    false,
    volatile: !_isOnMainIsolate,
  );

  /// What the eraser erases, an [EraserFilter.name].
  final lastEraserFilter = PlainStow(
    'lastEraserFilter',
    'everything',
    volatile: !_isOnMainIsolate,
  );
  final lastSelectBoxMode = PlainStow(
    'lastSelectBoxMode',
    false,
    volatile: !_isOnMainIsolate,
  );

  /// The [RulerShape] last picked, by name.
  final lastRulerShape = PlainStow(
    'lastRulerShape',
    RulerShape.ruler.name,
    volatile: !_isOnMainIsolate,
  );

  /// The [RulerUnit] of a ruler's marks, by name.
  final rulerUnit = PlainStow(
    'rulerUnit',
    RulerUnit.mm.name,
    volatile: !_isOnMainIsolate,
  );

  /// The [AngleUnit] a ruler's angle and protractor show, by name.
  final rulerAngleUnit = PlainStow(
    'rulerAngleUnit',
    AngleUnit.degrees.name,
    volatile: !_isOnMainIsolate,
  );

  /// The printer exported pages are for, see [PrinterSetup.encode].
  final printerSetup = PlainStow(
    'printerSetup',
    '',
    volatile: !_isOnMainIsolate,
  );

  /// How sharp and how big PDF exports are by default: the name of one of
  /// [PdfQuality.presets] (the export bar's *PDF+* chooses each time).
  final pdfQuality = PlainStow(
    'pdfQuality',
    PdfQuality.defaultName,
    volatile: !_isOnMainIsolate,
  );

  /// Whether pages show a shaded strip where the printer set up can't print
  /// (see [PrinterSetup.printedPart]).
  final showPrinterStrip = PlainStow(
    'showPrinterStrip',
    true,
    volatile: !_isOnMainIsolate,
  );

  /// How solid a ruler's body is (0 to 1), so the page shows through it.
  final rulerOpacity = PlainStow(
    'rulerOpacity',
    0.85,
    volatile: !_isOnMainIsolate,
  );

  /// Millimetres (on the page) between a ruler's marks in
  /// [RulerUnit.custom].
  final rulerMarkSpacingMm = PlainStow(
    'rulerMarkSpacingMm',
    1.0,
    volatile: !_isOnMainIsolate,
  );

  /// How close (in logical pixels) to a ruler's side a stroke has to start,
  /// on either side of it, to be drawn along it.
  final rulerSnapDistance = PlainStow(
    'rulerSnapDistance',
    16.0,
    volatile: !_isOnMainIsolate,
  );
  static StrokeOptions _strokeOptionsFromJson(Object json) =>
      StrokeOptions.fromJson(json as Map<String, dynamic>);
  final lastFountainPenOptions = PlainStow.json(
        'lastFountainPenProperties',
        Pen.fountainPenOptions,
        fromJson: _strokeOptionsFromJson,
        volatile: !_isOnMainIsolate,
      ),
      lastBallpointPenOptions = PlainStow.json(
        'lastBallpointPenProperties',
        Pen.ballpointPenOptions,
        fromJson: _strokeOptionsFromJson,
        volatile: !_isOnMainIsolate,
      ),
      lastHighlighterOptions = PlainStow.json(
        'lastHighlighterProperties',
        Pen.highlighterOptions,
        fromJson: _strokeOptionsFromJson,
        volatile: !_isOnMainIsolate,
      ),
      lastPencilOptions = PlainStow.json(
        'lastPencilProperties',
        Pen.pencilOptions,
        fromJson: _strokeOptionsFromJson,
        volatile: !_isOnMainIsolate,
      );

  /// [LineStyle.name] of the last style used with each pen.
  final lastFountainPenLineStyle = PlainStow(
        'lastFountainPenLineStyle',
        LineStyle.solid.name,
        volatile: !_isOnMainIsolate,
      ),
      lastBallpointPenLineStyle = PlainStow(
        'lastBallpointPenLineStyle',
        LineStyle.solid.name,
        volatile: !_isOnMainIsolate,
      ),
      lastPencilLineStyle = PlainStow(
        'lastPencilLineStyle',
        LineStyle.solid.name,
        volatile: !_isOnMainIsolate,
      );

  /// The last [Pen.lineGap] used with each pen.
  final lastFountainPenLineGap = PlainStow(
        'lastFountainPenLineGap',
        LineStyle.defaultGap,
        volatile: !_isOnMainIsolate,
      ),
      lastBallpointPenLineGap = PlainStow(
        'lastBallpointPenLineGap',
        LineStyle.defaultGap,
        volatile: !_isOnMainIsolate,
      ),
      lastPencilLineGap = PlainStow(
        'lastPencilLineGap',
        LineStyle.defaultGap,
        volatile: !_isOnMainIsolate,
      );

  /// The opacity (0 to 1) of the last strokes drawn with each pen.
  final lastFountainPenOpacity = PlainStow(
        'lastFountainPenOpacity',
        1.0,
        volatile: !_isOnMainIsolate,
      ),
      lastBallpointPenOpacity = PlainStow(
        'lastBallpointPenOpacity',
        1.0,
        volatile: !_isOnMainIsolate,
      ),
      lastPencilOpacity = PlainStow(
        'lastPencilOpacity',
        1.0,
        volatile: !_isOnMainIsolate,
      );
  final lastFountainPenColor = PlainStow(
        'lastFountainPenColor',
        Colors.black.toARGB32(),
        volatile: !_isOnMainIsolate,
      ),
      lastBallpointPenColor = PlainStow(
        'lastBallpointPenColor',
        Colors.black.toARGB32(),
        volatile: !_isOnMainIsolate,
      ),
      lastHighlighterColor = PlainStow(
        'lastHighlighterColor',
        Colors.yellow.withAlpha(Highlighter.alpha).toARGB32(),
        volatile: !_isOnMainIsolate,
      ),
      lastPencilColor = PlainStow(
        'lastPencilColor',
        Colors.black.toARGB32(),
        volatile: !_isOnMainIsolate,
      );
  final lastBackgroundPattern = PlainStow(
    'lastBackgroundPattern',
    CanvasBackgroundPattern.none,
    codec: const EnumCodec(CanvasBackgroundPattern.values),
    volatile: !_isOnMainIsolate,
  );
  static const defaultLineHeight = 40;
  static const defaultLineThickness = 3;

  /// The ranges offered for a background pattern's line height and thickness.
  static const lineHeightRange = (min: 20, max: 100);
  static const lineThicknessRange = (min: 1, max: 5);

  /// Common paper line spacings in millimetres (e.g. 5mm squared paper),
  /// offered as presets for a background pattern's line height.
  static const standardLineSpacingsMm = [5.0, 6.0, 7.0, 8.0, 10.0];
  final lastLineHeight = PlainStow(
    'lastLineHeight',
    defaultLineHeight,
    volatile: !_isOnMainIsolate,
  );
  final lastLineThickness = PlainStow(
    'lastLineThickness',
    defaultLineThickness,
    volatile: !_isOnMainIsolate,
  );

  /// The [PatternLayout] of the last note whose pattern was changed, for new
  /// notes, as [PatternLayout.encode]d.
  final lastPatternLayout = PlainStow(
    'lastPatternLayout',
    PatternLayout.none.encode(),
    volatile: !_isOnMainIsolate,
  );
  final lastZoomLock = PlainStow(
        'lastZoomLock',
        false,
        volatile: !_isOnMainIsolate,
      ),
      lastSingleFingerPanLock = PlainStow(
        'lastSingleFingerPanLock',
        false,
        volatile: !_isOnMainIsolate,
      ),
      lastAxisAlignedPanLock = PlainStow(
        'lastAxisAlignedPanLock',
        false,
        volatile: !_isOnMainIsolate,
      ),
      lastPositionLock = PlainStow(
        'lastPositionLock',
        false,
        volatile: !_isOnMainIsolate,
      );

  final homeLayout = PlainStow(
    'homeLayout',
    HomeLayout.masonryGrid,
    codec: HomeLayout.codec,
    volatile: !_isOnMainIsolate,
  );
  final browseSortMetric = PlainStow(
    'browseSortMetric',
    SortMetric.nameAToZ,
    codec: SortMetric.codec,
    volatile: !_isOnMainIsolate,
  );
  final recentFiles = PlainStow(
    'recentFiles',
    <String>[],
    volatile: !_isOnMainIsolate,
  );

  /// File paths that have been deleted locally
  final fileSyncAlreadyDeleted = PlainStow(
    'fileSyncAlreadyDeleted',
    <String>{},
    volatile: !_isOnMainIsolate,
  );

  /// File paths that are known to be corrupted on Nextcloud
  final fileSyncCorruptFiles = PlainStow(
    'fileSyncCorruptFiles',
    <String>{},
    volatile: !_isOnMainIsolate,
  );

  /// Set when we want to resync everything.
  /// Files on the server older than this date will be
  /// reuploaded with the local version.
  /// By default, we resync everything uploaded before v0.18.4, since uploads before then resulted in 0B files.
  final fileSyncResyncEverythingDate = PlainStow(
    'fileSyncResyncEverythingDate',
    DateTime.parse('2023-12-10T10:06:31.000Z'),
    codec: const DateTimeCodec(),
    volatile: !_isOnMainIsolate,
  );

  /// The last storage quota that was fetched from Nextcloud
  final lastStorageQuota = PlainStow<Quota?>(
    'lastStorageQuota',
    null,
    codec: const QuotaCodec(),
    volatile: !_isOnMainIsolate,
  );

  final shouldCheckForUpdates = PlainStow(
    'shouldCheckForUpdates',
    FlavorConfig.shouldCheckForUpdatesByDefault && !Platform.isLinux,
    volatile: !_isOnMainIsolate,
  );
  final shouldAlwaysAlertForUpdates = PlainStow(
    'shouldAlwaysAlertForUpdates',
    kDebugMode ? true : false,
    volatile: !_isOnMainIsolate,
  );

  final locale = PlainStow('locale', '', volatile: !_isOnMainIsolate);

  final sentryConsent = PlainStow(
    'sentryConsent',
    SentryConsent.unknown,
    codec: SentryConsent.codec,
    volatile: !_isOnMainIsolate,
  );

  @pragma('vm:platform-const')
  static final isDesktop =
      Platform.isLinux || Platform.isWindows || Platform.isMacOS;
}

/// An [Stow] that transforms the value of another [Stow].
class TransformedStow<T_in, T_out> extends Stow<dynamic, T_out, dynamic> {
  final Stow<dynamic, T_in, dynamic> parent;
  final T_out Function(T_in) transform;
  final T_in Function(T_out) reverseTransform;

  @override
  T_out get value => transform(parent.value);

  @override
  set value(T_out value) => parent.value = reverseTransform(value);

  new(this.parent, this.transform, this.reverseTransform)
    : super(parent.key, transform(parent.defaultValue), volatile: true) {
    parent.addListener(notifyListeners);
  }

  @override
  Future<dynamic> protectedRead() async => null;

  @override
  Future<void> protectedWrite(dynamic value) async {}

  @override
  String toString() {
    return 'TransformedPref<$T_in, $T_out>(from ${parent.key}, $value)';
  }

  @override
  void dispose() {
    parent.removeListener(notifyListeners);
    super.dispose();
  }
}

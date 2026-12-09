import 'package:saber/data/prefs.dart';
import 'package:saber/data/tools/_tool.dart';
import 'package:saber/data/tools/fill.dart';
import 'package:saber/data/tools/highlighter.dart';
import 'package:saber/data/tools/laser_pointer.dart';
import 'package:saber/data/tools/pen.dart';
import 'package:saber/data/tools/pencil.dart';
import 'package:saber/data/tools/tape.dart';
import 'package:saber/i18n/strings.g.dart';

/// The tools in the highlighter's tab, one of which its toolbar button
/// picks (see [ToolTabs.marker]).
enum MarkerKind {
  highlighter,
  tape,
  fill,
  laser;

  Tool get tool => switch (this) {
    highlighter => Highlighter.currentHighlighter,
    tape => Tape.currentTape,
    fill => Fill.currentFill,
    laser => LaserPointer.currentLaserPointer,
  };

  /// The kind [tool] is, or null if it isn't in the highlighter's tab.
  static MarkerKind? of(Tool tool) => switch (tool) {
    Tape() => tape,
    Highlighter() => highlighter,
    Fill() => fill,
    LaserPointer() => laser,
    _ => null,
  };

  /// Its icon, an [IconData] (see [UniIcon]).
  Object get icon => switch (this) {
    highlighter => Highlighter.highlighterIcon,
    tape => Tape.tapeIcon,
    fill => Fill.icon,
    laser => LaserPointer.icon,
  };

  String get label => switch (this) {
    highlighter => t.editor.pens.highlighter,
    tape => Tape.currentTape.name,
    fill => t.editor.toolbar.fill,
    laser => t.editor.pens.laserPointer,
  };

  static MarkerKind fromName(String name) =>
      values.asNameMap()[name] ?? highlighter;
}

/// What the pen's and the highlighter's toolbar buttons pick: in each tab,
/// the tool picked there last.
abstract final class ToolTabs {
  /// The pen's button: the fountain pen or ballpoint ([Pen.currentPen]), or
  /// the pencil.
  static Pen get pen =>
      stows.lastPenTabIsPencil.value ? Pencil.currentPencil : Pen.currentPen;

  /// Whether [tool] draws as a shape pen: one of the pen's tab with
  /// [Stows.lastPenTabShapes] on.
  static bool drawsShapes(Tool tool) =>
      stows.lastPenTabShapes.value && inPenTab(tool);

  /// Whether [tool] is one of the pen's tab.
  static bool inPenTab(Tool tool) =>
      tool is Pencil ||
      tool.toolId == .fountainPen ||
      tool.toolId == .ballpointPen;

  /// The highlighter's button: highlighter, tape, fill or laser pointer.
  static MarkerKind get markerKind =>
      MarkerKind.fromName(stows.lastMarkerTab.value);
  static Tool get marker => markerKind.tool;

  /// Remembers [tool] as picked last in its tab, if it's in one.
  static void remember(Tool tool) {
    if (MarkerKind.of(tool) case final kind?) {
      stows.lastMarkerTab.value = kind.name;
    } else if (inPenTab(tool)) {
      stows.lastPenTabIsPencil.value = tool is Pencil;
    }
  }
}

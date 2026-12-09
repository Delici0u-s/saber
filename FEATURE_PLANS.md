# Feature plans (draft, 2026-10-19)

Plans for the features picked from the comparison with other note apps. Nothing here is built
yet, except search (see 1). Each plan says how other apps do it, how it would fit into Saber, the
effort (S = an hour or two, M = a session, L = several sessions) and what needs deciding.

> [!NOTE]
> Answer the questions marked **Q** (inline is fine) and I'll refine the plan before building.

## 1. Search (S, built before the "plan first" request)

**Built:** a search button in the app bar of *Recent notes* and *Browse*. It lists every note and
filters by name and folder as you type (every word must match, any order, ignoring case); tapping
a result opens the note. Code: `lib/components/home/search_notes_button.dart`, test
`test/search_notes_test.dart`.

**Not included:** searching inside notes (typed text). Every note would have to be opened and
decoded on each search, which is slow with many notes. It would need a search index kept up to
date on save and sync (M).

- **Decided:** keep it.

## 2. PDF text tools

**Decided:** dropped.

## 3. More lasso actions (M)

**Elsewhere (GoodNotes, Notability, OneNote):** a selection gets a bounding box with handles:
drag a corner to resize, a rotate handle to rotate, plus menu actions.

**Saber today:** a selection can be moved (also to another page), duplicated, deleted and
recoloured (tap a colour while selected).

**Plan:**
- A box around the selection with corner handles (resize, keeping proportions, or freely with
  side handles) and a rotate handle above it, which snaps to 15° like the ruler.
- Strokes are transformed point by point; line widths scale with the resize (like the others).
  Rectangles and circles turn into normal strokes when rotated or stretched unevenly. Images
  resize with the box (rotating images isn't supported by Saber's image format, so a selection
  with images only resizes).
- A *thickness* slider in the selection bar to change the stroke size of everything selected.
- One undo step per action (new history item types, like the existing move).

- **Decided:** corner handles resize proportionally, side handles freely. Thickness is a slider;
  pressure-sensitive strokes keep their varying width (the slider scales the stroke's size, which
  their pressure widths are relative to).

### 3a. Detailed design (for confirmation)

- **Box:** after selecting (lasso or box), a dashed rectangle around everything selected, with
  8 handles: 4 corners (resize keeping proportions), 4 side midpoints (stretch one way), and a
  rotate handle on a short stem above the top. Handles stay the same size on screen at any zoom
  and are big enough for a finger. Dragging inside the box still moves it (also to another page,
  as now).
- **While dragging a handle:** the selection follows live; rotation shows the angle and catches on
  15° like the ruler; resizing from a corner keeps the opposite corner fixed.
- **Strokes:** points are transformed, and each stroke's width scales with the resize (by the
  average of the two scale factors), so pressure-sensitive strokes keep their varying width.
  Rectangles and circles stay shapes when resized proportionally; stretched or rotated, they turn
  into normal strokes along their outline (like the dashed shapes from hold to shape).
- **Images:** move and resize with the box. Saber's images can't be rotated, so the rotate handle
  is hidden when the selection contains an image.
- **Thickness:** a slider in the selection bar that scales every selected stroke's width relative
  to its own (e.g. ×0.5 to ×3, shown as "×1.5"), so strokes of different sizes keep their
  differences and pressure widths stay proportional. Setting one absolute size for all would flatten
  them; say if you'd rather have that.
- **Undo:** one step per handle drag or slider change: the strokes are swapped for their
  transformed copies (the way the area eraser already swaps strokes), so undo and redo swap back.

## 4. Zoom window (L)

**Elsewhere (GoodNotes, Noteshelf):** a panel at the bottom shows a magnified strip of the page;
a box on the page shows which part. You write big in the panel and it appears small on the page.
When the writing reaches the panel's right edge, the box moves on (and wraps to the next line).

**Plan:**
- A toggle in the toolbar opens the panel (about a third of the screen); the page box can be
  dragged and resized; the magnification is set by the box's size.
- The panel shows the same page with a transform, and pen input in the panel is mapped to page
  coordinates and fed into the normal drawing code, so all pens, the eraser, hold to shape and line
  styles work in it.
- Buttons in the panel: move left/right, new line (box to the start of the next line, using the
  background's line height), and auto-advance near the right edge.

- **Decided (my choice, for usability):** auto-advance on by default with a toggle in the panel,
  plus the manual buttons; the ruler stays out of the panel at first.

### 4a. Detailed design (for confirmation)

- **Turning it on:** a *Zoom window* button in the toolbar (next to the ruler). It opens a panel
  along the bottom of the canvas, a third of its height by default; dragging the panel's top edge
  resizes it (remembered).
- **The box on the page:** a rectangle on the page shows what the panel magnifies. It has the
  panel's proportions; drag it to move it, drag its corner to make it bigger or smaller (smaller =
  more magnification). It starts at the top left of the page on screen, one line high.
- **Writing in the panel:** pens, pencil, highlighter and eraser work in the panel; what you write
  appears on the page, small. The panel shows the page as it is (a second, read-only view of it,
  like the export preview), including the stroke being drawn. Selecting, text and the ruler stay
  in the main view. Finger drawing, the stylus button and palm rejection follow the same settings
  as the main view.
- **Moving on:**
  - Buttons at the panel's side: back, forward (by the box's width, less a small overlap) and
    new line (back to the left margin and one line down, using the page's line height).
  - **Auto-advance** (on by default, toggle in the panel): a margin strip at the right of the panel
    (shaded); when a stroke ends in it, the box moves forward. Past the page's right edge, it goes
    to the next line.
  - The main view scrolls to keep the box on screen.
- **Not in the first version:** the ruler in the panel, selecting in the panel, and the box moving
  to the next page (it stops at the page's bottom).

## 5. Two notes (or note and PDF) side by side (M–L)

**Elsewhere:** Notability and GoodNotes split the screen into two notes; OneNote opens a second
window.

**Saber:** the editor keeps some state in static (shared) fields, e.g. the current stroke, the
selection and the shape being recognised, so two full editors side by side would get in each
other's way. Options:
- **a) Reference pane (M):** the second pane shows another note or a PDF **read-only**, scrollable
  and zoomable; you write in the main one. Covers "note and PDF" and "notes from last week next to
  today's".
- **b) Two editable notes (L):** both panes are full editors. Needs the shared state moved into
  each editor first, which touches a lot of code.
- On Android, the system's split screen already works with another app (e.g. a PDF reader next to
  Saber), just not with two Saber notes.

- **Decided:** a second note should be writable too (b), with toggles in the second pane to lock its
  position (no scrolling/zooming) and to enable writing (off = read-only reference). A PDF in the
  second pane is read-only. Needs its own detailed plan first (the shared editor state).

### 5a. Detailed design (for confirmation)

- **Opening:** *Open side by side* in the editor's menu (⋮) opens a picker with your notes and
  imported PDFs (the same list as *Browse*, plus *PDF from file…*). The second pane opens on the
  right, or at the bottom when the screen is taller than wide; the divider between them can be
  dragged (remembered).
- **The second pane's bar:** its name, *Lock position* (no scrolling or zooming in it), *Write*
  (off by default, so it starts as a reference), undo/redo while writing is on, and close.
- **One toolbar:** the main toolbar's pen, colour and size are used in both panes; you write in
  whichever pane you touch. The ruler and zoom window stay in the main pane.
- **A note in the second pane** is a second editor with its own undo history and autosave; its
  changes sync like any note. Keyboard shortcuts (undo, etc.) go to the pane last written in.
- **A PDF in the second pane** is shown with the PDF viewer Saber already uses (read-only; no
  writing on it, since a PDF isn't a note: import it first to annotate it).
- **Groundwork first** (no visible change): the stroke being drawn, the lasso/box selection, the
  shape preview and the keyboard shortcuts are shared by all editors today. They get tied to the
  editor (or page) they belong to, so two editors can't draw into each other.
- **Not in the first version:** opening the same note in both panes (refused, as two editors
  saving one file would overwrite each other), dragging strokes from one pane to the other.

## 6. Scribble to erase (S–M)

**Elsewhere (Samsung Notes, OneNote, Nebo):** scribbling back and forth over something deletes it;
the scribble itself isn't kept.

**Plan:** when a pen stroke ends, it counts as a scribble if it turns back on itself often (many
direction reversals for its size) and covers existing strokes. Then the strokes it touches are
deleted (one undo step, like the eraser) and the scribble isn't added. While the stroke is still
being drawn it looks normal; it only disappears on lifting the pen.
- A setting *Scribble to erase* (on/off), and probably how many reversals it takes.
- Risk: real shading or zig-zag drawings could be taken as scribbles. Mitigation: only when it
  covers other strokes, and only strokes it mostly covers are deleted.

- **Decided:** off by default; only strokes are erased.

## 7. Tape (optional, S–M)

**Elsewhere (GoodNotes):** draw a strip of tape over text to hide it; tap it to reveal and tap
again to hide, for learning.

**Plan:** a tape is a stroke with a flag (`tape: true` in the note), drawn as an opaque strip in a
tape colour with a subtle pattern. Tapping it (with any tool, or with a finger) toggles it between
hidden and see-through. Other Saber versions ignore the flag and show it as a thick stroke, so the
note still opens. Drawing tape: a *Tape* mode in the highlighter tab, or its own toolbar button.

- **Decided:** tape hides again when the note reopens (the revealed state isn't saved).

### 7a. Detailed design (for confirmation)

- **Drawing tape:** a *Tape* tool in the highlighter tab (next to the highlighter, like the eraser's
  two modes). Tape is drawn as a straight strip from where you start to where you lift (like a
  straight highlighter line), as wide as the highlighter's size, in a tape colour (the highlighter's
  colour, opaque, with a faint diagonal stripe so it reads as tape).
- **Hiding and revealing:** tape hides what's under it. Tapping it (with the pen, a finger or the
  mouse, whatever tool is active) makes it see-through (an outline with a light tint); tapping
  again hides it. A pen tap on tape only toggles it and doesn't leave a dot. Reopening the note
  hides all tape again.
- **Editing:** tape is erased, selected, moved, resized and undone like any stroke.
- **Exports:** PDF and image exports show tape hidden (as on paper); other Saber versions see it as
  a thick opaque stroke (it's saved as a stroke with a tape flag), so the note still opens there.

## 8. Opacity (optional, S)

**Plan:** an opacity slider in the pen tab (fountain pen, ballpoint, pencil), remembered per pen.
It sets the colour's alpha, which strokes already save, so other Saber versions show it too. The
highlighter keeps its fixed transparency. The pencil shader ignores alpha, so the pencil needs a
small shader change.

## 9. Double tap to erase (optional)

- **Decided:** double-tapping the screen switches to the eraser (and back). A setting picks which
  input does it: finger (default), pen, or both. Needs a detailed plan for what the two taps draw
  (with finger drawing on, they'd otherwise leave two dots).

### 9a. Detailed design (for confirmation)

- **Setting:** *Double-tap to switch to the eraser*: off, finger (default), pen, or both.
- **What it does:** two quick taps at the same spot switch to the eraser; two more switch back to
  the tool used before (like the stylus button, but toggling).
- **Finger, with finger drawing off (the usual case):** a finger tap draws nothing today, so the
  double tap only switches the tool.
- **Pen, or finger with finger drawing on:** each tap draws a dot. On the second tap, both dots are
  removed again (and not kept in undo), then the tool switches. Risk: two dots written quickly at
  the same spot (e.g. an umlaut at low zoom) could count as a double tap. To keep that rare, the
  second tap must land within a few pixels of the first and follow it quickly (the system's
  double-tap time).

## 10. Toolbar clean-up (plan, revised)

**Problem:** 16 buttons in one toolbar; on a phone it wraps onto three rows, and option bars only fit
by scrolling. Your feedback on the first plan: don't over-group; putting most things under ⋯ makes
everyday use slower and you have to guess where things are.

**Principles:**
1. One tap for everything used while writing.
2. Groups only for things that belong together, with names you can predict, opening in place with
   labelled buttons (icon and name), never a hidden menu.
3. Show more inline when there's room, collapse only when there isn't.
4. Choices show what they look like (samples), not just names.

**Proposal:**
- **Always one tap (the writing set):** pen, pencil, highlighter/tape, eraser, select, colour,
  undo, redo. The finger-drawing toggle stays too, but follows its existing setting
  (*Hide the finger drawing toggle*), so desktop users can hide it.
- **Insert** (+): image, text, PDF (the import now in ⋮), later shapes. Opens a row of labelled
  buttons in the place where the pen options open.
- **Helpers:** ruler, zoom window, laser pointer. These stay on while you work, so the group button
  shows a dot when one of them is on, and each shows as on inside the row. The laser pointer goes
  here because it's for presenting, not writing.
- **Out of the toolbar:**
  - Export/share moves to the app bar as a share button, where apps usually put it (next to pages
    and ⋮).
  - Fullscreen moves into ⋮ and keeps its F11 shortcut; the button to leave fullscreen stays.
- **Wide screens:** when everything fits in one row, groups are shown inline with a thin divider
  between them (no extra tap); they collapse into their group button only when space runs out,
  Helpers first, then Insert.
- **Option bars:**
  - Same order everywhere: *variant · size · style · opacity · extras*.
  - Multi-choice settings (line style, pen variant, units) become one button showing the current
    choice as a sample, opening a small menu of samples.
  - On a phone, a bar that still doesn't fit scrolls, as now.
- **Engineering:**
  - Toolbar items become data (`ToolbarItem`: icon, name for tooltip and label, shortcut, group,
    selected, enabled, action), declared in one list.
  - One layout widget measures what fits and collapses groups. Option bars get a shared section
    component.
  - Tests at phone, tablet and desktop widths: one row, no overflow, every action reachable within
    two taps.

**Questions:**
- Names: *Insert* and *Helpers*, or would *Tools* (your suggestion) read better for the second?
- Fullscreen in ⋮, or should it stay one tap?

### 10a. When groups grow (recommendation)

- **No folders inside groups:** a folder in a group is a third tap and a guess about where
  something is, the problem the clean-up just removed.
- **Split by purpose instead:** a group's row should fit a phone with names (about 3–4 items). When
  one outgrows that, split it into a new named group, e.g. Tools → *Measure* (ruler, compass,
  protractor), *Aids* (zoom window, grid snapping), *Present* (laser pointer). Every group stays
  one tap away; the toolbar already collapses groups when space runs out.
- **Later, once there are more groups:** *Customise toolbar* in the settings, to pin favourite tools
  inline, reorder groups and hide ones you never use. People use different subsets, so this scales
  better than any fixed grouping. It needs the buttons as data (`ToolbarItem`), which the groups
  are halfway to already.

## 11. Later: more tools (to research, not planned yet)

Research what kinds of tools other apps have, and what people ask for, before choosing; the
bucket is one idea of the kind meant. Categories to look through:
- **Filling and colour:** fill an area closed by strokes, or the inside of a shape; pick a colour
  from the page (eyedropper); gradients.
- **Measuring and constructing** (beyond the ruler): compass for circles and arcs, angle measuring,
  snapping to a grid, mirror/symmetry drawing.
- **Shapes and objects:** placing shapes (handoff section 6), arrows and connectors, sticky notes,
  tables or grids, stickers/elements.
- **Editing ink:** smoothing a stroke after drawing, joining or splitting strokes, converting
  handwriting to text.

## 12. Choosing pages when importing a PDF (plan, for confirmation)

- After picking a PDF (*⋮ → Import → PDF*, or opening a PDF with Saber), a dialog shows its pages as
  thumbnails in a grid, all selected; tap a page to deselect or select it.
- Above the grid: *All*, *None*, and a field for ranges like `1-3, 7`, which selects those pages.
- *Import* (showing how many pages, e.g. *Import 4 pages*) adds the selected pages in their order;
  *Cancel* imports nothing.
- A PDF with only one page skips the dialog.
- Engineering: the dialog returns the chosen page numbers; the import loop already goes page by page
  (`importPdfFromFilePath`), so it imports only those. Thumbnails come from the PDF library Saber
  uses (pdfrx), rendered small and only for pages on screen.

## 13. Shapes (plan, for confirmation, 2026-10-20)

### What Saber does today

- **Recognising:** the shape pen (live preview) and hold to shape (any pen) use the $1 recogniser
  (`one_dollar_unistroke_recognizer`) for line, rectangle, circle, triangle and star.
- **Saved as real shapes:** only `RectangleStroke` (axis-aligned) and `CircleStroke`
  (`shape: 'rect'` / `'circle'` in the note). Lines, triangles, stars, and any shape with dashes,
  dots or tape are saved as ordinary strokes through their points, so they can't be edited as
  shapes afterwards.
- **No ellipses, rotated rectangles, other polygons or arrows.** A rotated rectangle or stretched
  circle turns into an ordinary stroke (`SelectionTransform`).
- **Old versions:** a note with an unknown `shape` value logs it and loads the stroke from its
  points (`Stroke.fromJson`, since 2023). So a new shape that also saves its outline points still
  opens as a plain outline in the Flathub/Play Store Saber.

### Elsewhere

- **GoodNotes:** a Shapes tool (draw and pause → refined; keep the pen down to adjust it), with
  circles, ellipses, rectangles, triangles, polygons, lines and newer arrows. Fill colour (a
  transparent version of the colour) is set in the tool. Shapes are edited with the lasso
  (resize/rotate box). Most-requested on its feedback board: editing a shape's points, reliable
  regular polygons (hexagons for chemistry), and outline-only vs filled.
- **Notability:** hold to snap; tap a shape's point to drag it (triangles, polygons); curves are
  drawn with three points and adjusted; *Stroke and Fill* in the style menu.
- **OneNote:** a gallery of shapes to place (lines, arrows, rectangle, ellipse, triangle,
  parallelogram, coordinate axes) plus *Ink to shape*; placed shapes have point handles.
- **Xournal++ (desktop):** drawing tools for rectangle, ellipse, arrow, double arrow, coordinate
  system and spline, plus a recogniser.
- **Common pattern:** two ways in (draw rough → recognised, or pick a shape and drag it out), and
  one way to edit (select → box handles for the whole shape, point handles for its corners).

### Plan

**A. One editable shape type.** A new stroke type holding the shape's definition, which every
other part (drawing, recognising, placing, editing) shares:
- `kind`: line, arrow, double arrow, polyline (open), polygon (closed: triangle, rectangle, any
  n-gon), ellipse (centre, two radii, rotation; a circle is an ellipse with equal radii).
- Anchor points (corners / line ends; for an ellipse its centre and axis ends), the pen's colour,
  size, line style, and an optional fill colour.
- Saved as `shape: 'shape'` with its anchors **and** its outline points (`p`), so old versions show
  the outline (without fill). The existing `rect`/`circle` still load as now and become the new
  type when edited.
- Dashes, dots and tape work on all of it (drawn along the outline, as now), and stay shapes.

**B. Better recognising** (shape pen and hold to shape):
- Replace the $1 guess for straight-sided shapes with corner finding: simplify the stroke to its
  corners; a closed stroke with n corners is an n-gon, an open one a polyline; an open stroke with
  a short "V" at one end is an arrow.
- Ellipse fit for round closed strokes (circle when the radii are close).
- **Tidy up (snapping):** angles near 0/90/45° (and 15° steps, like the ruler) snap; a
  nearly-regular polygon becomes regular; a nearly-square rectangle a square; nearly-equal radii a
  circle. One setting to turn tidying off.
- Like GoodNotes: after the shape appears, keep the pen down and move it to resize the shape
  before lifting.

**C. Placing shapes.** *Shapes* in the *Insert* group opens a row of samples: line, arrow, double
arrow, rectangle, ellipse, triangle, polygon (n chosen in the row, 3–12), coordinate axes. Pick one,
then drag on the page: from corner to corner (or along the line). It uses the current pen's colour,
size and line style; holding Shift (desktop) or a second finger keeps proportions (square, circle,
regular polygon, 15° lines). It stays in that shape until you pick another tool.

**D. Editing shapes.** Selecting a single shape (lasso, box, or tapping it with the select tool)
shows, besides the existing box (move, resize, rotate), a handle on each anchor:
- Drag a corner / line end to move it; snaps to 15° angles, to other anchors and to the ruler's
  edge. Ellipse: its axis handles change each radius.
- A handle in the middle of each side adds a corner there (polygon) or bends the line (curve via
  that point, like Notability; for later, see the questions).
- One undo step per drag, like the other selection actions.
- Rotating or stretching a shape keeps it a shape (it no longer turns into an ordinary stroke).

**E. Fill.** Closed shapes can be filled (exports include it). Replaced by the *Fill* tool, see
*Decided* below.

### 15. Rotating a page (built 2026-10-21)

For PDF pages you'd rather have the other way round. *Page manager → Rotate* (between clear and
delete) opens a menu with two choices; one undo step each (`EditorHistoryItemType.reshapePage`).
Both work on any page, not just PDF ones.

- **Turn page:** a quarter turn clockwise per tap (three taps turn it the other way), like turning
  the sheet: the PDF (or other background) and your ink and shapes turn together (shapes stay
  editable). Width and height swap at the same scale, so a turned portrait page is about 1.41×
  the normal width and pens keep their size relative to the PDF. Images move with the page but
  keep their own orientation (images can't be turned), shifted back onto the page if they'd stick
  out. For PDFs printed sideways on a portrait page.
- **Stretch to landscape / portrait** (your request after trying *Turn page* on an upright form):
  width and height swap, and the background, ink and images stretch to the new edges (the PDF
  gets wider and flatter; pens keep their width). The background is set to *Fill*; switching the
  existing *Background image fit* picker to *Contain* afterwards gives a landscape page with the
  PDF upright and space beside it. Stretching again goes back.
- In both, typed text doesn't turn or stretch; it flows across the new width.
- Correction (2026-10-21): pages are shown at most at their own size (1 unit = 1 pixel at zoom
  1.0) and only shrink on narrower screens; they don't grow to fill a wide screen.
- PDFs now follow the background fit (fill / cover / contain) like other images; before, they
  were always contained.
- Saved: the page's new `w`/`h`, `qt` (quarter turns) on the background image, and the background
  fit (`f`). Older Saber versions ignore `qt` and always contain PDFs, so they show a turned or
  stretched page at its new size with the PDF upright and fitted inside it; nothing is lost.
- Code: `EditorState.rotatePage`/`stretchPage`/`_reshapePage` (`pages/editor/editor.dart`),
  `EditorImage.quarterTurns` drawn by `CanvasImage` (so the editor, thumbnails, zoom window and
  exports all show it), the fit in `PdfEditorImage.buildImageWidget`, the menu in
  `toolbar/editor_page_manager.dart`; test `test/rotate_page_test.dart`.

## Order and effort

1. **A + D** (L): the shape type, anchor handles, saving with the outline fallback. Recognised
   rectangles and circles become editable right away.
2. **B** (M): corner finding, ellipses, arrows, tidying.
3. **C** (M): the *Shapes* row in Insert and drag-to-place.
4. **E** (S).

Tests: every kind saved and loaded, loaded as points by the old code path, edited through the real
editor; recognising on sample strokes (clean, sloppy, sloppy-but-not-a-shape); handles at phone
and desktop sizes.

### Decided (2026-10-20)

- **Order:** A + D first, then B, then C, then E.
- **Curves in the first version:** bending a side through its middle handle.
- **Shapes row:** the proposed samples plus more (e.g. parallelogram, star), and easy to extend:
  each sample is one entry in a list (see 13a), so adding a shape later is one entry.
- **Fill is a tool:** a *Fill* (bucket) tool next to the pens, using the normal colour bar (and
  the eyedropper, once there is one), instead of an option on the shape. First version: tap a
  closed shape to fill it. Filling any area closed by strokes (section 11) can extend the same
  tool later.
- **Hold to shape on the normal pens** gets the new shapes too.

### 13a. Detailed design of the first step: editable shapes (A + D, for confirmation)

**The shape (data):**
- `ShapeStroke`, a stroke defined by **anchors**: a list of points, each a *corner* or *smooth*.
  A side between two corners is straight; next to a smooth anchor it curves through the anchors
  (a smooth curve through the points, like Notability's curves).
- `closed` (polygon) or open (line, polyline, curve), and an **arrow head** at the start and/or
  end (open shapes only). So an arrow is a line with a head, and a curved arrow is free.
- `fill`: none or a colour (set by the Fill tool, step E).
- Ellipses are their own kind (`EllipseStroke`: centre, two radii, rotation), as an ellipse isn't
  exact as a curve through points. A circle is an ellipse with equal radii.
- Constant width (like today's shapes), colour, size, line style (dashes/dots along the outline),
  tape.
- **In the note:** `shape: 'path'` or `'ellipse'` with the anchors, smooth flags, closed, heads
  and fill, **plus the outline points** (`p`), which old Saber versions draw as a plain stroke.
  Existing `rect`/`circle` load as now and become a `ShapeStroke`/`EllipseStroke` when edited.
- **Shape samples** (for step C, and the hook for adding shapes): a list of entries, each with a
  name, an icon and a function from the dragged-out box to the anchors (e.g. parallelogram: four
  corners sheared by a quarter of the width). Recognising (B) produces the same shapes.

**From step 1 on, recognised shapes are `ShapeStroke`s:** lines, rectangles (including rotated
ones), triangles, stars, and dashed/dotted/taped shapes, which are ordinary strokes today. Circles
become `EllipseStroke`s.

**Editing (select a single shape):**
- The box with its handles stays (move, resize, rotate). Rotating or stretching keeps it a shape:
  the anchors (or the ellipse's centre, radii, rotation) are transformed.
- **Anchor handles:** a round handle on each anchor (ellipse: on its four axis ends). Drag one to
  move it; it snaps to 15° from its neighbours, onto other anchors and onto the ruler's edge
  (when the ruler is on). An ellipse's axis handle changes that radius.
- **Middle handles:** a smaller handle in the middle of each side. Dragging it adds a *smooth*
  anchor there, which bends that side into a curve.
- **Tapping an anchor** opens a small bar beside it with labelled buttons: *Corner* / *Smooth*
  (toggles), *Delete point* (not offered when it would leave fewer than 2, or 3 for a closed shape).
- When several things are selected, only the box shows (as now).
- Handles keep their size on screen and are big enough for a finger, like the box's. When anchors
  are too close together on screen, the middle handles are hidden first.
- One undo step per drag or button, like the other selection actions.

**Not in this step:** recognising new shapes (B), the *Shapes* row (C), the Fill tool (E).

**Connectors (wanted, later):** two shapes sharing a point, so moving one drags the other's end
along. Prepared for: anchors already snap onto other shapes' anchors on the page. Still needed:
strokes have no lasting ids in a note, so an anchor can't name another shape's anchor yet; that
needs an id per shape stroke (saved, kept by copies and undo), an `attachedTo` on `ShapeAnchor`,
and moving attached anchors along whenever a shape changes (move, transform, reshape, erase).

### 13b. Built (2026-10-20, step 1)

- **One shape model, no new stroke class:** a `Stroke` has an optional `shape`
  (`components/canvas/stroke_shape.dart`: `PathShape` with anchors, closed, arrow heads;
  `EllipseShape` with centre and two perpendicular semi-axes). `setShape` puts the stroke's points
  along the shape (about a stroke width apart, so the outline keeps an even width), so the eraser,
  lasso, line styles, tape, exports and older Saber versions work unchanged. Changing the points
  (e.g. the area eraser cutting it) makes it an ordinary stroke.
- **Saved** as `shape: 'path'` (`sa` anchors, `ss` smooth indices, `sc` closed, `sh` heads) or
  `'ellipse'` (`se`), plus the points. Old `rect`/`circle` load as before and become shapes when
  transformed or reshaped.
- **Recognised shapes are shapes now:** lines (also auto-straightened ones), rectangles, circles
  (ellipses), triangles, stars, also dashed/dotted/taped. Rotated or stretched, they stay shapes.
- **Editing:** `data/editor/shape_handles.dart` (handles, hit testing, snapping onto anchors on
  the page, then the ruler, then 15° lines from neighbours and their crossing); wired into the
  selection in `editor.dart` (`_SelectionChange.reshape`, `_reshapeSelection`, `_tapAnchor`).
  Tapping an anchor opens a menu (*Smooth*/*Corner*, *Delete point*). A drag that reshapes isn't
  also a tap, and taps on anchors don't count as double taps (double-tap to erase).
- **Changed on the way:** middle handles hide when a side is under two finger widths on screen.
- **After testing on the tablet:** tapping a stroke or image with a selection tool selects it (the
  nearest within a finger's reach; `Select.selectAt`), tapping nothing unselects, tapping inside
  the selection keeps it; tape still opens/closes on tap. A handle only starts moving once the pen
  has moved as far as a tap may (`kTouchSlop`), so a stylus tap on a corner opens its menu instead
  of nudging it; and a handle moves with the pen wherever it was grabbed (no jump).
- **Second round:** the corner menu stayed blocked after a reshape when the next tap didn't start
  a drawing gesture (a finger with finger drawing off); fixed, tested for mouse, stylus and finger
  (`test/shape_anchor_tap_test.dart`). Box selection works like CAD programs: dragged left to
  right it selects what's completely inside (solid outline), right to left everything it touches
  (dashed outline); the lasso is unchanged (70% inside).
- **Tests:** `test/stroke_shape_test.dart`, `test/shape_editing_test.dart` (through the editor),
  updated `hold_to_shape_test.dart` and `selection_transform_test.dart`.

**Tests:** save and load each kind; old notes with `rect`/`circle`; loading a new shape through the
old code path (as points); dragging each handle type through the real editor (corner, middle,
ellipse axis, snapping); the anchor bar; undo/redo; phone and desktop sizes; many anchors.

### 13c. Built (2026-10-20): placing shapes (C)

- *Insert → Shapes* picks `ShapePlacer` (a `Pen` borrowing the last pen's colour, size, line style
  and opacity) and opens a row: each `ShapeSample` drawn as itself (line, arrow, double arrow,
  rectangle, ellipse, triangle, parallelogram, polygon, star, axes), corners for polygon and star
  (3–12), then the pen's size, line style and opacity. Last shape and corners are remembered.
- Drag from corner to corner (along a line for lines); Shift keeps proportions (square, circle,
  regular polygon, lines at 15°). A tap places nothing. One undo step per shape.
- The placer isn't saved as the last tool (its id is the shape pen's), so notes open with the pen.
- Not done: a second finger for proportions on touch screens (only Shift).
- Tests: `test/shape_placer_test.dart`.
- **Later (your requests, 2026-10-20):** move the shape pen into this row as an "auto-detect"
  option (out of the pen tab); axes with tick marks/labels, other axis types and similar maths
  features (plan first).

### 13d. Next: better recognising (B) and the Fill tool (E) (plan, for confirmation, 2026-12-08)

**Today:** the shape pen and hold to shape match the stroke against five templates ($1
recogniser: line, rectangle, circle, triangle, star). Anything else becomes the closest of the
five or stays ink. Rectangles are only recognised drawn roughly upright; there are no other
polygons, no ellipses, and no arrows.

**B. Recognising from the stroke's own corners** (shape pen and hold to shape, all pens):
- Find the corners where the stroke turns sharply (the *ShortStraw* method: resample evenly, a
  corner is where the points bunch up).
- **Closed** (the ends meet, measured against the stroke's size): fit both an ellipse and the
  polygon through the corners, and keep whichever lies closer to the ink. *n* corners give an
  *n*-gon (3–12). A star is a polygon whose corners alternate between two distances from the
  middle.
- **Open:** one straight piece is a line, several are a polyline, and a smooth curve stays ink.
  A short hook back at the end (or both ends) makes an arrow, or a double arrow.
- **Tidying** (one setting, *Tidy shapes*, on by default): angles near 0/45/90° and 15° steps
  snap, nearly regular polygons become regular, nearly square rectangles square, nearly round
  ellipses circles, and corners close together merge.
- **Keep the pen down to adjust** (like GoodNotes): after hold to shape forms the shape, moving the
  pen before lifting it stretches and turns the shape so its last point follows the pen.
- Thresholds are named constants in one place. Tests use sample strokes (clean, sloppy, and
  sloppy but not a shape), drawn at several sizes and angles.

**E. The Fill tool:**
- A *Fill* (bucket) tool in the toolbar next to the pens, using the normal colour bar. Its row
  also has an opacity slider.
- **Tap inside a closed shape** to fill it. If shapes are inside each other, the smallest one
  around the tap is filled. Tapping it again with the same colour takes the fill away (no extra
  button).
- The fill is drawn under the shape's outline and the ink on top of it. Exports draw it as a
  shape, and dashes, tape and selection work as before.
- **Saved** as the fill colour on the stroke (`sf`). Older Saber versions show the outline without
  the fill.
- **One undo step** per tap.
- **Later:** filling any area closed by several strokes (a real bucket fill; section 11).

**Also (your request from 13c):** the shape pen moves out of the pen tab into the *Shapes* row,
as its first entry, *Auto* (draw roughly and it's recognised).

**Built (2026-12-08): B and Auto.** `components/canvas/shape_recognizer.dart` (all thresholds
named there). Differences from the plan:
- Corners: ShortStraw finds candidates; close ones are judged together (a corner cut off at the
  stroke's join is one corner), and each is kept only where the line turns at least 25° and does
  so all at once (at least 3/4 of the turn across twice the distance), so curves and waves have
  none. An ellipse is rejected when the loop has a point sharper than 60° (a teardrop stays ink).
- Arrows: a few short pieces after the shaft's end (at most 3, within 0.4 of the shaft), the
  first turning back over 100°, so both one-hook heads and V heads drawn in one go count.
- Keep the pen down: the point held follows the pen and the shape's anchor furthest from it
  stays put (stretching and turning together); the ink stops growing meanwhile.
- *Auto* is a mode of the shapes tool (`ShapePlacer.auto`), using the last pen's colour and
  size like the other shapes; `ShapePen` and its own colour/size settings are gone. A saved last
  tool of the shape pen opens the fountain pen.
- **E built the same day:** `data/tools/fill.dart`, `Stroke.fill` (saved as `sf` only while the
  shape is closed), drawn under all ink (`_drawFills`, and `_paintFills` in PDF exports, with the
  fill's opacity as a graphic state). A fill is a `transform` history item (the stroke swapped for
  a filled copy). Old `rect`/`circle` strokes become editable shapes when filled. Like the shapes
  tool, it isn't saved as the last tool. Tests: `test/fill_test.dart`, `pdf_export_test.dart`.
- Tests: `test/shape_recognizer_test.dart` (every sample at 3 sizes, 3 turns, 3 wobbles; non-shapes:
  arc, wave, teardrop, scribble, tiny), `hold_to_shape_test.dart` (adjusting), `shape_placer_test.dart`
  (Auto through the editor).

## 14. Later: smaller requests (your list, 2026-10-21, plan each first)

- **Performance:** it only slows down on really long notes with a lot on them; find out what
  costs the most there (drawing, scrolling, zooming, selecting) and fix the worst first. Measure
  before and after on such a note.
- ~~**Moving small selections:**~~ built 2026-11-15 (`cc86af5`): a move handle on a stem below
  every selection box (at first only on small ones; on all since your request the same day).
- **Dot gap for dotted lines:** a setting for the distance between the dots (today fixed in
  `LineStyle.dotted` in `tools/line_style.dart`, relative to the stroke's size).
- **Ruler transparency:** a slider for the ruler's opacity (in the ruler's menu).
- **Lock the ruler to the note:** an option to pin the ruler to a place on the page, so it scrolls
  and zooms with the note instead of staying on the screen.
- **Faster hold to shape:** a shorter delay option (the setting has 0.5 s, 1 s, off; e.g. 0.25 s or a
  slider).
- **Custom screen density:** a setting to type in the screen's density (the ruler's real size comes
  from `ScreenDensity` now), with an optional help popup: it shows a line of a given length, you
  measure it with a real ruler and enter what you measured, and the density is worked out from that.

### 14a. Plans (2026-12-07, you confirmed all still apply)

- **Performance on long notes:** measure before changing anything. A generated long note
  (e.g. 60 pages, a few hundred strokes each, some with a PDF background) opened in a profile
  build on Linux: frame times while scrolling, zooming, drawing and selecting; then fix the
  slowest first and measure again. No install on the tablet unless you say so.
- **Dot gap:** a *Gap* stepper in the pen options, shown when the line style is dotted, dashed or
  dash-dot. It scales the style's gaps (×0.5 to ×4, default ×1), is kept by the pen for the
  next stroke and saved with each stroke (older Saber draws the default gaps).
- **Ruler transparency:** an *Opacity* slider in the ruler's menu (20 % to 100 %, now fixed at
  85 %), kept as a setting.
- **Lock the ruler to the note:** a *Pin to page* toggle in the ruler's menu. Pinned, the ruler
  sits on the page under its middle: it scrolls and zooms with the note, its marks stay true to
  size on the page (not the screen). Unpinning leaves it where it is on screen.
- **Faster hold to shape:** add *0.25 s* to the setting's choices (0.25 s, 0.5 s, 1 s, off).
- **Custom screen density:** the setting has *Auto* and fixed values (96…240). Add *Measure…*:
  it shows a line that should be 100 mm; you measure it with a real ruler and enter what you
  get (with − and +), and the density is worked out from that.

## 16. Requests from 2026-11-15 (plans, for confirmation)

Built straight away that day (bug fix and requested tweak): *auto straighten lines* no longer
pre-empts hold to shape (`7a45359`), and selections get a move handle (`cc86af5`, on every selection since).

### 16a. ~~Bug: a closed note still vanishes from Recent on Linux~~ (fixed, confirmed 2026-12-07)

Still seen after the 2026-11-08 fix (`4583815`), which only helps when Flutter is told that
animations are off. On KDE, Flutter's Linux embedder may not see GTK's `enable-animations`
(it reads it through the desktop portal's GNOME settings), so `MediaQuery.disableAnimations`
could be false there and the real cause something else.

- **Plan:** log `disableAnimations` and the card's hidden/placeholder state in the installed app,
  reproduce with your steps (open any note from Recent, go back, logged in to Nextcloud),
  then fix the actual cause with a test that fails first. Bug fix: goes straight to code.
- Note: the build installed until 2026-11-15 may not have had the fix in it (built while it was
  being written); the reinstall of 2026-11-15 does.

Tried 2026-12-06 in a hidden X display (Xvfb) with a scratch home: animations on and off,
edited and not, 2 and 30 recent notes in subfolders, reordering. The note stayed listed every
time, so it depends on something on your machine (native Wayland on KDE, Nextcloud sync, the
release build). Added info-level logs (`PreviewCard`, `RecentPage`): start the app with
`saber-personalized --verbose`, reproduce, then *Settings → View logs*.
On the way: `platform_linux` 0.1.2 crashed at startup with `platform` 3.2.0 when `yaru` can't
detect an accent colour or theme (`UnimplementedError: Use NativePlatform.current!.environment`);
updated to 0.1.4.

**Your repro (2026-12-06):** open a note and go back home: on Linux it vanishes from Recent, on
Android its preview is missing. **Fixed what reading the exit path found:** the preview was
made after the note counted as saved, and closing the note disposed it mid-way (or skipped it),
so no preview was written; Recent also refreshed previews on a 500 ms timer instead of when the
preview was written, and files were written in place, so a preview (or note) could be read half
written. Now closing waits for the save and its preview, the card refreshes when its preview is
written, files are written to a hidden file that then replaces them, and the folder watcher
reports moves as moves. `test/save_on_close_test.dart` fails without the fix. If a note still
vanishes on Linux, the `--verbose` logs are the next step.

**Confirmed 2026-12-07:** no longer vanishes on Linux, and Android shows the preview. The
reload flash on Recent after closing a note was the card reloading its thumbnail 500 ms after
every close (and on every note write) into a not-yet-decoded image; it now reloads only when the
preview is written, decodes it first, and cards are keyed by note so reordering keeps them.

**Storing pictures and PDFs (decided 2026-12-07: A):** they stay inside the note file, written
whole with it on every save (safe against crashes and half-synced files). Measured: a save with a
10 MB PDF takes ~60 ms, 50 MB ~290 ms; the cost is mainly that Nextcloud uploads the whole note
again. Side files named by content (B) stay an option if that becomes a problem.

### 16b. ~~Changing selected strokes from the pen tab~~ (built 2026-12-06)

Today a selection can be recoloured (colour bar) and thickened (slider in the selection bar).

- **Plan:** with a selection, tapping a pen tab (pen, pencil, highlighter) opens that tab's
  options as usual, but its changes apply to the selected strokes too: line style, opacity,
  size, and the pen type (fountain/ballpoint/pencil/highlighter, which changes how a stroke is
  drawn). The selection stays; one undo step per change. The pen itself also takes the setting,
  as it does today, so the next stroke matches.
- **Question:** should picking a different pen *type* convert the selection (e.g. ballpoint →
  pencil), or only line style/opacity/size? *Recommended:* all of them; a stroke's look is
  its tool plus its options.
- **Question:** should tapping a pen tab keep the selection (and the selection tool) active?
  *Recommended:* yes while the selection exists; tapping the canvas outside it ends it and
  the pen draws again.

**Built:** with strokes selected, tapping a pen tab (pen, pencil, highlighter) makes them look
drawn with that pen right away (kind, size, line style, opacity; colour and shape kept) and opens
its options; changing those, or the pen type in them, changes the strokes too. One undo step per
change; the pen also keeps the setting for the next stroke. Tapping the tab again closes the
options and draws with the pen. Differences from the plan: the tab applies the pen as soon as it's
tapped (like picking a colour recolours), since a pencil tab has no other way to say "make these
pencil"; and tapping the canvas outside the selection does what the selection tool does (a new
selection) rather than switching to the pen. Tape and the shape tools don't restyle strokes.

### 16c. ~~Colour and tool options not both lingering~~ (built 2026-12-06, as recommended)

Today the colour bar and the tool options (pen tab etc.) open and close independently, so the
colour bar stays open after you're done with the pen.

- **Plan:** the colour bar may open on top of the tool options (as now), but closing the tool
  options, or switching to a tool without colours (eraser, selection without a selection…),
  closes it too. Opening the colour bar alone (button or Ctrl+C) still works.
- **Question:** should picking a colour also close the colour bar? *Recommended:* no, you often
  pick a few in a row; it closes with the tool options instead.

### 16d. ~~Pen outline preview~~ (built 2026-12-06, as recommended: hover only, no setting)

The eraser shows a dashed circle of its size while erasing.

- **Plan:** a circle of the pen's size (pressure 0.5 width) where the pen or mouse hovers over
  the page (stylus hover on Android, mouse on desktop), hidden while drawing. Same look as the
  eraser outline (dashed, theme colour).
- **Question:** also while drawing (showing the tip under the pen)? *Recommended:* no, the
  stroke itself shows that; hover only.
- **Question:** a setting to turn it off? *Recommended:* no setting unless it annoys you.

**Built:** where a pen or mouse hovers over a page, a dashed circle shows the pen's size at
medium pressure (or the eraser's size), hidden while drawing and when it leaves the page. It's
drawn on its own layer, so hovering doesn't redraw the page's strokes.

### 16e. ~~Page patterns: exact spacing, offset and scale~~ (built 2026-12-06)

Today the spacing (`lineHeight`) is a whole number of page units (≈ 0.21 mm on A4, so 5 mm is
5.04 mm), every pattern starts `2 × lineHeight` from the top, and lines run edge to edge.
Printing with a margin shrinks the page, and with it the lines.

- **Plan, one *Pattern* section in the note's background settings:**
  - spacing in mm with decimals (stored as a double; older Saber rounds it);
  - **print scale**: a factor (e.g. 0.97) or "my printer's printable area is W × H mm", from
    which the factor follows, so a printed 5 mm grid measures 5 mm;
  - **offset**: where the first line/grid line starts (top and left), in mm;
  - **side padding** (16g): space left and right (and top/bottom?) without pattern.
- **Question:** per note, or a default for new notes plus per note? *Recommended:* per note,
  with *Use as default for new notes*.
- **Question:** should the print scale apply only to exports/printing (the screen stays true
  size) or also on screen? *Recommended:* only when exporting/printing.
- Older Saber versions ignore the new fields and draw the pattern as before.

**Built:** a collapsed *Pattern layout* section under the line spacing in the note menu, with
fields in mm (decimals, comma or point): spacing, first line from the top, first column from
the left, margin left/right, margin top/bottom, and a print scale. Stored per note as
`PatternLayout` (keys `lx`, `po`, `pp`, `ps`, saved only when set); `lineHeight` follows the
spacing rounded, so older Saber and typed text keep working.

- The mm chips (5, 6, 7, 8, 10 mm) now set exactly that spacing; the slider still sets whole
  units and drops an exact spacing.
- **Differs from the plan:** no *Use as default* button. Like the pattern, spacing and
  thickness already do, the last layout you set is used for new notes (less UI).
- The print scale widens the pattern in PDF exports only. **Added 2026-12-06** (margins instead of
  the printable size since 2026-12-07): a calculator
  button next to it works it out from the paper and the printable area (A4 with 3 mm margins,
  204 × 291 mm, gives 0.9714, which is what your Epson XP-442 reports over IPP). Saber can't
  ask the printer itself (the print plugin doesn't give margins, and Android has no CUPS), so
  the dialog says where to look, including the `ipptool` command for Linux.
- Spacing is limited to 1–100 mm and the print scale to 0.5–1.5; other values are ignored
  while typing.
- Staff, tablature and Cornell patterns use the spacing and margins but not the start point.

### 16f. ~~Logarithmic pattern~~ (built 2026-12-06, as recommended)

- **Plan:** a new pattern, *log paper*: semi-log (log x, linear y), log-log, and the other
  semi-log (linear x, log y), with a chosen number of decades across the page (1–5) and the
  usual 1–9 subdivisions per decade, major lines at the decades.
- **Question:** which of the three do you need, and should the decade count be a setting?
  *Recommended:* all three as one pattern with a *Log axes* choice; decades per page as a
  number next to the spacing.

**Built:** a *Log paper* pattern. While it's selected, the menu shows *Log axes* (across, up,
both) and *Decades per page* (1–6). Lines are at 1–9 of each decade, with the decades twice
as thick, counted from the left and from the bottom. With both axes, the decades up the page
are as tall as they are wide. A linear axis uses the spacing, like a grid. The page margins
apply. Stored in the note's pattern layout (`la`, `ld`). Older Saber shows these notes
without a pattern.

**After testing (2026-12-07):** log-log paper has its own decades up (until set, as tall as
they are wide), and each log axis can count from the other side (from the right, from the top).
Decades are set with − and + (or by dragging). Stored as `lu`, `lrx`, `lry`.

### 16g. ~~Pattern side padding~~ (built 2026-12-06, with 16e)

- Part of 16e: a margin on the left/right (and maybe top/bottom) where no pattern is drawn,
  in mm. **Question:** same for all four sides or each separately? *Recommended:* left/right
  and top/bottom as two values.

### 16h. ~~Ruler: finer marks and labels as you zoom~~ (built 2026-12-06, as recommended)

Today marks are every mm with labels every cm; marks closer than 3 px are left out when zoomed
out, but zooming in adds nothing.

- **Plan:** the ruler picks its levels from how much room there is on screen, like a map's
  scale: zoomed out, cm marks only (labels every 5 or 10 cm if they'd overlap); normal, mm
  marks with cm labels; zoomed in, mm labels too (smaller, e.g. "5" between cm labels, or
  every mm), and further in, 0.5 mm and 0.1 mm marks. Lengths and label sizes follow the
  level, so the most important marks stay the longest and boldest. Same for inches (1/32,
  1/64) and points.
- **Question:** labels for sub-units as "5" (mm within the cm) or "1.5" (cm with decimals)?
  *Recommended:* mm as plain small numbers ("5"), cm stay as they are.

**Built:** zoomed in, the ruler adds half and then tenth millimetre marks (1/32 and 1/64 inch,
half points) once they're at least 6 px apart, with the longer marks staying on mm, 5 mm and
cm. Between the cm labels, small mm labels ("5", then every mm) appear when they fit.
Zoomed out it thins marks and labels as before.

**After testing (you chose A, 2026-12-06):** the first label past the ring also shows its
unit ("3 cm", "2 in", "4 pc"), or the next one if it has no room; small mm labels next to it
make way.

### 16i. ~~Repeating patterns for dividing and adding parts~~ (built as Divide and Repeat, 2026-12-06/07)

Your idea: patterns that repeat *n* times, to split a page or an area into equal parts and to
add more parts. Questions to settle before a design:

- **What gets divided?** The whole page (e.g. 3 equal columns or rows, each with its own
  pattern), a drawn area (select a box → divide it into n), or a line (mark n equal steps)?
- **What's in each part?** An empty frame, a copy of a template (e.g. a table cell, an exercise
  box), or a pattern (lines/grid) per part?
- **Adding parts:** append a part (the page grows / a new page), or insert between parts and
  re-divide so all stay equal?
- **Editable afterwards?** Changing n later re-divides (needs the parts to be one object, like
  shapes are), or it's a one-off that leaves plain lines/strokes?
- Related tools elsewhere: GoodNotes/Notability templates, OneNote's "rule lines", CAD's
  *divide* and *array*. A first step could be *Divide* in the selection menu (a box or line
  into n equal parts, with marks or lines) and *Array* (repeat the selection n times with a
  spacing), both one-offs; templates per part later.

**Built (you chose A, 2026-12-06), both one-offs; reworked 2026-12-07 after your testing:**
two buttons in the selection bar (no menu):
- *Divide into equal parts*: one selected straight line gets marks across it at n equal steps;
  one selected four-cornered box (also turned) gets columns × rows of lines. The new lines look
  like the stroke divided. Greyed out for anything else.
- *Repeat side by side*: copies of the selection, right or down, n in all, with a gap in mm.
- Either one swaps the bar for its options and shows the result on the page right away, updating
  as they change; ✓ keeps it (one undo step), ✕ removes it, ending the selection keeps it.
- Every number (here and in the page menu) has − and + beside it and changes when dragged
  sideways; tapping it types.


### 16j. ~~Scribble to erase rarely works~~ (improved 2026-12-06, with the fade)

Your report: it "kinda sucks and rarely works". Likely causes, from the code
(`tools/scribble_erase.dart`):

- **Recognising the scribble is too strict:** it needs 4 turns, and every stretch between turns
  must span at least half of the whole scribble's extent (`minLegFraction`). Real scribbles vary
  in width, drift sideways along a word and get smaller towards the end, so many don't count.
- **What it erases is too strict:** a stroke is erased only if it lies *mostly inside* the
  scribble's convex hull (the lasso's `minPercentInside`). Scribbling across a word that sticks
  out above or below, or over the middle of a long line, erases nothing.
- No feedback: nothing shows that a scribble was recognised until the pen lifts, so a failed one
  just stays as ink.

**Plan:**
1. Collect real scribbles first: with a debug log (or by saving the failed ones from a note
   you scribble in), record ~20 of your scribbles that should erase and some handwriting/shading
   that shouldn't, and turn them into tests (they're just point lists).
2. Recognition: judge each stretch against the *local* width of the scribble (its neighbours),
   not the whole extent; allow drift along the main direction; 3 turns may be enough for a short
   word.
3. Erasing: erase strokes the scribble *crosses* a lot (e.g. a large share of the stroke's
   length lies within the scribble's band, or the scribble crosses it several times), not only
   strokes inside its hull; never erase strokes it barely touches.
4. Feedback (optional): once the scribble is recognised while drawing, the strokes it would
   erase fade, so you know before lifting.
- **Question:** do you want the feedback in 4? *Recommended:* yes, it makes the gesture
  predictable.
- **Question:** should it also erase images/text it covers? *Recommended:* no, strokes only (as
  decided in section 6).
- Bug/tuning work: after collecting the scribbles, straight to code.

**Done (2026-12-06):** instead of collecting scribbles by hand, I ran the recogniser over every
stroke of a copy of your notes (34 notes, 65 596 strokes) and plotted what it caught. The
scribbles left in your notes looked like failed attempts: steep zigzags up and down across a
word, and dense ones over a few small marks, that erased nothing.
- Recognition: also counts a zigzag *across* the main direction (up and down while moving along
  a word). Each stretch only has to be 40 % of the height there, and it has to stay steep with at
  least 6 turns, so "w", "m", "vvv" and "eee" handwriting don't count.
- Erasing: besides what's mostly inside it, a stroke is erased if at least 30 % of its length is
  under the scribble *and* the scribble crosses it at least twice. A line it only touches (e.g.
  an axis through a dot circled over) stays.
- Over all your notes, 10 strokes would now erase something (4 before), all of them real
  scribbles, and none of the handwriting erases anything.
- The fade while scribbling (4, you said yes): what the scribble would erase if lifted now is
  drawn at 30 % opacity, checked at most every 100 ms.

**Keeping a scribble (you chose A, 2026-12-06):** holding the pen still before lifting (the
hold-to-shape delay, or its default if that's off) keeps the scribble as ink: the faded strokes
come back at once. A scribble held still doesn't become a shape. And one undo after a scribble
erase brings the strokes back and keeps the scribble; a second undo takes the scribble away.

### 16k. ~~Bug: undo doesn't bring back a deleted picture~~ (fixed 2026-12-06)

Your report (2026-11-15): deleting a picture (or similar) and pressing undo doesn't restore it.
The undo code does re-add the images of an `erase` step (`EditorState.undo`, `.erase` →
`.draw`), so the step probably arrives empty or the image doesn't show again:

- Deleting a selection records `select.selectResult.images` itself, the list the selection
  keeps; if unselecting clears that list afterwards, the undo step has no images left.
- A removed image is dropped from the `AssetCache` (`removeImage`); when it's added back it
  has to load again, which may fail for an image that was never saved (a new picture).
- Also to check: deleting through the image's own menu (`onDeleteImage`), PDFs as page
  backgrounds, and redo.

Bug: reproduce in a test for each way of deleting (selection, image menu, eraser?), fix,
straight to code. Fixed: deleting a selection of only pictures failed while recording the undo step (it took
the page from the first stroke, and there was none), after the pictures were already gone.
Recolouring such a selection failed the same way. The image menu's delete already worked.


### 16l. ~~Moving pictures (and selections) to another page~~ (built 2026-12-06)

Your request (2026-12-06). Pictures, like strokes, belong to one page and are stored in that
page's coordinates; dragging one (or a selection) past the page's edge keeps it on its page,
cut off at the edge. Plan: when a drag ends with the picture's (or selection's) centre over
another page, move it there: convert the position into the new page's coordinates (pages can
differ in size), move it between the pages' lists, and record one history step so undo puts it
back on the old page.
**Question:** only when dropped clearly on the other page (centre over it), or should it also
follow while dragging (shown on both pages until released)?

**Built (2026-12-06, you chose: when dropped with its middle on the other page):** a picked-up
picture can now be dragged until its middle is a little past the top or bottom of its page
(`CanvasImage.dragBounds`). Dropped there, it goes onto the page above or below, at the same
place on screen (its middle on the page even if dropped in the gap), and stays picked up.
Without a page there it goes back onto its page. One undo step puts it back.
A selection (including pictures selected with a tap) follows onto the next page while dragged.
**Fixed after testing (2026-12-06):** that used to go by where the finger was, so a tall
picture held near its top had to be dragged much further; it now goes by the selection's
middle, once it's past the middle of the gap between the pages.

### 16m. ~~Bug: selection handles outside the page can't be used~~ (fixed 2026-12-06)

Your report (2026-12-06). A gesture is given to the page under the finger
(`onWhichPageIsFocalPoint` in `editor.dart`), and outside every page nothing gets it, so a
selection's scale/rotate handles, and the move handle on its stem below the box, can't be
grabbed where they stick out past the page edge (or into the gap to the next page). Fix:
before looking for the page, check the current selection's handles (in its page's
coordinates); a hit goes to that page even if the finger is outside it. Bug: test with a
selection at each edge of the page, straight to code. Fixed (`pageForGestureAt`); also, dragging by
the move handle went onto the next page as soon as the handle (not the selection) was past
the edge. Found on the way: a pinch right after a one-finger touch that drew nothing took
back the change before it (e.g. your last stroke), fixed too.

### 16n. ~~Zooming out further than a wide (landscape) page~~ (fixed 2026-12-06)

Your report (2026-12-06). A page is laid out at most as wide as the window (`_PagesBuilder`),
and zoom stops at `kMinScale` (0.3) or earlier: the canvas has no room above and below the
pages (`boundaryMargin` vertical 0), so a short note (e.g. one landscape page) stops zooming
out as soon as its height fills the window. Likely fix: give the canvas vertical room when the
pages are shorter than the window (centring them), and check whether 0.3 is low enough.
Fixed: the canvas grows room around the pages as needed (`roomToZoomOut`), so zooming out
always reaches 0.3. Before, one landscape page on a phone even forced a zoom of 1.83, so its
full width couldn't be seen. The first page's top (and the last one's bottom) still can't be
scrolled away from the window's edge in a long note, so a rotate handle above the first page
stays hidden under the toolbar there.

## 17. Requests from 2026-12-07

### 17a. ~~Printer setup as a general setting~~ (built 2026-12-07)

Your idea: the printable area isn't really about one note's pattern but about the printer, and
printers do one of two things with their margins: **shrink** the page to fit inside them, or
**cut off** what's in them (printing at 100 %). Either way, mm lines should come out true.

- **Plan:** one *Printer* setting (Settings → Editor): the paper (A4, Letter, … or custom),
  the four margins (− / +, or the `ipptool` values), and *Shrink to fit* / *Cut off*. The
  calculator dialog becomes this setting's editor; the per-note *Print scale* field goes (old
  notes' values still apply).
- **Shrink to fit:** as now, PDF exports space the pattern 1 ÷ scale wider, with the scale
  worked out from paper and margins, so lines print exactly the chosen spacing apart. The
  pattern is widened about the page's middle (where printers shrink towards), so it also starts
  where it does on screen, measured from the paper's edge.
- **Cut off:** nothing is scaled (lines print true already); the pattern is shifted to start
  inside the printable area, so no line is cut in half at the edge and the margins aren't
  lost under it.
- Only the pattern is adjusted; writing on the page prints as the printer makes it (shrunk,
  or as is).


### 17b. ~~Divide and Repeat, second round~~ (built 2026-12-08: grid with directions, one gap, divide by mm; no drag handle, as decided)

After testing: Divide works, Repeat doesn't; Repeat only goes right or down, one way at a time;
Divide only takes a number of parts, not a length.

- **Repeat in two directions at once:** an *Across* and a *Down* count (a grid of copies,
  *Across × Down*), each with its own ← / → or ↑ / ↓ toggle, so copies can go any of the four
  ways. One gap for both.
- **Drag to repeat:** a handle on the last copy; dragging it out adds copies as they fit (like
  filling cells in a spreadsheet), so the counts can be set by pulling instead of with steppers.
- **Gap:** − / + in whole mm (typed: any value); copies start a little apart, so a copy isn't
  mistaken for the original grown wider.
- **Divide by length:** *Parts* or *Every … mm*: marks every so many mm along the line (or
  columns/rows of that width/height in a box), what's left over at the end.


## 18. Requests from 2026-12-08 (all built)

### 18a. Smaller PDF exports

**Built:** patterns, highlighter (see-through, darkening) and pens as shapes; pictures as their own files (JPEG/PNG kept, or made smaller when they have more pixels than needed; SVG as shapes; turned pictures too); pencil, typed text and background pictures as pixels cut to where they are. Settings → *Best quality PDFs* keeps pictures as they are and draws pixels at twice the resolution. Without it, pencil is a JPEG with a lossless mask. Imported PDF pages stay pictures. Code: `EditorExporter.generatePdf`, test `test/pdf_export_test.dart`.

**What happens now** (`lib/data/editor/editor_exporter.dart`): each page becomes one full-page
screenshot at twice the page's resolution, stored losslessly. Only plain pen strokes go on top as
vector lines. Everything else is pixels in that screenshot: the pattern, pictures, highlighter,
pencil and typed text. Measured on single pages:

| Page | PDF size |
|---|---|
| Empty, no pattern | 22 KB |
| Lined | 22 KB |
| Grid | 136 KB |
| Dots | 41 KB |
| 23 pencil strokes | 1.2 MB |

A photo is drawn again at twice the page's resolution and stored without loss. A 0.5 MB JPEG can
then take several MB in the PDF, and it gets blurrier at the same time.

**Plan:** put things into the PDF as what they are, not as pixels:

1. **Patterns as vector lines.** Grid and dot pages shrink to a few KB, and the lines stay sharp at
   any zoom or print size.
2. **Pictures as their own files.** JPEGs go in unchanged, PNGs compressed, and SVGs as vectors,
   each placed and cropped where it sits on the page. A photo page is then about the size of the
   photo, at its full resolution.
3. **Highlighter as vectors with transparency.** PDFs do support transparency; the comment saying
   otherwise is out of date.
4. **Only pencil strokes (their texture) and typed text stay pixels**, covering just their own
   area, and only on pages that have them. A page with nothing like that needs no picture at all.
5. **An export choice**, *Smaller file* or *Best quality*, which only sets the resolution and JPEG
   quality used for whatever still has to be pixels.

Steps 1–4 make files smaller and sharper at the same time, so they need no setting. Step 5 is
optional.

### 18b. Copying between notebooks

**Built:** *Copy* in the selection bar, Ctrl+C / Ctrl+X, *Paste* in the menu or Ctrl+V; a picture goes on the system clipboard too. Code: `lib/data/editor/selection_clipboard.dart`, test `test/selection_clipboard_test.dart`.

There is no copying of ink now: Duplicate stays in the same note, and pasting only takes pictures
from the system clipboard.

**Plan:**

- **Copy** (and **Cut**) in the selection bar, plus Ctrl+C / Ctrl+X. This keeps the selection (ink,
  shapes, pictures and their files) in Saber's own clipboard.
- **Paste** in the other note, from *Insert* or with Ctrl+V. It goes in the middle of the view on
  the current page, selected so it can be moved straight away. It works between any two notes,
  including side by side, until the app is closed.
- **Optionally:** copy also puts a picture of the selection on the system clipboard, so it can be
  pasted into other apps.

### 18c. Rotating in steps under 45°

**Built (decided: free rotation):** ink and pictures turn by any angle; a *Rotation* field in the selection bar shows the turn from how they were, with a reset. Test `test/free_rotation_test.dart`.

Ink already rotates in 1° steps; it only snaps to multiples of 15° when within 0.75° of one.
Pictures can't be rotated at all, apart from quarter turns when the page is turned.

**Question:** was it pictures (or a selection with a picture in it, which has no rotate handle)?
If so, the plan is free rotation for pictures: an angle saved with the picture (older versions show
it unrotated), drawn and exported turned, with the same rotate handle and snapping as ink.

### 18d. Millimetre paper

**Built:** orange; the spacing's square in tenths, a medium line at the half and a frame. Test `test/millimetre_paper_test.dart`.

A new pattern: fine lines every 1 mm, medium lines every 5 mm and bold lines every 10 mm, at true
size (and true size in print, through the printer setting). Margins and where the pattern starts
work as for grid paper.

**Questions:** should the spacing setting change the fine step (1 mm by default), or be fixed? And
should it use the classic orange or green colour, or the note's pattern colour like the other
patterns?

### 18e. A different pattern on some pages

**Built:** *All pages / This page* in the pattern menu; the page manager marks such pages. Code: `lib/data/editor/page_pattern.dart`, test `test/page_pattern_test.dart`.

Each page can have its own pattern and layout, overriding the note's. The pattern menu gets a
choice of *All pages* or *This page*. The page manager marks pages that have their own pattern,
and offers *Use the note's pattern* to undo it. Saved with the page; older versions show the note's
pattern on it.

### 18f. Showing what the printer leaves out

**Built:** the shaded strip (on screen only), exports true to size, the warning with *Show me*, and *Fit everything*. Code: `lib/components/canvas/printer_strip.dart`, test `test/printer_strip_test.dart`.

**The problem.** A printer can't print the edges of the paper, and what happens to them depends on
the printer:

- **Cuts off:** anything written in the margins is lost.
- **Shrinks to fit:** nothing is lost, but the whole page prints smaller. The pattern is drawn
  bigger to make up for that, so the lines come out true to size, but the writing doesn't. Writing
  then no longer sits exactly on its lines, more so towards the edges.

Hiding these differences with tricks would always leave one of them wrong. The proper fix is one
model for both: **the printable area is what prints at true size.**

1. **On the page, a shaded strip** shows where the printer can't print. It's drawn only when a
   printer is set up, never exported, and can be turned off. You see what will be lost while
   writing, not after printing.
2. **Exports map the printable area to true size.** For a shrinking printer, the whole page (ink,
   pictures and pattern alike) is drawn bigger about its middle, by exactly as much as the printer
   shrinks it. Writing then prints true to size and stays on its lines; only what's in the shaded
   strip falls outside. A cutting printer needs no change.
3. **A warning on export** if anything lies in the shaded strip, saying which pages, with *Export
   anyway* or *Show me*.
4. **For pages meant to be printed, optionally:** new pages can be made the size of the printable
   area instead of the paper, so there's no strip at all.

Steps 1–3 belong together; step 4 is a later option. *Fit everything* (today's shrinking, where
writing prints slightly small) stays available for whoever prefers it.

## 19. Requests from 2026-12-09 (plans, for confirmation)

**Built already (fixes):**
- Circles drawn with a gap of about a tenth, or drawn on past their start, are recognised. A stroke
  counts as closed where it comes back near its start after its far side.
- Hooks where the pen lands or lifts (up to 0.15 of the size, turning more than 75°) are left out
  when trying a closed shape, so a circle with curled ends is still one.
- With *Tidy shapes* on, a recognised ellipse becomes a circle (a squashed circle is meant as one);
  stretch it into an ellipse afterwards. With it off, ellipses stay as drawn.
- Undo after a stroke became a shape goes back to the stroke as drawn, then removes it.
- Number boxes in mm: dragging across them moves 0.1 mm a step, − and + stay 0.5 mm.

**Decisions (2026-12-09):** the order in 19j is fine; the pencil joins the pen (19f); shapes go
in category buttons that open grids (19g); dragging a side's middle handle bends it (19d);
equations live in the text tool, exported as pictures for now (19i).

### 19a. Fill any closed area (a real paint bucket)

**Now:** only the inside of one shape can be filled; freehand loops, areas closed by several
strokes and halves of a crossed shape can't.

**Plan:**
- **Finding the area:** a tap draws the ink near it into a hidden picture of the page.
  Small gaps are closed by thickening the ink by a few stroke widths. The area around the tap is
  flooded, shrunk back by the same amount, and its outline traced and smoothed into a path.
  If the area runs off the page (nothing closes it), nothing is filled.
- **Where it's saved:**
  - If the area is exactly the inside of one stroke (a shape, or now also a freehand loop) the fill
    belongs to that stroke, as now: it moves, turns and reshapes with it.
  - Otherwise (between several strokes, or one half of a circle with a line through it) it's a fill
    of its own, under all ink. The lasso picks it up with what's around it.
- **Engineering:** the flood fill and outline tracing are their own module (`FillArea`), tested on
  pictures: rings, gaps, crossed shapes, nested shapes, open shapes, and a full page of
  handwriting (for speed). The resolution and gap closing are constants in one place. PDF export
  draws both kinds as vector shapes (as fills are now).

### 19b. Erasing fills (built 2026-12-09 with the eraser filter; holes in fills not yet)

- The eraser (either mode) touching a fill inside its outline removes only the fill; touching the
  outline erases as before. Each is one undo step.
- An eraser filter *Fills* (see 19h) erases nothing but fills.
- Later, if wanted: the area eraser cutting a hole out of a fill instead of removing it whole.

### 19c. Fill colour from the outline

- The fill tab gets a choice: **Picked colour** (as now) or **From outline**.
- From outline: the colour of the stroke around the area. Where several strokes of different
  colours close it, it's their blend, each counting by how much of the border it makes. The
  opacity slider applies either way.

### 19d. Arcs and curves as shapes

**Now:** free curves are possible but hidden: drag a side's middle handle to add a corner, then
long-press it → *Smooth*.

**Plan:**
- **Sides can be arcs:** each side of a shape is straight or a true circular arc, saved as how far
  it bulges. A half circle is one straight side and one arc; a pie slice two straight sides and one
  arc.
- **Editing:** dragging a side's middle handle bends it into an arc through the finger. Adding a
  corner moves to long-pressing the middle handle → *Add corner*. Dragging it back level makes the
  side straight again.
- **Placing:** a new *Arc* entry in Insert → Shapes. Dragging from one end to the other gives a
  half circle arc. It can take arrow heads, like lines.
- **Recognising (hold to shape / Auto):** each piece between corners is tried as a line, then as an
  arc. This gives arcs, half circles, pie slices, D shapes and rounded rectangles. Waves and
  S-curves stay ink.
- **Older versions** and saved notes: an arc side opened in older Saber shows as straight; nothing
  is lost when it's opened again here.

### 19e. Combining shapes (intersection, union, cut out)

- Select two or more closed shapes; the selection bar gets **Combine**, with three choices: *Join*
  (union), *Overlap* (intersection) and *Cut out* (the top shape cut out of the others).
- The result is one shape. Its corners are the originals' corners plus where the outlines cross,
  and curved parts stay arcs (19d), so it can still be edited.
- Needs 19d first. With 19a, crossed shapes can already be *filled* in parts without this.

### 19f. Fewer toolbar buttons (built 2026-12-09, laser pointer in the highlighter's tab too)

The writing group goes from 7 buttons to 5:
- **Fill joins the highlighter's button:** its tab holds highlighter, tape and fill, and the button
  shows the one in use, as it does for tape now.
- **The pencil joins the pen's button,** as a modifier: the pen tab already chooses *dynamic size*
  (fountain pen, follows pressure) or *consistent size* (ballpoint). Next to that comes
  **Ink · Pencil**: the same pen drawn with the pencil's grain. So there are four pens: fountain,
  ballpoint, pencil with pressure (today's pencil) and pencil with a consistent size (new).
  - Each keeps its own colour, size, style and opacity, as now, so switching back gets your pencil
    settings back.
  - Saved strokes don't change: the pencil is still told apart by its tool, and pressure is already
    saved per stroke.
  - Notes last left on the pencil open on the pen button with *Pencil* chosen.
- **Customise toolbar** (10a): later, if more buttons arrive.
- The tools in 19h add no toolbar buttons: the eraser filter goes in the eraser tab, the eyedropper
  in the colour bar, insert space in the select tab, the compass in the ruler's picker.

### 19g. Shapes in grids (built 2026-12-09 without the arc shapes; named *Lines · Closed shapes · Graphs*)

The shapes bar becomes: **Auto · Lines · Shapes · Graphs**, then size, line style and opacity.
- Each category button shows the shape last picked in it. A tap picks that shape; a tap on the
  button already picked opens its grid, a small panel of shapes drawn as themselves.
  - **Lines:** line, arrow, double arrow, arc, curve (smooth, through the points you add).
  - **Shapes:** rectangle, ellipse, triangle, parallelogram, polygon, star, half circle, pie slice.
    Polygon and star show the corner count picker inside the grid.
  - **Graphs:** axes (room for more later, e.g. a grid or a number line).
- The grid panel sizes itself to its shapes and stays inside the window, opening towards the page.
- Settings saved with a shape name keep working; each name belongs to one category.
- Engineering: categories are data (`ShapeSample` gets a category), so a new shape is one entry.
  Tests: every shape reachable within two taps, the grid inside the window at phone and desktop
  sizes and with the toolbar on each side.

### 19h. More tools (first the most useful, each built and tested on its own)

1. **Eraser filter:** a choice in the eraser tab: *Everything* · *Pens* · *Highlighter & tape* ·
   *Fills*. It's remembered, and applies to both eraser modes. Scribble-to-erase and double-tap
   erase keep erasing everything. Small.
2. **Eyedropper:** a pipette button at the end of the colour bar. The next tap on the page takes the
   colour of what's under it: a stroke's colour, a fill's colour or a picture's pixel. That colour
   becomes the current one and goes into the recent colours. Small.
3. **Insert or remove space:** a third mode in the select tab. Drag down from a line to push
   everything below it down; drag up to pull it up (only into empty space). Medium.
4. **Compass:** a fourth instrument in the ruler's picker. Set the centre and the radius, then draw
   along it; it makes arc shapes (19d), so it comes after them. Medium.
5. **Equations:** in the text tool, see 19i. Medium.

### 19i. Equations in the text tool (decided: no separate box)

- **Writing one:** in typed text, `$…$` becomes an equation in the line, `$$…$$` one on its own
  line, once the closing `$` is typed. Tapping it shows the source to edit. A literal dollar is
  `\$`. No new button.
- **Two ways of writing, mixed freely:**
  - **LaTeX:** `\frac{a}{b}`, `x^{2}`, `\sqrt{x}`, `\alpha`.
  - **Word's quick equations** (UnicodeMath, Word's linear format): `a/b` builds a fraction,
    `(a+b)/(c+d)` too, `x^2`, `x_(i+1)`, `\sqrt(x)`, `\alpha`, and symbols typed directly
    (α, ², √, ≤). A literal slash is `\/`, as in Word.
  - Both are turned into one form (LaTeX) for drawing and saving, so an equation looks the same
    whichever way it was written; the source stays as you typed it.
- **Drawing:** a pure Dart KaTeX renderer (`flutter_math_fork`), offline on every platform. The
  text tool (Quill) already supports embedded items, which is how equations sit in the text.
- **Pasting:** LaTeX and UnicodeMath paste as text and become equations inside `$…$`. MathML (from
  websites and Word's *Copy as MathML*) is converted where it can be.
- **Imported PDFs** keep their equations as drawn on the page.
- **PDF export:** as a sharp picture for now; real text later, with typed text as PDF text.
- **Tests:** the UnicodeMath → LaTeX conversion on Word's documented examples, `$` edge cases
  (prices like `$5`, escaped dollars, unclosed `$`), and saving and loading.

### 19j. Order (agreed)

1. Toolbar (19f: fill into the highlighter's button, pencil into the pen's) and the shapes grids
   (19g, without arc, curve, half circle and pie slice until 19d).
2. The eraser filter and the eyedropper (19h 1–2).
3. Fill any closed area, fill colour from the outline, erasing fills (19a–c).
4. Arcs (19d, adding the arc shapes to the grids), then combining shapes (19e) and the compass.
5. Insert space (19h 3) and equations in text (19i).

## Order

1. ~~Opacity, scribble to erase~~ (built)
2. ~~Lasso actions~~ (built)
3. ~~Zoom window, side by side~~ (built)
4. ~~Tape, double tap to erase~~ (built, fixed after feedback)
5. ~~Toolbar clean-up (section 10)~~ (built: *Tools*, fullscreen stays one tap)
6. ~~Choosing PDF pages (section 12)~~ (built)
7. Research for section 11 (shapes done: section 13; the other categories next)
8. Shapes (section 13): ~~step 1 (13a)~~ built (13b); ~~C (placing)~~ built (13c); next E (fill),
   then B (recognising)
9. Section 14 (smaller requests), each planned first
10. ~~Rotating a page (section 15)~~ (built)
11. Section 16 (2026-11-15, 2026-12-06): the bugs 16a (Recent), 16k (undo of deleted
    pictures), 16m (handles outside the page), 16n (zooming out) and 16j (scribble to erase)
    first (all done; 16a waits for your `--verbose` logs); 16l built; 16b–16h built 2026-12-06; 16i waits for your choice
12. ~~Section 17~~ (built 2026-12-07/08)
13. Section 18 (2026-12-08): plans waiting for your answers (see `RELEASE_OVERVIEW.md`)

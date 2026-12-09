# Release overview (2026-12-08)

Everything in one place: what this round added and what's planned. The
details of each plan are in `FEATURE_PLANS.md` (section numbers in brackets); the full list of fork
features since October is in `README.md`.

> [!NOTE]
> Everything below is pushed to `main` (Delici0u-s/saber). Tests: the full suite passes except
> the 17 screenshot tests that already failed before (home, login, settings, glassy container,
> sentry consent screenshots). Nothing was installed on the tablet or on Linux.

## Next release: wording

Only these two go in the next release's notes (the rest of this round waits until you've tested it):

```text
• New millimetre paper pattern: orange, like the printed paper. The spacing setting sets the big squares, which are divided into tenths with a medium line at the half (thin 1 mm, stronger 5 mm, strongest 1 cm lines at 10 mm spacing). The grid is whole squares, centred with a 1 cm margin (added to the pattern's own margins).
• Any page can have its own pattern: choose "This page" instead of "All pages" in the pattern menu to change that page's pattern, spacing, line thickness and layout. The pattern belongs to the page, so it stays with it when pages are moved or added. Typed text and exports follow it. The page manager marks these pages, and its button gives them the note's pattern again.
```

## This round (2026-12-06 to 12-08)

### Writing and drawing

| What | How it works now |
|---|---|
| Ink stays on the page | Strokes that run past the page's edge are cut off there. The part off the page is kept but not shown. |
| Dotted and dashed lines | A *Gap* stepper in the pen options, ×0.5 to ×10, kept per pen and saved per stroke. |
| Hold to shape | 0.25 s is one of the choices. Keep the pen down after the shape forms to stretch and turn it (the point where you held follows the pen, the far side stays put). |
| Shape recognition | Read from the stroke's own corners: any polygon with 3–12 corners (also rotated rectangles, stars and pentagrams), ellipses, lines, connected lines, arrows (a short hook back at one end, or both sides of a head) and double arrows. Curves and other strokes that aren't a shape stay ink. Settings → *Tidy shapes* (on by default) snaps angles to 15° steps and makes nearly regular polygons and squares exact and ellipses whose axes are at least 0.7 of each other circles; narrower ones stay ellipses (up to 5 times as long as wide). Closed shapes may stop short of their start or go past it, and hooks or curls where the pen lands or lifts are ignored. Undo goes back to the stroke as drawn. |
| Fill tool | A bucket in the highlighter's tab, coloured from the colour bar, with its *Opacity* there (40 % to start). Tap inside a closed shape (polygon, ellipse, also old rectangles and circles) to fill it; inside shapes in shapes, the smallest around the tap. Tapping it again with the same colour takes the fill away. The fill is under all ink, so writing in it stays visible; one undo step per tap; kept when moved, turned or restyled; in PDF exports as a shape. Older versions show the outline only. Notes don't open with it. |
| Shape pen → *Auto* | The shape pen is gone from the pen tab; it's *Auto* (first in *Insert → Shapes*): draw roughly, it's recognised as you draw and on lifting, with the pen's colour, size, line style and opacity like the other shapes. Notes last left with the shape pen open with the fountain pen. |
| Locked zoom and window size | With zoom locked, resizing the window (e.g. split screen) keeps pages as big on screen, so a locked real size stays real. Unlocked, pages still fit the new width. |
| Shapes in grids | *Insert → Shapes* shows *Auto · Lines · Closed shapes · Graphs*, then size, line style and opacity. Each group's button shows the shape picked last in it: a tap picks it, a tap once it's picked opens a grid of the group's shapes (polygon and star keep it open for their corner count). |
| Background picture undo | Setting a picture as the page's background, or removing it, can be undone. |
| Eraser filter, erasing fills | The eraser's tab picks what it erases: everything, only pens, only highlighter and tape, or only fills. Inside a filled shape, away from its outline, the eraser takes away just the fill (one undo step). Scribble and double-tap erasing still erase everything. Also fixed: undoing an area erase that cut a stroke in two put back an extra copy of one half. |
| Eyedropper | A pipette at the end of the colour bar. Press the page and the colour under the finger shows in a circle above your finger or cursor and in the colour bar while held (move to look around); lifting takes it as the current colour and a recent one. Ink (within a finger's reach) and fills give their exact colour; anything else gives the pixel as drawn: pictures, background pictures and PDFs, the paper and its pattern. Works with a finger even when finger drawing is off. |
| Landscape pages | All pages are shown at one scale, so a landscape page's ink, pattern and real size match the portrait pages' (it used to be shrunk to the window's width, to about 0.7×). A page wider than the window can be scrolled across; its edges can go past the screen's, up to the middle once it's 1.5× the screen's width (a landscape page at 1× nearly gets there). |
| Millimetre paper on screen | Lines thinner than a pixel are drawn a pixel wide and paler, and the fine (then medium) lines fade out as they get only a few pixels apart, so zoomed out it no longer looks uneven. Exports and prints are drawn exactly as before. Pattern lines are also put on whole screen pixels as you scroll and zoom, so they all look alike instead of some falling between two pixels. |
| Millimetre paper in PDFs and prints | Exported millimetre paper is a picture of the page's paper, made once per page and printer setup at the PDF quality's resolution and smoothly scaled. Its lines are thinner than a viewer's pixel or a printer's dot, so drawn as lines they were shown a whole pixel wide, all alike and unevenly placed; as a picture each keeps its strength at any zoom and in print. Other patterns stay lines, adjusted to the printer's dots so each kind prints equally wide. |
| Page numbers when printing | Page numbers go in the corner of the part the printer set up prints, so a printer that shrinks pages or cuts its margins no longer loses them. |
| Fewer toolbar buttons | The writing group is pen, highlighter, colour, select and eraser. The pen's tab has *Size follows the pressure · Same size throughout* then a *Pencil* toggle (off is ink: fountain pen or ballpoint; on, the pencil with or without pressure, its size, colour and style its own as before) and a *Shape pen* toggle (each stroke becomes the shape it's recognised as when lifted, with the pen's colour and size; undo gives back the stroke as drawn). The highlighter's tab picks highlighter, tape, fill or laser pointer, then shows its options. Each button picks what was picked last in its tab; in a read-only note, the highlighter's button is the laser pointer. With strokes selected, only highlighter and tape restyle them. |
| Hovering shows the pen's size | Outline under a hovering pen, gone after 0.75 s. |
| Scribble to erase | Strokes about to be erased fade while you scribble; holding still keeps the scribble. |

### Selections, Divide and Repeat

| What | How it works now |
|---|---|
| Repeat | A grid: *Across* × *Down* copies, each with a direction (→ / ←, ↓ / ↑), one gap. At most 400 copies. |
| Divide | *Parts*, or by length with the ruler button: *Every … mm* on a line, *Column width* and *Row height* on a box. The rest is left at the end. |
| Speed | Copies reuse the original's outline, and only the latest value is shown each frame, so a fast drag on a number no longer lags. |
| Grabbing small selections | A selection is grabbed where the finger went down, so a small one moves from its middle instead of being resized. |
| Selections stay on the page | Some of a dragged selection always stays on the page, unless it goes onto the page above or below. |
| Number boxes | The value is no longer hidden behind its unit (e.g. *mm*). |

### Pictures, PDFs and copying

| What | How it works now |
|---|---|
| One set of handles | A picture is selected like ink (tap it) and moved and resized with the selection's box. Its own extra handles are gone. |
| Picture options | A *Picture options* button in the selection bar when one picture is selected, or long-press it. |
| Adding pictures | They show straight away (no tap needed), quickly (a smaller copy replaces them when ready), in the middle of the view. |
| Imported PDFs stay sharp | Pages render at the size they're shown; zoomed in, the part on screen is rendered sharp on top once zooming stops. |
| Smaller PDF exports | Patterns, highlighter (see-through, as on screen) and pens are exported as shapes, pictures as their own files (SVGs as shapes), and only pencil and typed text as pixels, cut to where they are. Settings → *PDF quality* (Smallest / Small / Best) sets the default; *PDF+* in the editor's export bar and the home screen's share menu picks a preset or custom values (pencil and text dpi, JPEG quality or lossless, keep pictures) for one export. Imported PDF pages stay pictures. |
| Turning freely | Ink and pictures selected together turn by any angle with the handle. A *Rotation* field in the selection bar (*⟳* row) shows how far from how they were originally, takes a typed angle, and has a reset. Older versions show pictures unturned. |
| Copy between notes | *Copy* in the selection bar (or Ctrl+C, Ctrl+X to cut). *Paste* in the menu (⋮) or Ctrl+V puts it in the middle of the view, selected. A picture of it also goes on the system clipboard for other apps. |
| Picture opacity and pattern on top | Two sliders in a wide tile under the buttons of *Picture options* (0–100 %), also for background pictures and imported PDF pages: *Pattern on top* draws the page's pattern (lines, grid, dots) over the picture that strongly (100 % is as on the page), where it lies on the page; *Opacity* below it. With several pictures (and nothing else) selected, the same button sets them all at once; with ink selected too, there's no picture button. Each drag is one undo step; saved with the picture and kept in copies, PNG and PDF exports. Older versions show it opaque and without the pattern. |
| Selection bar | Lines between its groups of buttons; *Copy* and *Unselect* (✕, like tapping where nothing is) at its right end. The thickness slider is gone: the pen tabs change a selection's size. |

### Patterns, ruler and printing

| What | How it works now |
|---|---|
| Pattern margins | Left, right, top and bottom each on their own. |
| Log paper | Decades up as well as across, each axis can count from the other side, and the options line up in rows. Fine lines like printed log paper (tenths from 1 to 2, fifths up to 5, halves after), fewer where the spacing makes them too close (at least a sixth of it apart). *Thin lines* in the log options turns them off. |
| Spacing slider | Moves in exact 0.5 mm steps and shows mm (5 mm is exactly 5 mm, not 24 units). |
| Millimetre paper | A new pattern: orange, the spacing's square divided into tenths with a medium line at the half (1, 5 and 10 mm lines at 10 mm spacing), in whole squares, centred, 1 cm from the edges plus the pattern's own margins. |
| A pattern per page | The pattern menu has *All pages / This page*. On *This page*, the pattern, spacing, thickness and layout change that page only; typed text and exports follow it. The page manager marks such pages, and its button gives them the note's pattern again. Older versions show the note's pattern. |
| Printer setting | Settings → Printer (or the pattern menu): paper, margins, *Shrinks to fit* or *Cuts off*. Exports adjust the pattern so it prints true to size. |
| What the printer leaves out | With a printer set up, a shaded strip shows on the page where it won't print (on screen only; can be turned off in the printer dialog). Exports print the rest true to size. If something lies in the strip, exporting asks first, with *Show me*. *Fit everything* (in the printer dialog) shrinks the whole page instead, as before. |
| Screen density | Settings → *Measure…*: match an on-screen ruler to a real one with a slider, or type what you measured. |
| Page position pin | The pan button (top left of the canvas): tap pins or unpins the view, hold switches between any direction and horizontal/vertical only (and unpins). Unpinning goes back to the direction it had. |
| Ruler | Opacity 0–100 %; can be pinned to the page (scrolls and zooms with it, and can't be moved or turned by hand until unpinned, its turning ring hidden; not saved). The custom mark spacing has − and + and can be dragged. The small labels between centimetres read .1 to .9. |

### Speed

| What | Before | After |
|---|---|---|
| Loading a 40-page note with 12,000 strokes | 5 s | 0.5 s |
| Fast drag on Repeat's gap (40 steps) | 1.5 s | 0.8 s |
| PDF of an empty grid page | 140 KB | 1 KB |
| PDF of a page of pen writing | 124 KB | 21 KB |
| PDF of a page of highlighter | 145 KB | 12 KB |
| PDF of the stress-test page (thousands of strokes) | 3.1 MB | 1.0 MB |
| PDF of a pencil page | 1.24 MB | 0.92 MB |
| PDF of a page with a large photo | the photo as pixels of the whole page | the photo's own file, made smaller only if it has more pixels than the page shows |

## Planned next

From most to least asked for. Each gets a plan for you to confirm before it's built.

- [ ] **More tools (11):** research what other apps offer (fill, eyedropper, compass, angle
      measuring, snapping to a grid, mirror drawing, sticky notes, tables, smoothing ink,
      handwriting to text) and pick from it.
- [ ] **Long notes:** if scrolling still feels slow on the tablet, measure the first draw of each
      page there (that's what remains: once a page has been shown, it's fast).
- [ ] **Repeat preview:** if it still lags on the tablet, update only the page and the selection
      instead of the whole editor.

## Good to know

- **Repeat on a phone:** with *Across*, *Down* and *Gap* the bar is wider than a phone's screen;
  it scrolls sideways to ✓. On the tablet it fits.
- **New text is English only:** other languages show the English text for this round's new
  buttons and labels until they're translated.
- **Older versions of Saber** open notes from this round. They show default gaps for dotted lines,
  and equal margins on each side of the pattern (or none if they differ).
- **Shrinking printers:** with *Fit everything* on, writing prints slightly smaller than the
  pattern's lines (the pattern alone is adjusted). Off (the default), everything prints true to
  size and the strip shows what's left out.
- **Pencil in PDFs** is still pixels (its grain can't be drawn as shapes), so pencil-heavy pages
  stay the biggest; it's stored as a JPEG unless *PDF+* is set to lossless (or *Best*).

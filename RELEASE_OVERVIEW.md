# Release overview (2026-12-08)

Everything in one place: what this round added, what's waiting for you, and what's planned. The
details of each plan are in `FEATURE_PLANS.md` (section numbers in brackets); the full list of fork
features since October is in `README.md`.

> [!NOTE]
> Everything below is pushed to `main` (Delici0u-s/saber). Tests: the full suite passes except
> the 17 screenshot tests that already failed before (home, login, settings, glassy container,
> sentry consent screenshots). Nothing was installed on the tablet or on Linux.

## Being built (answered 2026-12-08)

- [ ] **Free rotation (18c):** ink and pictures turn freely; a *Rotation* field in the selection
      bar shows how far from how it was originally, with a reset.
- [ ] **What the printer leaves out (18f):** a shaded strip where the printer can't print (on
      screen only, when a printer is set up), exports that print the printable area true to size,
      a warning when something lies in the strip, and *Fit everything* kept.
- [ ] **PDF size (18a):** patterns, highlighter and pictures exported as what they are, pixels
      only for pencil and typed text, and a *Smaller file / Best quality* choice.

## This round (2026-12-06 to 12-08)

### Writing and drawing

| What | How it works now |
|---|---|
| Ink stays on the page | Strokes that run past the page's edge are cut off there. The part off the page is kept but not shown. |
| Dotted and dashed lines | A *Gap* stepper in the pen options, ×0.5 to ×10, kept per pen and saved per stroke. |
| Hold to shape | 0.25 s is one of the choices. |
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
| Copy between notes | *Copy* in the selection bar (or Ctrl+C, Ctrl+X to cut). *Paste* in the menu (⋮) or Ctrl+V puts it in the middle of the view, selected. A picture of it also goes on the system clipboard for other apps. |

### Patterns, ruler and printing

| What | How it works now |
|---|---|
| Pattern margins | Left, right, top and bottom each on their own. |
| Log paper | Decades up as well as across, each axis can count from the other side, and the options line up in rows. |
| Millimetre paper | A new pattern: orange, the spacing's square divided into tenths with a medium line at the half and a frame. At the usual 10 mm spacing that's 1, 5 and 10 mm lines. |
| A pattern per page | The pattern menu has *All pages / Page n*. On *Page n*, the pattern, spacing, thickness and layout change that page only; typed text and exports follow it. The page manager marks such pages, and its button gives them the note's pattern again. Older versions show the note's pattern. |
| Printer setting | Settings → Printer (or the pattern menu): paper, margins, *Shrinks to fit* or *Cuts off*. Exports adjust the pattern so it prints true to size. |
| Screen density | Settings → *Measure…*: match an on-screen ruler to a real one with a slider, or type what you measured. |
| Ruler | Opacity 0–100 %; can be pinned to the page (scrolls and zooms with it; not saved). |

### Speed

| What | Before | After |
|---|---|---|
| Loading a 40-page note with 12,000 strokes | 5 s | 0.5 s |
| Fast drag on Repeat's gap (40 steps) | 1.5 s | 0.8 s |

## Planned next

From most to least asked for. Each gets a plan for you to confirm before it's built.

- [ ] Section 18 above, once answered.
- [ ] **Shapes (13):** filling shapes (E), then better shape recognition: corners, ellipses,
      arrows (B).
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
- **Shrinking printers:** until 18f is built, writing prints slightly smaller than the pattern's
  lines (the pattern alone is adjusted).

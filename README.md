> [!IMPORTANT]
> **Personal fork:** not the official Saber. For the real app, see
> [saber-notes/saber](https://github.com/saber-notes/saber). I just applied some pull requests/features/https://github.com/steveruizok/perfect-freehand-dart/pull/27.
>
> This is a local optimisation for my own use. It **won't be maintained**: no support, no
> releases; upstream is merged in now and then (last: v1.37.1, [`e1fb63c`](https://github.com/Delici0u-s/saber/commit/e1fb63c6)). Everything is on `main`. These features are all good enough for me to use personally, but not good/quality enough for the actual saber repo
>
> Commit links point to where each change was made.
>
> **Fixes**
> - **Invisible dots:** pen taps on Android stylus devices now draw a dot. Fixed in
>   [`perfect_freehand`](https://github.com/Delici0u-s/perfect-freehand-dart/tree/fix/stationary-dots)
>   (upstream PR [#27](https://github.com/steveruizok/perfect-freehand-dart/pull/27)), which
>   `pubspec.yaml` overrides as a git dependency. Remove the override once a release includes it. ([`79a500a`](https://github.com/Delici0u-s/perfect-freehand-dart/commit/79a500a), [`640c910`](https://github.com/Delici0u-s/perfect-freehand-dart/commit/640c910); here [`8304217`](https://github.com/Delici0u-s/saber/commit/8304217b), [`83378a2`](https://github.com/Delici0u-s/saber/commit/83378a22))
> - **Sync:** a save made while that note was uploading is now uploaded too (it used to be dropped). ([`09d1033`](https://github.com/Delici0u-s/saber/commit/09d1033c))
> - **Pencil dots:** taps with the pencil now draw a dot (its taper used to shrink dots to nothing). ([`0ddece1`](https://github.com/Delici0u-s/saber/commit/0ddece13))
> - **Fullscreen:** no more empty bar above the toolbar on Android. ([`3ec0923`](https://github.com/Delici0u-s/saber/commit/3ec09237))
> - **Area eraser:** cuts strokes exactly at its edge; it used to remove whole stretches between a
>   stroke's points, e.g. most of a straight line. ([`6005f64`](https://github.com/Delici0u-s/saber/commit/6005f64a))
> - **Sync flicker:** an open note no longer flickers when changes from another device arrive (also
>   while watching the server): pages, images and unchanged PDFs stay on screen. ([`6d6d1e7`](https://github.com/Delici0u-s/saber/commit/6d6d1e71))
> - **Sync loading:** a note open while it syncs no longer goes blank ("failed to load"): downloads
>   finish writing before the note reloads, and a reload that fails keeps the note as it was. ([`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **Hold to shape:** a straight stroke no longer turns into a line the moment the pen lifts
>   (*Auto straighten lines*); with hold to shape on, it waits for the hold, shows the preview
>   and forms on release. ([`7a45359`](https://github.com/Delici0u-s/saber/commit/7a453594))
> - **Recent:** with the system's animations off, the note just closed no longer disappears from
>   *Recent* until switching tabs.
> - **Blank PDFs:** PDFs and images no longer go blank (also in exports) after adding one before
>   others or reordering pages: saving used to renumber their files on every autosave until all
>   held the same PDF. Their files now keep their numbers while the note is open. ([`a99807b`](https://github.com/Delici0u-s/saber/commit/a99807b5))
>
> **Features**
> - **Pressure-sized dots:** a tap's dot is as big as the hardest pressure applied, and taps are
>   drawn round (also in `perfect_freehand` PR #27). ([`8e380a6`](https://github.com/Delici0u-s/perfect-freehand-dart/commit/8e380a6), [`92c70b3`](https://github.com/Delici0u-s/perfect-freehand-dart/commit/92c70b3); here [`696e65c`](https://github.com/Delici0u-s/saber/commit/696e65cf), [`6df0724`](https://github.com/Delici0u-s/saber/commit/6df0724f), [`b65411f`](https://github.com/Delici0u-s/saber/commit/b65411f2))
> - **Sync while open:** checks Nextcloud for changes every minute (setting *Check for changes*), when the
>   app is resumed and, with *Sync on save*, after each save. The open note reloads when a newer version
>   arrives and it has no unsaved changes. ([`09d1033`](https://github.com/Delici0u-s/saber/commit/09d1033c))
> - **Selection:** one selection button; tap it again to pick lasso or box selection.
>   The selection and eraser buttons show the active mode's icon. ([`59641c0`](https://github.com/Delici0u-s/saber/commit/59641c04))
> - **Eraser outline:** a dashed circle shows the eraser's size while erasing. ([`a671383`](https://github.com/Delici0u-s/saber/commit/a6713837))
> - **Crop images:** *Crop* in an image's long-press menu (pictures only). Crops the pixels, so the result
>   looks the same in other Saber versions; undo restores the original. ([`256e423`](https://github.com/Delici0u-s/saber/commit/256e423e))
> - **Hold to shape:** hold any pen still at the end of a stroke (setting *Hold to shape*, default 1s)
>   to turn it into a shape (editable, see below); keep the pen down to stretch and turn it. Shapes are
>   read from the stroke's corners: any polygon (3–12 corners), stars, ellipses, lines, connected lines,
>   arrows and double arrows; *Tidy shapes* snaps angles, makes nearly regular shapes and squares exact
>   and roundish ellipses circles. Circles may stop short or go past their start, and
>   undo goes back to the stroke as drawn. The shape pen is now *Auto* in *Insert → Shapes*. A *Fill* tool (bucket, in
>   the highlighter's tab) fills the closed shape tapped, under the ink; tap again to take the fill away. ([`8c142f2`](https://github.com/Delici0u-s/saber/commit/8c142f25))
> - **Line styles:** solid, dashed, dotted or dash-dot strokes, picked in the pen and pencil tabs (each
>   pen remembers its own), also kept by hold to shape. Other Saber versions draw these strokes
>   solid. ([`6005f64`](https://github.com/Delici0u-s/saber/commit/6005f64a), [`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **Opacity:** a slider per pen (fountain pen, ballpoint, pencil). ([`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **Tape:** a mode in the highlighter tab; tape hides what's under it until tapped, and hides again
>   when the note is reopened. ([`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **Selection handles:** a selection gets a box with handles to resize (corners keep proportions,
>   sides stretch) and rotate. (Thickness: through the pen tabs, see below.) ([`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **Editable shapes:** recognised and placed shapes stay shapes (also rotated or stretched). Select
>   one to drag its corners, bend its sides, or tap a corner to make it smooth or delete it; corners
>   snap onto other shapes, the ruler and 15° angles. Other Saber versions show them as plain strokes.
>   ([`2ee6acd`](https://github.com/Delici0u-s/saber/commit/2ee6acd1), [`969c959`](https://github.com/Delici0u-s/saber/commit/969c9594))
> - **Place shapes:** *Insert → Shapes*: lines, arrows, rectangles, ellipses, triangles,
>   parallelograms, polygons, stars and axes, dragged out from corner to corner (Shift keeps
>   proportions). ([`5078bde`](https://github.com/Delici0u-s/saber/commit/5078bdeb))
> - **Move handle:** every selection has a handle below it to move it (handy when it's too
>   small to grab).
>   ([`cc86af5`](https://github.com/Delici0u-s/saber/commit/cc86af51))
> - **Position lock:** the pan button (top left of the canvas): tap pins or unpins the view,
>   hold switches between any direction and horizontal/vertical only. Pinned stops scrolling
>   and panning; pinching still zooms,
>   but around where the pinch started, so the page stays put. Trying to move a locked view
>   shows the buttons, so they can be unlocked again.
> - **Zooming out** goes down to the minimum also on short notes (e.g. one landscape page,
>   which on a phone was stuck zoomed in), and selection handles sticking out past a page can be
>   grabbed. A pinch no longer takes back the change before it when the first finger drew
>   nothing.
> - **Undo after deleting a selected picture** brings it back (a selection of only pictures
>   wasn't recorded for undo).
> - **Scribble to erase works more often:** zigzagging up and down across a word counts, and it
>   erases lines that stick out of the scribble when it crosses them back and forth.
>   While you scribble, what it will erase fades, so you know before lifting the pen.
> - **Pictures and PDFs are stored inside the note file**, not in numbered files next to it
>   (`note.sbn2.0`, …) that could get lost; an imported PDF is copied in, not read from where it
>   was picked. Older notes move their files in after they're next opened and saved.
> - **Keeping a scribble:** hold the pen still before lifting and the scribble stays as ink
>   instead of erasing; or undo once after it erased, which keeps the scribble.
> - **Log paper:** semi-log either way or log-log, 1–6 decades per page; fine lines like printed
>   log paper (or none), fewer at bigger spacings.
> - **Exact page patterns:** spacing in mm with decimals, where the first line and column start,
>   margins without pattern, and a print scale for PDF exports (note menu → *Pattern layout*).
> - **Millimetre paper:** orange, the spacing's square divided into tenths with a medium line at
>   the half (1, 5 and 10 mm at 10 mm spacing), in whole squares, centred with a 1 cm margin
>   (added to the pattern's own margins).
>   ([`a70b6e99`](https://github.com/Delici0u-s/saber/commit/a70b6e99))
> - **A pattern per page:** *All pages / This page* in the pattern menu; a page's own pattern,
>   spacing, thickness and layout, marked in the page manager, whose button gives it the note's
>   again. ([`b622fca`](https://github.com/Delici0u-s/saber/commit/b622fca6))
> - **Free rotation:** selected ink and pictures turn by any angle; a *Rotation* field in the
>   selection bar shows the turn from how they were, with a reset. Other Saber versions show
>   pictures unturned. ([`67c2c20`](https://github.com/Delici0u-s/saber/commit/67c2c201))
> - **Copy between notes:** *Copy* in the selection bar (Ctrl+C, Ctrl+X), *Paste* in the menu
>   (Ctrl+V) in any note; a picture of it goes on the system clipboard too.
>   ([`80e852b`](https://github.com/Delici0u-s/saber/commit/80e852b6))
> - **Selection bar:** *Copy* and *Unselect* at its right end; the thickness slider is gone (the
>   pen tabs restyle a selection).
> - **Picture opacity and pattern on top:** sliders in *Picture options* (backgrounds and PDF pages
>   too), several selected pictures at once, undoable, also in exports. *Pattern on top* draws the
>   page's lines, grid or dots over the picture, to write on lines across it.
> - **Sharp imported PDFs:** pages render at the size they're shown, and the part on screen sharp
>   when zoomed in. ([`ffad166`](https://github.com/Delici0u-s/saber/commit/ffad166d))
> - **What the printer leaves out:** with a printer set up, a shaded strip where it won't print
>   (on screen only), exports that print the rest true to size, a warning when something is in
>   the strip, and *Fit everything* to shrink instead. ([`e00b10e`](https://github.com/Delici0u-s/saber/commit/e00b10ed))
> - **Smaller PDF exports:** patterns, highlighter and pens as shapes, pictures as their own
>   files, pixels only for pencil and typed text; *PDF quality* in Settings (Smallest / Small /
>   Best) and *PDF+* in the export bar for one export's own values.
> - **Finer ruler marks when zoomed in:** half and tenth millimetres (1/32 and 1/64 inch), and
>   small labels (.1 to .9) between the cm labels.
> - **Shapes in grids:** *Insert → Shapes* has *Auto*, *Lines*, *Closed shapes* and *Graphs*; tap a
>   group again for a grid of its shapes.
> - **Eraser filter:** erase everything, only pens, only highlighter and tape, or only fills; inside a
>   filled shape the eraser takes away just the fill.
> - **Eyedropper:** at the end of the colour bar; tap it, then press the page: the colour under your
>   finger shows while you hold, and is taken when you lift it (ink, fills, pictures, paper).
> - **Landscape pages** show at the same scale as portrait ones, and can be scrolled past their sides.
> - **Fewer toolbar buttons:** the pencil is a toggle in the pen's tab (beside *size follows the
>   pressure · same size*, so the pencil can keep one size too), as is the *shape pen*, which turns each
>   stroke into the shape it's recognised as; fill and the laser pointer are in the highlighter's tab
>   with tape. Each button picks what was picked last in its tab.
> - **Restyle selected strokes from the pen tabs:** with strokes selected, tap the pen or
>   highlighter tab to make them that kind; its size, line style and opacity apply to them too.
> - **The colour bar doesn't linger:** closing a tool's options closes it too, and so does
>   picking a tool without colours (eraser, laser, selection with nothing selected).
> - **Pen size preview:** hovering with a pen or mouse shows the pen's (or eraser's) size as a
>   dashed circle.
> - **Pictures move between pages:** drag a picked-up picture until its middle is past the top
>   or bottom of its page and drop it; it lands on the page there.
> - **Round dots:** a tap that drifts a little is a round dot without a notch on its edge.
> - **Tap to select** a stroke or image with the selection tool; box selection dragged left to right
>   takes what's completely inside, right to left everything it touches. ([`2ee6acd`](https://github.com/Delici0u-s/saber/commit/2ee6acd1), [`969c959`](https://github.com/Delici0u-s/saber/commit/969c9594))
> - **Scribble to erase** and **double-tap to switch to the eraser**, both in the settings. ([`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **Zoom window:** write big in a panel at the bottom and it appears small in a box on the page;
>   the box moves on by itself when you reach its shaded margin. ([`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **Side by side:** open another note (to read, or write in) or a PDF next to the note, from the
>   ⋮ menu. ([`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **Search:** search notes by name and folder on the home screens. ([`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **PDF import:** choose which pages to import. ([`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **Toolbar:** grouped into *Insert* and *Tools*, shown inline when there's room and as buttons
>   with named rows when not; share is in the app bar. ([`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **Ruler:** the ruler button in the toolbar shows a ruler, a try square (DIN 875, 150 × 100 mm) or a
>   Geodreieck (160 mm, ±7 cm scale, double protractor), picked in the bar it opens; the squares are
>   real size on the page, so they scale with zoom. Drag the body to move it; drag the ring in its
>   middle to rotate it (whole degrees, catching on 15° steps; degrees or radians), or use two
>   fingers or the mouse wheel. A stroke that reaches a side runs along it (and round its corners)
>   until pulled away. Units: mm/cm, inch, pt/pica or a custom mark spacing (real units at *Real
>   size* zoom); how close a stroke has to come is the *Ruler snap distance* setting. ([`06ddf45`](https://github.com/Delici0u-s/saber/commit/06ddf45b), [`25f0d7f`](https://github.com/Delici0u-s/saber/commit/25f0d7fa), [`5b8d8b9`](https://github.com/Delici0u-s/saber/commit/5b8d8b9c), [`8a432da`](https://github.com/Delici0u-s/saber/commit/8a432dab))
> - **Real size:** a HUD button (top left, next to the zoom lock) zooms so a page shows at its
>   physical size: A4 wide, or the paper picked in the *Real size paper* setting (A5, B5, Letter, A3).
>   Uses the screen density reported by Android or by the monitor on Linux, or the *Screen density*
>   setting. ([`bac4cb5`](https://github.com/Delici0u-s/saber/commit/bac4cb52), [`453e918`](https://github.com/Delici0u-s/saber/commit/453e9182))
> - **Paper spacings:** background line height is shown in mm, with presets (5, 6, 7, 8, 10 mm,
>   e.g. 5 mm squared paper). Spacing is a whole number of page units, so 5 mm is 5.04 mm. ([`9f9ec1b`](https://github.com/Delici0u-s/saber/commit/9f9ec1b9))
> - **Finer settings:** line height and highlighter size step by 1; faster options for auto-save (2s)
>   and shape recognition (0.25s). ([`5462702`](https://github.com/Delici0u-s/saber/commit/54627021), [`55119c5`](https://github.com/Delici0u-s/saber/commit/55119c51))
> - **Build script:** `scripts/dev.sh android|linux [build|install|run] [--debug]`. Machine-specific
>   paths go in `scripts/dev.local.env` (see the script's header). `android` and `linux install`
>   install *Saber (personalized)* next to the official Saber; `linux uninstall` removes it
>   (see *Installing this fork* below). ([`af0d6bd`](https://github.com/Delici0u-s/saber/commit/af0d6bdc), [`83378a2`](https://github.com/Delici0u-s/saber/commit/83378a22), [`d66613d`](https://github.com/Delici0u-s/saber/commit/d66613dc), [`e731873`](https://github.com/Delici0u-s/saber/commit/e7318730), [`5a852a2`](https://github.com/Delici0u-s/saber/commit/5a852a27))
>
> **Merged upstream pull requests**
> - [#1829](https://github.com/saber-notes/saber/pull/1829): move selections between pages ([`ef7b0a5`](https://github.com/Delici0u-s/saber/commit/ef7b0a58))
> - [#1823](https://github.com/saber-notes/saber/pull/1823): prevent adding PDFs as images ([`41e4682`](https://github.com/Delici0u-s/saber/commit/41e46828))
> - [#1718](https://github.com/saber-notes/saber/pull/1718): box selection tool (without the PR's
>   colour bar restyle), adapted to #1829 ([`a6d1984`](https://github.com/Delici0u-s/saber/commit/a6d19845))
> - [#1761](https://github.com/saber-notes/saber/pull/1761): area eraser ([`f393cdd`](https://github.com/Delici0u-s/saber/commit/f393cdde))
>
> **AI assistance:** the investigation, fixes and features in this fork were made with help from
> Claude (Anthropic). Code in this fork is for personal use and isn't submitted to Saber, whose
> contributing guidelines don't accept AI-generated code.
>
> **Installing this fork**
> - **Dependencies:** Flutter and the system packages are the same as upstream's; see
>   [Build Saber](https://github.com/saber-notes/saber/wiki/build) on the original repo's wiki.
>   `pubspec.yaml` names the minimum Flutter version.
> - **Get the code:** `git clone https://github.com/Delici0u-s/saber && cd saber`. If `flutter` isn't on
>   your `PATH`, put `FLUTTER_ROOT=/path/to/flutter` in `scripts/dev.local.env`.
> - **Linux:** `scripts/dev.sh linux install` builds a release and installs *Saber (personalized)* for
>   your user, next to any other Saber: app menu entry, `saber-personalized` command, its own settings
>   and its own notes folder `~/Documents/Saber (personalized)`. Rerun it to update;
>   `scripts/dev.sh linux uninstall` removes the app but keeps the notes and settings.
> - **Android:** `scripts/dev.sh android` builds, installs and launches *Saber (personalized)* on
>   the connected device, an app of its own next to the official Saber (app id
>   `com.adilhanney.saber.personalized`, its own notes and settings).
> - **Update notice:** checks this fork's `main`, not saber-notes/saber, so it only shows when the
>   fork has a newer version than the installed build. ([`d48ec32`](https://github.com/Delici0u-s/saber/commit/d48ec32a))

# <img src="https://github.com/saber-notes/saber/raw/main/assets/icon/icon.png" width="30" height="30" alt="Logo"> Saber

[<img src='https://github.com/saber-notes/saber/blob/main/assets_raw/badges/google-play-badge.svg'
    alt='Get it on Google Play'
    height=50>][google_play]
&nbsp;
[<img src="https://github.com/saber-notes/saber/blob/main/assets_raw/badges/f-droid-badge.svg"
    alt="Get it on F-Droid"
    height=50>][f-droid]
&nbsp;
[<img src="https://github.com/saber-notes/saber/blob/main/assets_raw/badges/app-store-badge.svg"
    alt="Download on the App Store"
    height=50>][app_store]
&nbsp;
[<img src="https://github.com/saber-notes/saber/blob/main/assets_raw/badges/windows-badge.png"
    alt="Download for Windows"
    height=50>][download_windows]
&nbsp;
[<img src="https://github.com/saber-notes/saber/blob/main/assets_raw/badges/flathub-badge.svg"
    alt="Download on Flathub"
    height=50>][flathub]
&nbsp;
[<img src="https://github.com/saber-notes/saber/blob/main/assets_raw/badges/appimage-logo.svg"
    alt="Get it as an AppImage"
    height=50>][download_appimage]

[English](https://github.com/saber-notes/saber/blob/main/README.md) |
[čeština](https://github.com/saber-notes/saber/blob/main/README-cs.md) |
[Deutsch](https://github.com/saber-notes/saber/blob/main/README-de.md) |
[中文 (简体中文, 中国)](https://github.com/saber-notes/saber/blob/main/README-zh-CN.md) |
[中文 (繁體, 台灣)](https://github.com/saber-notes/saber/blob/main/README-zh-TW.md) |
[العربية](https://github.com/saber-notes/saber/blob/main/README-ar.md) |
[Tiếng Việt](https://github.com/saber-notes/saber/blob/main/README-vi.md) |
[Bahasa Indonesia](https://github.com/saber-notes/saber/blob/main/README-id.md)

Saber is the notes app built for handwriting.

It's designed to be as simple and intuitive as possible, while still delivering unique features that you'll actually use. Additionally, Saber is available across all your devices, large and small, and syncs between them seamlessly.

Notably, it can invert your notes when you're in dark mode. This allows you to write with white ink on a black background, which is much easier on the eyes in low-light environments like when the teacher turns off the lights in class.
Images and PDFs are also inverted, so you can still use a digital printout or a textbook without the fuss.

Saber uses a dual-password system to protect your notes from anyone but you, even if they have complete control over the server. You can safely store your notes on the official Saber server, another server, or even host your own!

The app is completely open-source so that anyone can view the source code and see exactly what it's doing and how it handles your data. Many other note-taking apps are closed-source and proprietary, meaning that their inner workings are a mystery to the public.

As someone who studies maths, highlighting multi-line equations was always a hassle with other apps, where the highlighter would change color when it overlapped with itself. Another problem I had was that in some apps, the highlighter would render on top of the text, fading it out and making it hard to read.
Saber's highlighter has no such issues. It utilizes canvas compositing to render the highlighter in a way that is consistent with/better than traditional paper, where it handles overlaps and maintains color consistency.

Saber has everything you need to keep your notes organized. Create folders inside folders inside folders to your heart's content with no limit on the number of nested folders. And even though a note may be buried deep within a nested folder, you can still access it easily with your most recent notes always available on the home screen.

Discover a whole new way to capture and organize your thoughts with Saber. Whether you're a student, professional, or creative mind, Saber is your trusted companion for digital handwriting. Download now and let your ideas flow freely!

[![Latest release](https://img.shields.io/github/v/release/saber-notes/saber)](https://github.com/saber-notes/saber/releases/latest)
[![Flathub](https://img.shields.io/flathub/v/com.adilhanney.saber)](https://flathub.org/apps/details/com.adilhanney.saber)
[![F-Droid](https://img.shields.io/f-droid/v/com.adilhanney.saber)](https://f-droid.org/en/packages/com.adilhanney.saber/)
[![GitHub downloads](https://img.shields.io/github/downloads/saber-notes/saber/total?label=GitHub%20downloads)](https://github.com/saber-notes/saber/releases)
[![Flathub downloads](https://img.shields.io/flathub/downloads/com.adilhanney.saber?label=Flathub%20downloads)](https://flathub.org/apps/details/com.adilhanney.saber)
[![GitHub Sponsors](https://img.shields.io/github/sponsors/adil192)](https://github.com/sponsors/adil192)
[![License](https://img.shields.io/github/license/saber-notes/saber)](https://github.com/saber-notes/saber/blob/main/LICENSE.md)
[![Translation status](https://hosted.weblate.org/widget/saber-notes/saber/svg-badge.svg)](https://hosted.weblate.org/engage/saber-notes/)
[![Codecov](https://codecov.io/gh/saber-notes/saber/branch/main/graph/badge.svg?token=EGQSN0THW2)](https://codecov.io/gh/saber-notes/saber)

<details open>
<summary>Tap to show/hide screenshots</summary>

<div>
<img src="https://github.com/saber-notes/saber/raw/main/metadata/en-US/images/phoneScreenshots/1_home.png" width="180">
<img src="https://github.com/saber-notes/saber/raw/main/metadata/en-US/images/phoneScreenshots/2_editor.png" width="180">
<img src="https://github.com/saber-notes/saber/raw/main/metadata/en-US/images/phoneScreenshots/3_login.png" width="180">
<img src="https://github.com/saber-notes/saber/raw/main/metadata/en-US/images/phoneScreenshots/4_settings.png" width="180">
</div>
</details>

## Features

Please see [#1 Saber progress][progress].

## Install

Please see
[Install Saber](https://github.com/saber-notes/saber/wiki/install)
on the wiki.

## Build from source

Please see
[Build Saber](https://github.com/saber-notes/saber/wiki/build)
on the wiki.

## Links

- [Nextcloud server][nextcloud]
- [Privacy policy][privacy]
- [License][license]
- [Releases][releases]

## Translating

All translations are thanks to our community of contributors.

If you'd like to help out translating Saber, head to [Weblate](https://hosted.weblate.org/engage/saber-notes/)!

[![Translation status](https://hosted.weblate.org/widget/saber-notes/multi-auto.svg)](https://hosted.weblate.org/engage/saber-notes/)

Note: To avoid falling back to English, any gaps in the translations are filled
in by machine translation until a human can contribute.

## Supporting Saber

If you like Saber, please consider supporting it by:
- Spreading the word!
- Starring the project on GitHub
- Sponsoring me on [GitHub Sponsors](https://github.com/sponsors/adil192)
- Donating via [PayPal](https://paypal.me/adilhanney)
- Buying more storage on the Nextcloud server: see [Pricing](pricing.md)

## Development notes

Please see
[Maintainer notes](https://github.com/saber-notes/saber/wiki/Maintainer-notes)
on the wiki.


[f-droid]: https://f-droid.org/packages/com.adilhanney.saber/
[flathub]: https://flathub.org/apps/details/com.adilhanney.saber
[google_play]: https://play.google.com/store/apps/details?id=com.adilhanney.saber
[snap]: https://snapcraft.io/saber
[app_store]: https://apps.apple.com/us/app/saber/id1671523739
[download_windows]: https://github.com/saber-notes/saber/releases/download/v1.38.0/SaberInstaller_v1.38.0.exe
[download_appimage]: https://github.com/saber-notes/saber/releases/download/v1.38.0/Saber-1.38.0-x86_64.AppImage

[nextcloud]: https://nc.saber.adil.hanney.org/

[privacy]: https://github.com/saber-notes/saber/blob/main/privacy_policy.md
[license]: https://github.com/saber-notes/saber/blob/main/LICENSE.md

[releases]: https://github.com/saber-notes/saber/releases
[issues]: https://github.com/saber-notes/saber/issues
[progress]: https://github.com/saber-notes/saber/discussions/1

[f-droid-manifest]: https://gitlab.com/fdroid/fdroiddata/-/blob/master/metadata/com.adilhanney.saber.yml

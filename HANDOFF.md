# Handoff (2026-10-20 evening, paused here; continue in a new chat)

Where things stand, what's left, and how to set up a new machine. The feature plans (with every
decision you made) are in `FEATURE_PLANS.md`; read it together with this.

## 2026-11-08: upstream merge, blank PDFs, separate Android app

On branch `merge-upstream` (fast-forward `main` to it once tested on the devices):

- `e1fb63c` merges upstream v1.37.1. Kept the fork's editor/history/selection code (it already had
  #1829 and #1823), ported upstream's real fixes into it, moved the fork's files to
  `material_ui`/`cupertino_ui` like upstream. Upstream's type-safe history rewrite was skipped.
- `a99807b` fixes PDFs/images going blank: see `AssetCache.noteAssetNumbers` and
  `OrderedAssetCache.new`; `test/asset_numbers_test.dart`.
- `af0d6bd`: `scripts/dev.sh android` installs `com.adilhanney.saber.personalized`
  ("Saber (personalized)") next to the official app. The fork build that used the official id
  stays installed until you remove it (uninstalling deletes its local notes: sync first).
- `d48ec32`: the update check reads this fork (`UpdateManager.repository`). `version_test`'s
  changelog download fails until `main` with the new version is pushed.
- Fixed: a note missing from *Recent* after closing it, with the system's animations off
  (`OpenContainer` with a zero transition; `test/recent_after_editing_test.dart`). Side finding:
  `PreviewCard` loads its thumbnail in `initState` only and the grid isn't keyed by file, so after
  a reorder a card can show another note's thumbnail.
- Recovering a note whose assets were already overwritten: the asset files of an older copy
  (e.g. the Flathub Saber's `~/Documents/Saber`, or Nextcloud versions) can be put back, mapped by
  the numbers in each note's JSON (`a` per image/background).
- Gotcha: don't run `flutter test` while an APK builds; tests regenerate
  `GeneratedPluginRegistrant.java` with dev-only plugins and the build fails (`integration_test`).
  After plugin version bumps, stale Kotlin builds fail with unresolved references: delete
  `build/<plugin>`.

## State

All work is committed. Earlier features in `8a432da`; shapes in `2ee6acd` (editable shapes, tap to
select), `969c959` (corner taps, CAD-style box selection) and `5078bde` (placing shapes from
*Insert → Shapes*); README, this handoff and the plans in the `personal:` commit after it. You tested editable shapes, tap to select and box
selection on the tablet, and placing shapes ("works great").

- `main` of `Delici0u-s/saber` is the only branch. Saber gets `perfect_freehand` from the fork's
  `personal` branch via `dependency_overrides` in `pubspec.yaml`; `pubspec.lock` pins the commit.
- Untracked and not for committing: `test/failures/` (output of failing goldens),
  `INVESTIGATION_NOTES.md` (your notes).
- Checks at the end of the session: the full suite fails only the 20 golden tests that also fail
  on unmodified `main` outside Docker (see *Gotchas*), `flutter analyze` shows the usual 16 infos,
  `dart format` is clean.

## How we work (your preferences)

- **Plan features before building** (`FEATURE_PLANS.md`): how other apps do it, the design, options
  and questions; build only after your OK. Bug fixes and requested tweaks go straight to code.
- **Look before reporting:** UI changes were checked in test renders (see *Gotchas*), on phone and
  desktop sizes, and with tests through the real editor.
- Your global rules (`~/.claude/CLAUDE.md`): no hardcoding (sizes from content, one home per value,
  test at extremes), and ask before anything that can lose data (installs over other builds!).

## Built (2026-10-19 evening and 2026-10-20, `8a432da`)

| Feature | What it does | Main code |
|---|---|---|
| Ruler fixes | Corners: strokes go round outer corners, stop at inner ones; labels fit by their box; clipped to the canvas; 1° steps (15° catch within 0.75°); degrees/radians; Geodreieck after the mizi drawing (edge marks along their angle) | `components/canvas/ruler.dart` |
| Sync fix | Downloads wait for the write; a failed reload keeps the open note | `nextcloud/saber_syncer.dart`, `EditorState._reloadInPlace` |
| Search | Search button on *Recent* and *Browse*: notes by name/folder, with thumbnails | `components/home/search_notes_button.dart` |
| Line styles in shapes | Hold to shape keeps dashes/dots; preview in the style | `tools/pen.dart` (`toShape`), `_canvas_painter.dart` |
| Opacity | Slider per pen (fountain, ballpoint, pencil), saved as colour alpha | `toolbar/opacity_picker.dart` |
| Scribble to erase | Setting, off by default; pens and pencil only | `tools/scribble_erase.dart` |
| Lasso actions | Box with corner/side/rotate handles, thickness slider, one undo step each | `editor/selection_transform.dart`, `_SelectionChange` in `editor.dart` |
| Zoom window | Panel mirroring a box on the page; auto-advance; view follows | `components/canvas/zoom_window.dart` |
| Side by side | Second pane: note (writable, lockable, own undo) or PDF | `pages/editor/side_by_side.dart`, `EditorEmbedding` |
| Double-tap to erase | Setting: off / finger or mouse (default) / pen / all; takes back the taps' dots | `tools/double_tap_to_erase.dart`, `_onDoubleTap` |
| Tape | Highlighter-tab mode; tap to reveal/hide; not saved revealed; hold to shape | `tools/tape.dart`, `paintTape` |
| Toolbar | Groups *Insert* (image, text, PDF) and *Tools* (ruler, zoom window, laser): inline when they fit, else a button opening named rows; share in the app bar | `toolbar/toolbar.dart` |
| PDF pages | Choose pages when importing (thumbnails, all/none, ranges) | `pages/editor/pdf_page_chooser.dart` |

Also fixed on the way: selection handles, zoom-box handles and the eraser outline were sized by
zoom only (2.5× too small on phones); duplicated images weren't offset; the pen tab overflowed on
phones (tool options now scroll); the stroke being drawn, selections, the shape preview and
Ctrl+Z are tied to their own editor (needed for side by side).

## Built (2026-10-20 evening): shapes, FEATURE_PLANS.md section 13

| Feature | What it does | Main code |
|---|---|---|
| Editable shapes | A stroke can carry a shape (`PathShape`: corner/smooth anchors, closed or open, arrow heads; `EllipseShape`); its points are laid along it, so eraser, lasso, styles, tape, exports and old Saber versions just work. Recognised shapes (also auto-straightened lines) are shapes, and stay shapes when rotated/stretched | `components/canvas/stroke_shape.dart`, `Stroke.setShape`, `Pen.toShape`/`shapeStroke` |
| Reshaping | Select one shape: square handles on corners, filled circles on smooth points/ellipse axes, small circles mid-side (drag = bend). Snaps onto other shapes' anchors, the ruler, 15° from neighbours. Tap a corner: menu *Smooth/Corner*, *Delete point*. A handle only moves past `kTouchSlop`, so a tap is never a reshape | `data/editor/shape_handles.dart`, `_reshapeSelection`/`_tapAnchor` in `editor.dart` |
| Tap to select | With lasso/box: tap a stroke/image selects it, tap nothing unselects | `Select.selectAt`, `_tapSelect` |
| Box selection | Left→right: only what's completely inside (solid outline); right→left: everything touched (dashed) | `tools/select_box.dart` |
| Placing shapes | *Insert → Shapes*: a row of shapes drawn as themselves (line, arrow, double arrow, rectangle, ellipse, triangle, parallelogram, polygon, star, axes), corners for polygon/star, and the pen's size/style/opacity; drag from corner to corner, Shift keeps proportions. Uses the last pen (`Pen.currentPen`); adding a shape = one `ShapeSample` entry | `tools/shape_placer.dart`, `toolbar/shapes_bar.dart` |

Saved format: `shape: 'path'` (`sa` anchors, `ss` smooth indices, `sc` closed, `sh` head bits) or
`'ellipse'` (`se`), plus the points (`p`) that old versions draw.

## What's next

1. **Shapes, the rest of section 13:**
   - **E, Fill tool** (S): a bucket next to the pens; tap a closed shape to fill it with the colour
     bar's colour (later the eyedropper; later any area closed by strokes). Decided, not built.
   - **B, better recognising** (M, needs tuning on the tablet): corner finding for any polygon,
     ellipse fit, arrows, tidying (squares, regular polygons, angles); keep the pen down to adjust
     the recognised shape. Hold to shape on all pens gets these too (decided).
   - **Connectors** (wanted, later): shapes sharing a point; needs lasting stroke ids first (see
     13a).
   - Idea from the tap confusion: line ends could get an *Arrow head* toggle in the corner menu
     (lines and ellipses have no menu now, as nothing in it applies).
   - **Move the shape pen into the Shapes row** (your request, later): the shape pen (draw roughly,
     recognised as you draw) becomes an "auto-detect" option among the shapes, instead of a pen
     in the pen tab.
   - **Axes with markers and more** (your request, later): tick marks and labels on the axes,
     other axis types (e.g. both directions through the origin, 3D axes), and similar maths
     features. Plan first.
2. **Section 16 of the plans (2026-11-15, 2026-12-06):** the Recent bug on Linux (16a, bug: straight to
   code), undo not bringing back a deleted picture (16k, bug), selection handles outside the page
   (16m, bug), zooming out further than a landscape page (16n), moving pictures to another page
   (16l), scribble to erase rarely working (16j: collect real scribbles, loosen recognition and
   what it erases), then changing selected strokes from the pen tab, colour/tool options not lingering,
   a pen outline preview, exact/offset/scaled page patterns with side padding, log paper,
   finer ruler marks when zoomed, and repeating/dividing parts (needs thinking through).
3. **Smaller requests** (section 14 of the plans, your list from 2026-10-21; plan each first):
   performance on really long notes with a lot on them; ~~a move handle for small selections~~
   (built `cc86af5`); a dot gap setting for dotted lines; a ruler
   transparency slider; locking the ruler to a place in the note; a faster hold to shape option;
   a custom screen density input with a help popup to measure it with a real ruler.
4. **Customise toolbar** (section 10a): plan once there are more tools.
5. **Research more tools** (section 11): filling and colour, measuring and constructing, editing
   ink (shapes are done).

Known limitations, accepted for now:
- The zoom window doesn't show typed text (each page's text editor can only be shown once), and the
  ruler doesn't act on strokes written in it.
- The phone toolbar needs two rows (12 always-visible buttons don't fit one).
- Labels under the ruler's ring or across the protractor's marks are left out.

### Housekeeping

- Saber has only `main` now (the README says the fork is personal and unmaintained).

### Gotchas

- **The 20 golden tests that always fail outside Docker:** glassy container, home themes for iOS
  and macOS, the login pages, `v9_low_point_count.sbn` and 7 of the screenshot goldens. To tell new
  failures from these, run the same tests on `HEAD` in a worktree (`git worktree add <dir> HEAD`)
  and compare. Home-theme goldens compare with a tolerance, so small changes (an icon) may only
  fail the dark ones.
- **Looking at UI in tests:** a scratch test under `test/_scratch_render/` (delete it afterwards)
  that pumps the editor in `ScreenshotApp`, calls `tester.loadAssets()`, and writes
  `matchesGoldenFile('<absolute path>.png')` with `--update-goldens`; for widgets outside the editor,
  load the font with `FontLoader('AtkinsonHyperlegibleNext')` (and the icon fonts by family name).
- **Stylus in tests turns finger drawing off** (`autoDisableFingerDrawingWhenStylusDetected`), so
  later finger drags pan instead of drawing: set `stows.editorFingerDrawing.value = true` again.
  Quick taps in tests can also make a double tap (double-tap to erase switches to the eraser):
  wait `kDoubleTapTimeout` between them.
- **Pages repaint, they don't rebuild, while drawing:** a tool must change `Pen.currentStroke` in
  place (e.g. `setShape`), not replace it, or the canvas keeps drawing the old one.
- **Editor tests:** use `testGoldens` with `ScreenshotApp` (the device frame scales the editor, so
  map page points with `page.renderBox!.localToGlobal`), `pumpAndSettle()` once before drawing
  (the new note loads first), and draw with small moves and a pump between them. Double-tap tests
  need explicit pointer time stamps (`gesture.down(…, timeStamp:)`).
- After editing `lib/i18n/en.i18n.yaml`: `dart run slang`. New imports out of order:
  `dart fix --apply --code=directives_ordering <file>`.

- `flutter test`/`flutter analyze` in the library add a `build/**` exclude to
  `analysis_options.yaml`: undo with `git checkout analysis_options.yaml` before committing.
- `flutter test --update-goldens` rewrites **every** golden in the file, even passing ones.
  Restore the unchanged ones with `git checkout` and commit only the ones that really changed.
- `dart format --set-exit-if-changed` also rewrites files; use `--output=none` to only check.
- **Linux build on this PC** needed: `sudo dnf install webkit2gtk4.1-devel libsoup3-devel
  libsecret-devel jsoncpp-devel libunwind-devel` (done). If a build failed while configuring,
  CMake caches `/usr/local` as the install prefix and the next build fails with "Permission
  denied" copying to `/usr/local/saber`: `rm build/linux/x64/release/CMakeCache.txt` and rebuild
  (never use `sudo`). The "install" is only Flutter copying the app into `build/…/bundle`.
- **Personalized Linux install** (`scripts/dev.sh linux install`): app id
  `com.adilhanney.saber.personalized` (set via `SABER_APPLICATION_ID` in `linux/CMakeLists.txt`),
  files in `~/.local/lib/<id>`, launcher `~/.local/bin/saber-personalized`, desktop entry and icon
  under `~/.local/share`. Notes go to `~/Documents/Saber (personalized)` (dart-define
  `LOCAL_DIRECTORY_NAME`), settings to `~/.local/share/<id>`; the Flathub Saber keeps
  `~/Documents/Saber`. Both sync to the same Nextcloud `Saber` folder if you log in to both.
  Update check is off. `INSTALL_LABEL` in `dev.local.env` renames all of it (also on Android).
- **Android builds on the laptop** (set up 2026-10-19, no Android Studio): Google's command-line
  tools in `~/Android/Sdk/cmdline-tools/latest`, NDK via `sdkmanager "ndk;28.2.13676358"`,
  licenses via `flutter doctor --android-licenses`, and `JAVA_HOME=/usr/lib/jvm/java-21-openjdk`
  in `scripts/dev.local.env` (fine: that `bin` has no `rustc`). If cargo reports `can't find
  crate for core`, Gradle got `/usr/bin` first on PATH: check `JAVA_HOME` reaches Flutter, then
  `cd android && ./gradlew --stop` so the daemon restarts with the right PATH.
- The release app on the tablet isn't debuggable, so `run-as` (note decoding below) needs a
  `--debug` build.

## New machine setup

> [!WARNING]
> Installing a differently-signed build (e.g. over the Play Store Saber) makes Flutter
> **uninstall the old app and wipe its notes**. Use `scripts/dev.sh` (`adb install -r`), which
> refuses instead. Sync to Nextcloud first anyway.

**Install:**
- **Flutter 3.47.7** (stable, includes Dart 3.13.5). `pubspec.yaml` needs ≥ 3.47.0.
- **Android SDK:** compileSdk 37, NDK `28.2.13676358`, platform-tools (`adb`). Android Studio
  installs these. Studio needs the **Flutter** plugin and the Flutter SDK path set.
- **JDK 21, not one under `/usr`.** Gradle downloads one to `~/.gradle/jdks/`.
  `scripts/dev.sh` picks it automatically. With the system JDK, Flutter puts `/usr/bin` first and
  a distro `rustc` breaks the build (`can't find crate for core`).
- **rustup** (not the distro's `rust`/`cargo` packages, or keep them but use the JDK above).
  Toolchain `1.97.1` with Android targets, needed by `irondash_engine_context`. It installs itself
  on the first build, or ahead of time:

  ```sh
  rustup toolchain install 1.97.1
  rustup target add --toolchain 1.97.1 aarch64-linux-android armv7-linux-androideabi x86_64-linux-android i686-linux-android
  ```

- **Linux desktop build** (Fedora names; Debian/Ubuntu equivalents in `.github/shared_workflows/install_apt_dependencies`):

  ```sh
  sudo dnf install clang cmake ninja-build pkgconf-pkg-config gtk3-devel \
    webkit2gtk4.1-devel libsoup3-devel libsecret-devel jsoncpp-devel libunwind-devel
  ```

- **`gh`** (GitHub CLI), logged in: `gh auth login`.

**Get the code:**

```sh
gh repo clone Delici0u-s/saber && cd saber
git remote add upstream https://github.com/saber-notes/saber.git
printf 'FLUTTER_ROOT=%s\n' "/path/to/flutter" > scripts/dev.local.env   # only if flutter isn't on PATH
flutter pub get
cd .. && gh repo clone Delici0u-s/perfect-freehand-dart   # only needed to work on the library
```

## Everyday commands

| What | Command |
|---|---|
| Build + install + launch on tablet (release, keeps data) | `scripts/dev.sh android` |
| Only build / only install | `scripts/dev.sh android build` / `install` |
| Debug build (slow; for logs) | `scripts/dev.sh android --debug` |
| Linux desktop (dev build from `build/`) | `scripts/dev.sh linux` |
| Install / update "Saber (personalized)" for daily use (next to the Flathub Saber) | `scripts/dev.sh linux install` (`uninstall` removes it, keeps notes) |
| Tests | `flutter test` (20 golden tests also fail on unmodified `main` outside Docker, as of 2026-10-19; `./test.sh` runs them in Docker) |
| Analyzer | `flutter analyze` (16 info-level lints are expected) |
| After editing `lib/i18n/en.i18n.yaml` | `dart run slang` |
| Library tests | `flutter test`, and `dart fix --compare-to-golden` inside `test_fixes/` (that's what CI runs) |
| App logs from the tablet | `adb logcat \| grep flutter` |

Notes:
- **Saber upstream doesn't accept AI-generated code** (`.github/CONTRIBUTING.md`), so fork work
  stays personal. `perfect-freehand-dart` has no written rule; PR #27 discloses the AI help.
- Release builds take 3–4 minutes (most of it Gradle). Iterate with tests, install at the end.
- Tablet: Lenovo Tab M11 (TB330FU), Android 15, adb id `HVA6JH1W`.

## Decode a note's strokes (`.sbn2`)

```sh
adb exec-out run-as com.adilhanney.saber cat "app_flutter/Saber/<note>.sbn2" > note.sbn2
python3 -I dump_sbn2.py note.sbn2   # prints each stroke's points as (x, y, pressure)
```

<details><summary><code>dump_sbn2.py</code></summary>

```python
"""Minimal BSON reader: lists strokes in a Saber .sbn2 file."""
import struct
import sys


def read_cstring(b, i):
    end = b.index(b"\x00", i)
    return b[i:end].decode(), end + 1


def read_doc(b, i):
    size = struct.unpack_from("<i", b, i)[0]
    end = i + size - 1
    i += 4
    out = {}
    while i < end:
        t = b[i]
        i += 1
        key, i = read_cstring(b, i)
        if t == 0x01:
            out[key] = struct.unpack_from("<d", b, i)[0]; i += 8
        elif t == 0x02:
            n = struct.unpack_from("<i", b, i)[0]
            out[key] = b[i + 4:i + 4 + n - 1].decode(); i += 4 + n
        elif t in (0x03, 0x04):
            d, i = read_doc(b, i)
            out[key] = list(d.values()) if t == 0x04 else d
        elif t == 0x05:
            n = struct.unpack_from("<i", b, i)[0]
            out[key] = b[i + 5:i + 5 + n]; i += 5 + n
        elif t == 0x08:
            out[key] = bool(b[i]); i += 1
        elif t == 0x0A:
            out[key] = None
        elif t == 0x10:
            out[key] = struct.unpack_from("<i", b, i)[0]; i += 4
        elif t == 0x12:
            out[key] = struct.unpack_from("<q", b, i)[0]; i += 8
        else:
            raise ValueError(f"unsupported BSON type {t:#x} at key {key}")
    return out, end + 1


doc, _ = read_doc(open(sys.argv[1], "rb").read(), 0)
for pi, page in enumerate(doc.get("z", [])):
    for si, s in enumerate(page.get("s", [])):
        pts = [struct.unpack("<" + "f" * (len(p) // 4), p) for p in s["p"]]
        print(f"page {pi} stroke {si} ({s.get('ty')}): {len(pts)} pts")
        for p in pts:
            print("   ", tuple(round(v, 3) for v in p))
```

</details>

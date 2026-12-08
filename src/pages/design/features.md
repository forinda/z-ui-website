---
title: "Features"
description: "Where z-ui stands: what zui has built, what is still missing before it can carry a general desktop app, and the milestones, area by area."
group: "Decisions and plan"
order: 3
---

# Features

What zui has today, and what it still needs before it can carry any desktop app, not only swala. Updated as work
lands; the [roadmap](/design/roadmap) says how the work is planned and the
[milestones](https://github.com/forinda/z-ui/milestones) have the live state.

## Where we are

::: warning Pre-1.0
zui is released (v0.3.0, the latest) and usable for apps on Linux (Wayland). The API can still change between 0.x releases; the
[changelog](https://github.com/forinda/z-ui/blob/main/CHANGELOG.md) says what changed and what to write instead.
:::

- **What works today:** Linux on Wayland only. swala, the editor, opens a file (even a huge one), scrolls it, edits
  it (selections, undo and redo, copy and paste, input methods) and saves it. JSON, Zig and Markdown files are syntax highlighted.
- **Widgets:** labels, buttons, checkboxes, switches, radios, sliders, progress bars, a text field, a text area, popups, split
  panes, tabs, panels, a status bar, virtualized lists and trees, a command palette, menus (context menus,
  dropdowns, a menu bar), modal dialogs and tooltips.
- **Media:** PNG, JPEG and GIF (animated) images, SVG and PDF, all decoded by zui, drawn as images and vector paths.
- **Not yet:** Windows, macOS, and everything in the gap list below.

| Milestone | Closed | Open |
|---|---|---|
| M1 to M5 (swala's slices while it lived here) | 115 | 0 |
| [zui v0.1.0](https://github.com/forinda/z-ui/milestone/7): usable on Linux | 6 | 0 |
| [zui v0.2.0](https://github.com/forinda/z-ui/milestone/9): what swala v0.1.0 needs | 3 | 0 |
| [zui v0.4.0](https://github.com/forinda/z-ui/milestone/10): complete on Linux | 2 | 68 |
| [zui v1.0](https://github.com/forinda/z-ui/milestone/8): ships on Linux, Windows and macOS, stable | 9 | 30 |
| [swala v0.1.0](https://github.com/forinda/swala/milestone/1) | 4 | 11 |

Counts of stories, as of December 2026. swala lives in its own repository,
[forinda/swala](https://github.com/forinda/swala); its features are in [their own table](#swala) at the end.

**Released:** [zui v0.1.0](https://github.com/forinda/z-ui/releases/tag/v0.1.0), usable for Linux apps, as a Zig
package, then [v0.2.0](https://github.com/forinda/z-ui/releases/tag/v0.2.0) (the app id, the notices apps ship;
[what's in each](https://github.com/forinda/z-ui/blob/main/CHANGELOG.md)). **What's next:** zui v0.4.0, a heavy
release that makes zui complete on Linux; then zui v1.0, which stabilizes it and ships apps on Windows and macOS too.
The [roadmap](/design/roadmap) lists the epics.

## Needed for general apps

What blocks an app that isn't swala, roughly in the order it would hit you:

- **Widgets.** The basics are built: labels to text fields and areas, popups, split panes, tabs, lists and trees,
  tables, a number field and toasts (see [Widgets](/how-it-works/widgets)).
- **Windows and macOS.** Linux on Wayland is the only platform (zui v1.0). No X11 (XWayland runs zui apps), no Web.
- **Multiple windows and popups that leave the window.** One window per app ([E24](https://github.com/forinda/z-ui/issues/391), zui v0.4.0).
- **Tray icons.** Through D-Bus ([E23](https://github.com/forinda/z-ui/issues/383), zui v0.4.0). File dialogs are built but not modal to the window yet.
- **Text layout.** No complex-script shaping (Arabic joining, Indic reordering, mark positioning), colour emoji or
  variable fonts ([E25](https://github.com/forinda/z-ui/issues/400): Arabic and marks in zui v0.4.0, Indic in zui v1.0).
- **Motion, icons, styles.** Animated values, but no transitions on popups and menus yet; no icon set, one theme for the whole window
  ([E26](https://github.com/forinda/z-ui/issues/410), [E27](https://github.com/forinda/z-ui/issues/415), zui v0.4.0).
- **Dragging out to other apps**, and clipboard formats beyond text ([E30](https://github.com/forinda/z-ui/issues/435), zui v0.4.0).
- **Accessibility.** Screen readers read the semantic tree and hear its changes on Linux
  ([AT-SPI](/how-it-works/screen-readers)); pressing buttons and reading text by character from them come next (zui
  v0.4.0), Windows and macOS in zui v1.0 (UI Automation, NSAccessibility).
- **Packaging.** No installers or app bundles ([E14](https://github.com/forinda/z-ui/issues/87), zui v1.0).
- **A stable API.** Pre-1.0: v0.1.0 is reviewed, and later 0.x releases may still break it (the changelog
  says how); stable from v1.0. The reference is built
  (`zig build docs`, [forinda.github.io/z-ui](https://forinda.github.io/z-ui/)).

## Status key

| Status | Means |
|---|---|
| <span class="status done">Done</span> | On `main` and usable. |
| <span class="status partial">Partial</span> | On `main`, with a known gap (the note says which). |
| <span class="status planned">Planned</span> | Has a story in a milestone, not built yet. |
| <span class="status not-planned">Not planned yet</span> | No story yet, or a later epic that isn't scheduled. |

## Platform

| Feature | Status | Notes | Links |
|---|---|---|---|
| Linux (Wayland) | <span class="status done">Done</span> | Window, resize, close, title, frame callbacks, idle at 0% CPU, HiDPI (fractional scale). Wire protocol written from scratch, no libwayland. Distinct errors when the window can't open (no display, no compositor, a missing global). | [#6](https://github.com/forinda/z-ui/issues/6) · [#399](https://github.com/forinda/z-ui/issues/399) · [Wayland](/how-it-works/wayland) |
| Linux (X11) | <span class="status not-planned">Not planned yet</span> | No epic: Wayland only; X11 desktops run zui apps through XWayland. |  |
| Windows | <span class="status planned">Planned</span> | Win32 window and message loop, input, DPI, clipboard, IME, fonts. Nothing built yet. | [#69](https://github.com/forinda/z-ui/issues/69) · zui v1.0 |
| macOS | <span class="status planned">Planned</span> | Cocoa through the Objective-C runtime, Retina, IME, menu bar, app bundle. Nothing built yet. | [#74](https://github.com/forinda/z-ui/issues/74) · zui v1.0 |
| Web (WebAssembly) | <span class="status not-planned">Not planned yet</span> | A later epic, not scheduled. | [#86](https://github.com/forinda/z-ui/issues/86) |
| D-Bus client | <span class="status done">Done</span> | From the spec, no libdbus: the wire format checked against hostile input, the session bus, SASL EXTERNAL, calls and replies, signals, exported objects, fd passing, nonblocking output. The base for screen readers and portals. | [#329](https://github.com/forinda/z-ui/issues/329) · [D-Bus](/how-it-works/dbus) |
| Headless (no screen) | <span class="status done">Done</span> | Frames drawn into memory, injected input, a clock stepped by tests. | [headless/Window.zig](https://github.com/forinda/z-ui/blob/main/src/ui/platform/headless/Window.zig) |
| Window decorations | <span class="status done">Done</span> | The desktop's title bar when it offers one (xdg-decoration), zui's otherwise: minimize, maximize, close, drag to move, double-click to maximize, the window menu, resize borders. Apps can draw their own title bar. | [#17](https://github.com/forinda/z-ui/issues/17) |
| Refusing a close | <span class="status done">Done</span> | `ui.confirm_close`: a close from the desktop or zui's close button arrives as `f.close_requested` and the window stays until the app calls `f.closeWindow()` ("save changes?"); off, a close ends the loop as before. `f.closeWindow()` also quits from the app's own menu. No forced close if the app never answers. | [#393](https://github.com/forinda/z-ui/issues/393) · [Widgets](/how-it-works/widgets) |
| Window size and state | <span class="status done">Done</span> | `window.setLimits(.{ .min_width, .min_height, .max_width, .max_height })` (logical pixels, 0 for none; made valid first): the compositor keeps resizes within them and zui's resize borders leave out fixed sides. `f.window_request = .fullscreen` / `.unfullscreen` (and `.maximize` / `.unmaximize`). `window.setSize(w, h)` before the first frame: an initial size where the compositor leaves it to the app. `zui.WindowState` saves the size the window comes back to (not the maximized one) and maximized in `zui.Settings`, and applies it at the next launch; bad saved values are ignored or cut. No position: Wayland doesn't let a client place its window. | [#394](https://github.com/forinda/z-ui/issues/394) · [Window size and state](/guide/settings#window-size-and-state) |

## Rendering

| Feature | Status | Notes | Links |
|---|---|---|---|
| Software renderer | <span class="status done">Done</span> | Premultiplied ARGB, blending in linear light, coverage rasterizer, clip stack. | [#18](https://github.com/forinda/z-ui/issues/18) · [Renderer](/how-it-works/renderer) |
| Shapes | <span class="status done">Done</span> | Rects and borders with per-corner radii, lines, anti-aliased. | [DrawList.zig](https://github.com/forinda/z-ui/blob/main/src/ui/render/DrawList.zig) |
| Vector paths | <span class="status done">Done</span> | Lines, quadratic and cubic curves, SVG arcs; filled non-zero or even-odd, or stroked (joins, caps, miter limit, dashes); solid, linear or radial gradients (pad, reflect, repeat); any affine transform. Curves flattened finer as they're scaled up; a path too big to draw is skipped with a warning. `zui.path`, the draw list's `path` command. | [#237](https://github.com/forinda/z-ui/issues/237) · [Renderer](/how-it-works/renderer) |
| Shadows | <span class="status done">Done</span> | Box shadows, blur approximated per pixel. | [#23](https://github.com/forinda/z-ui/issues/23) |
| Images | <span class="status done">Done</span> | Scaled into a rect, filtered in linear light; shrunk past 2×, every covered pixel averaged (no mip chain yet: big images drawn small cost their size per redraw, [#463](https://github.com/forinda/z-ui/issues/463)). Decoded by zui: PNG, JPEG, GIF below. | [#24](https://github.com/forinda/z-ui/issues/24) · [#164](https://github.com/forinda/z-ui/issues/164) |
| Damage (redraw only what changed) | <span class="status done">Done</span> | Up to four rectangles: far-apart changes (a caret and a status bar) redraw two small areas. Commands are lined up from both ends: one typed in damages only itself. | [#25](https://github.com/forinda/z-ui/issues/25) · [#163](https://github.com/forinda/z-ui/issues/163) |
| Inflate (DEFLATE, zlib) | <span class="status done">Done</span> | From scratch, for PNG and PDF: every block type, the zlib checks, output capped by the caller (a decompression bomb is an error), malformed streams an error, mutation-tested. `zui.media.inflate`. | [#233](https://github.com/forinda/z-ui/issues/233) |
| PNG decoder | <span class="status done">Done</span> | Every color type and bit depth, palettes and transparency, interlacing, gamma to sRGB; size capped before memory is taken; malformed files an error. `zui.media.png`. No APNG frames; ICC profiles not applied. | [#234](https://github.com/forinda/z-ui/issues/234) |
| JPEG decoder | <span class="status done">Done</span> | Baseline and progressive, any chroma subsampling, restart markers; the same integer IDCT and color conversion as libjpeg, so pixels match other viewers; turned as the photo's Exif orientation says. Size and scan count capped; malformed files an error, cut-short files decode as far as they go; mutation-tested. `zui.media.jpeg`. Arithmetic coding, 12-bit, lossless and CMYK files are not read. | [#235](https://github.com/forinda/z-ui/issues/235) |
| GIF decoder and animation | <span class="status done">Done</span> | Still and animated GIFs: palettes, transparency, interlacing, each frame drawn over the last (disposal: left, cleared or put back), delays and loop counts as browsers show them. `zui.media.gif` gives whole frames (`zui.media.Animation`); `widgets.animation` plays one, waking the window only when the next frame is due. Canvas and frames together capped; malformed files an error, cut-short ones keep their frames; mutation-tested. | [#236](https://github.com/forinda/z-ui/issues/236) |
| SVG | <span class="status done">Done</span> | Static SVG drawn as vector paths, sharp at any size: path data, basic shapes, groups, `use` and symbols, transforms, the viewBox and preserveAspectRatio, fill and stroke (caps, joins, dashes, fill rules), opacity, linear and radial gradients, clip paths, CSS colors, `style` attributes and `<style>` sheets with simple selectors. `zui.media.svg.parse` reads a document; `Document.draw` adds it to a frame in any rectangle. Text, images, masks, filters, patterns and markers are not drawn yet. Malformed files an error; `use` loops cut and drawn elements capped; mutation-tested, checked by hand against librsvg. | [#238](https://github.com/forinda/z-ui/issues/238) |
| PDF reader | <span class="status done">Done</span> | Opens PDF files and draws their pages as vector paths, sharp at any zoom: cross-reference tables and streams, object streams, incremental updates, damaged files rebuilt by scanning; stream filters (Flate, LZW, ASCII85, ASCIIHex, RunLength, predictors); paths, clips, line styles, colors (device, ICC by component count, Lab, indexed, separations through their functions), axial and radial shadings, images (JPEG, masks, soft masks), forms and transparency groups; text in embedded TrueType, CFF and Type 3 fonts, composite fonts with CMaps, the bundled fonts standing in for those not embedded. `zui.media.pdf.Document.open` reads a document; `page` runs a page, `Page.draw` adds it to a frame in any rectangle, `Page.text` gives its text in reading order. Encrypted files, annotations, blend modes, soft-mask groups and tiling patterns are not drawn yet. Every limit capped (objects, streams, images, depth, operators); malformed files an error or as much as can be read; checked against poppler on real files. | [#239](https://github.com/forinda/z-ui/issues/239) |
| More media | <span class="status not-planned">Not planned yet</span> | ICC color profiles, WebP/BMP/ICO, SVG text, masks and filters, PDF Type 1 fonts, encryption and annotations: a later epic. | [E33](https://github.com/forinda/z-ui/issues/447) |
| Faster software rendering | <span class="status planned">Planned</span> | SIMD blending and rows across threads, fractional clips, zui's own benchmarks in CI. | [#461](https://github.com/forinda/z-ui/issues/461) · [#462](https://github.com/forinda/z-ui/issues/462) · [#464](https://github.com/forinda/z-ui/issues/464) · zui v0.4.0 |
| GPU renderer | <span class="status not-planned">Not planned yet</span> | A later epic (Vulkan, Metal, D3D) behind the same draw list; a design spike first. | [#84](https://github.com/forinda/z-ui/issues/84) · [#472](https://github.com/forinda/z-ui/issues/472) |

## Fonts and text

| Feature | Status | Notes | Links |
|---|---|---|---|
| TrueType fonts (glyf) | <span class="status done">Done</span> | Table directory, `.ttc` collections, cmap 4/12, simple and composite outlines, parsed defensively. | [#27](https://github.com/forinda/z-ui/issues/27) · [Font engine](/how-it-works/font-engine) |
| OpenType CFF/CFF2 fonts | <span class="status done">Done</span> | Type 2 charstrings (subroutines, hints skipped, flex), CID-keyed fonts, CFF2 at its default instance; cubics split into quadratics. Checked on real `.otf` fonts, Noto Sans CJK included. | [#34](https://github.com/forinda/z-ui/issues/34) · [#268](https://github.com/forinda/z-ui/pull/268) · [Font engine](/how-it-works/font-engine) |
| Glyph rasterizing and cache | <span class="status done">Done</span> | Quarter-pixel x positions, cache with a budget. | [GlyphCache.zig](https://github.com/forinda/z-ui/blob/main/src/ui/font/GlyphCache.zig) |
| Text contrast and gamma | <span class="status done">Done</span> | Glyph coverage through a table per text luminance (8), after Skia's preblend tables, with DirectWrite's defaults (contrast 1, gamma 1.8): dark text on light weighs as much as light on dark (Inter at 11–14 px: 0.60–0.65 of the ink before, 0.97–0.98 after). Glyphs only; tuned or turned off with `ui.glyphs.contrast` (`zui.TextContrast`). | [#409](https://github.com/forinda/z-ui/issues/409) · [#483](https://github.com/forinda/z-ui/pull/483) · [Renderer](/how-it-works/renderer#text-contrast-and-gamma) |
| Light autohinting | <span class="status done">Done</span> | Up to 20 px (`ui.glyphs.hint_max_px`; 0 is off), the x-height snapped to the pixel grid, from OS/2 `sxHeight` or measured from 'x'; vertical only, advances unchanged. No blue zones or stem snapping: caps stretch with the x-height (up to about 7% at 12 px). | [#409](https://github.com/forinda/z-ui/issues/409) · [#484](https://github.com/forinda/z-ui/pull/484) · [Font engine](/how-it-works/font-engine#light-autohinting) |
| System fonts and fallback | <span class="status partial">Partial</span> | Linux (XDG dirs) only; per-code-point fallback list. The catalog is cached in the app's cache directory and checked with a `stat` per directory and font file, so a start scans only when fonts changed (`discovery.scanCached`); font files are mapped, so a face's tables are read when first used. Windows and macOS discovery come with their platforms. | [#35](https://github.com/forinda/z-ui/issues/35) · [#73](https://github.com/forinda/z-ui/issues/73) · [#79](https://github.com/forinda/z-ui/issues/79) · [#398](https://github.com/forinda/z-ui/issues/398) |
| Bundled fonts | <span class="status done">Done</span> | JetBrains Mono (Regular, Bold, Italic) and Inter Regular, OFL 1.1. An app carries only the faces it uses. | [#36](https://github.com/forinda/z-ui/issues/36) · [#408](https://github.com/forinda/z-ui/issues/408) |
| Kerning | <span class="status done">Done</span> | GPOS pair adjustment (glyph pairs and classes, through extensions), else the `kern` table; matches HarfBuzz on the fonts tested. Not across fallback fonts or in fixed-pitch ones. | [#32](https://github.com/forinda/z-ui/issues/32) · M3 |
| Ligatures | <span class="status done">Done</span> | GSUB lookups 1, 2, 4, 5, 6, 7, 8 with the default features; code ligatures in JetBrains Mono, FiraCode, Iosevka… Matches HarfBuzz glyph for glyph on 36 fonts. Off per face. | [#33](https://github.com/forinda/z-ui/issues/33) · [#269](https://github.com/forinda/z-ui/pull/269) · [Font engine](/how-it-works/font-engine) |
| UTF-8 and grapheme clusters | <span class="status done">Done</span> | UAX #29, Unicode 17, checked against the Unicode test file. | [#38](https://github.com/forinda/z-ui/issues/38) · [Text and frames](/how-it-works/text-and-frames) |
| Measuring, shaped runs, hit testing | <span class="status done">Done</span> | Text width, glyph runs with a cache, caret and selection by grapheme. | [#39](https://github.com/forinda/z-ui/issues/39) · [#41](https://github.com/forinda/z-ui/issues/41) · [#42](https://github.com/forinda/z-ui/issues/42) |
| Line breaking and wrapping | <span class="status done">Done</span> | UAX #14, all default rules, Unicode 17, checked against the Unicode test file; greedy wrapping to a width with hanging spaces and emergency breaks. No dictionary breaking for Thai, Lao, Khmer, Myanmar. | [#40](https://github.com/forinda/z-ui/issues/40) · [#270](https://github.com/forinda/z-ui/pull/270) · [Text and frames](/how-it-works/text-and-frames) |
| Bidirectional text | <span class="status done">Done</span> | UAX #9, Unicode 17, checked against the Unicode test file; runs in visual order with mirrored brackets; carets with two places at a direction change, selections as several spans; swala lays such lines out whole for carets, selections and clicks, up to 4096 bytes; longer ones still go by column ([#272](https://github.com/forinda/z-ui/issues/272)). | [#167](https://github.com/forinda/z-ui/issues/167) · [#273](https://github.com/forinda/z-ui/pull/273) · [Text and frames](/how-it-works/text-and-frames) |
| Every script: script runs, mark positioning, Arabic, Indic | <span class="status planned">Planned</span> | Text split by script (UAX #24), GPOS marks and cursive attachment, the Arabic shaper in zui v0.4.0; Indic and the Universal Shaping Engine in zui v1.0. | [E25](https://github.com/forinda/z-ui/issues/400) · [#401](https://github.com/forinda/z-ui/issues/401) · [#402](https://github.com/forinda/z-ui/issues/402) · [#403](https://github.com/forinda/z-ui/issues/403) · [#404](https://github.com/forinda/z-ui/issues/404) |
| Bold and italic | <span class="status done">Done</span> | Styled spans in a shaped run (`Frame.textRunStyled`) draw in the family's bold, italic or bold italic face (`Face.styles`); a style the family lacks is made up, as FreeType does: bold widened by an em/24, italic slanted 12°, bold italic from the italic made bold. Made-up bold keeps the advance, so code stays on its grid. No weights between regular and bold; system families' bold and italic faces aren't looked up yet. | [#408](https://github.com/forinda/z-ui/issues/408) · [Font engine](/how-it-works/font-engine#bold-and-italic) |
| Colour emoji, variable fonts | <span class="status planned">Planned</span> | CBDT and COLRv0 emoji in zui v0.4.0; COLRv1 and variable font instances in zui v1.0. | [#405](https://github.com/forinda/z-ui/issues/405) · [#406](https://github.com/forinda/z-ui/issues/406) · [#407](https://github.com/forinda/z-ui/issues/407) |
| Languages and locales | <span class="status not-planned">Not planned yet</span> | Mirrored layouts for right-to-left languages, translation catalogs with plurals, number and date formats: a later epic. | [E31](https://github.com/forinda/z-ui/issues/439) |
| Unicode general categories | <span class="status done">Done</span> | General_Category of every code point (Unicode 17); swala's regex `\p{..}`, `\d`, `\w` are built on it. | [#242](https://github.com/forinda/z-ui/issues/242) · [Regex](/how-it-works/regex) |

## Input

| Feature | Status | Notes | Links |
|---|---|---|---|
| Pointer and scroll | <span class="status done">Done</span> | Motion, buttons, precise and wheel scroll, gathered per pointer frame. | [#11](https://github.com/forinda/z-ui/issues/11) |
| Cursor shapes | <span class="status done">Done</span> | Through cursor-shape-v1; where the compositor lacks it, drawn from the cursor theme (XCursor: `XCURSOR_THEME`, `XCURSOR_SIZE`, inherited themes), sized for the scale. Animated cursors show their first frame. | [#14](https://github.com/forinda/z-ui/issues/14) · [#143](https://github.com/forinda/z-ui/issues/143) |
| Keyboard | <span class="status done">Done</span> | XKB keymap parsed by us, modifiers, key repeat, Caps Lock case matching xkbcommon (checked on real keymaps: Turkish İ, Georgian, µ, ß). | [#12](https://github.com/forinda/z-ui/issues/12) · [#153](https://github.com/forinda/z-ui/issues/153) · [#181](https://github.com/forinda/z-ui/issues/181) |
| Dead keys and Compose | <span class="status done">Done</span> | Dead keys accent ASCII letters only; Compose (Multi_key) sequences from the X11 Compose file. | [#151](https://github.com/forinda/z-ui/issues/151) · [#180](https://github.com/forinda/z-ui/issues/180) |
| Input methods (IME) | <span class="status done">Done</span> | text-input-v3, preedit and commit; the longest commits fit the event queue whole. | [#16](https://github.com/forinda/z-ui/issues/16) · [#209](https://github.com/forinda/z-ui/issues/209) |
| Clipboard | <span class="status partial">Partial</span> | Text copy and paste, never blocking the event thread (pastes read in the background). Other formats (images, HTML) and the primary selection (middle-click paste) come in zui v0.4.0. | [#15](https://github.com/forinda/z-ui/issues/15) · [#208](https://github.com/forinda/z-ui/issues/208) · [#436](https://github.com/forinda/z-ui/issues/436) · [#437](https://github.com/forinda/z-ui/issues/437) |
| Drag and drop | <span class="status done">Done</span> | Inside the app: any widget can be a drag source and any area a drop target, by kind of payload; the cursor shows whether a drop would land; Escape cancels. Lists reorder rows by dragging. From other apps (Wayland): files and text dropped on the window, file paths read from the URI list. Dragging out to other apps comes in zui v0.4.0 ([#438](https://github.com/forinda/z-ui/issues/438)). | [#328](https://github.com/forinda/z-ui/issues/328) |
| Touch and tablet | <span class="status not-planned">Not planned yet</span> | One seat, one pointer, one keyboard. Touch, gestures and pens: a later epic. | [E35](https://github.com/forinda/z-ui/issues/458) |

## UI core

| Feature | Status | Notes | Links |
|---|---|---|---|
| Frame loop and per-frame arena | <span class="status done">Done</span> | Input → build → layout → draw list → render → present. | [#44](https://github.com/forinda/z-ui/issues/44) · [#46](https://github.com/forinda/z-ui/issues/46) · [Ui.zig](https://github.com/forinda/z-ui/blob/main/src/ui/core/Ui.zig) |
| Widget IDs and state | <span class="status done">Done</span> | Stable IDs from `@src()` and a key; state kept across frames, dropped when unused. | [#45](https://github.com/forinda/z-ui/issues/45) · [store.zig](https://github.com/forinda/z-ui/blob/main/src/ui/core/store.zig) |
| Layout | <span class="status partial">Partial</span> | Flexbox subset: rows, columns, padding, gap, fixed/fit/grow with min/max, align; content whose height follows its width (wrapped text). Wrapping, percentages, grow weights and a grid in zui v0.4.0 ([E32](https://github.com/forinda/z-ui/issues/443)). | [#47](https://github.com/forinda/z-ui/issues/47) · [#162](https://github.com/forinda/z-ui/issues/162) · [#271](https://github.com/forinda/z-ui/pull/271) |
| Input routing and focus | <span class="status done">Done</span> | Hover, press, click, held, focus by click and Tab/Shift+Tab, overlays that block; keys and text go to the widget focused when each came. | [#50](https://github.com/forinda/z-ui/issues/50) · [#149](https://github.com/forinda/z-ui/issues/149) |
| Scrolling | <span class="status done">Done</span> | Scroll offset per viewport, clipping, scrollbars (drag the thumb, press the track), overlay bars. | [#48](https://github.com/forinda/z-ui/issues/48) · [scroll.zig](https://github.com/forinda/z-ui/blob/main/src/ui/core/scroll.zig) |
| Semantic tree | <span class="status done">Done</span> | Role, label, value, state and bounds for every widget each frame; selected, checkable and popup states, tree roles, relations (labelled by, described by, controls), panels that hold their widgets. | [#97](https://github.com/forinda/z-ui/issues/97) · [#171](https://github.com/forinda/z-ui/issues/171) · [#465](https://github.com/forinda/z-ui/issues/465) |
| Floating layers | <span class="status done">Done</span> | Layers drawn and routed over the base by z, then push order; popups placed by their anchor, closed by Escape or a press outside. | [#49](https://github.com/forinda/z-ui/issues/49) · [#278](https://github.com/forinda/z-ui/pull/278) |
| Theme tokens, dark and light | <span class="status done">Done</span> | Colours by role, spacing, radii and text sizes; dark and light presets held to WCAG AA contrast; every frame carries the app's theme. | [#51](https://github.com/forinda/z-ui/issues/51) · M4 |
| Syntax styles in the theme | <span class="status done">Done</span> | A colour, bold and italic for each kind of code token (keyword, string, comment... and Markdown's headings, links); every colour at 4.5:1 on the background. Any code view can use them: the bold and italic through a styled run ([Bold and italic](/how-it-works/font-engine#bold-and-italic)). | [#256](https://github.com/forinda/z-ui/issues/256) · M4 |
| Contrast audit for theme packs | <span class="status done">Done</span> | Every colour pair zui draws (`Theme.pairs`) checked against WCAG 2.2, 4.5:1 for text and 3:1 for non-text, translucent colours mixed over their background: `expectReadable` in tests, `comptime assertReadable`, a warning when the app's theme fails; `exempt` for pairs kept below on purpose. The presets were fixed where it found gaps. | [#482](https://github.com/forinda/z-ui/issues/482) · [#485](https://github.com/forinda/z-ui/pull/485) · [Themes](/guide/themes#making-a-theme-pack) |
| High contrast | <span class="status done">Done</span> | `Theme.highContrast()` turns any theme into one held to 7:1 for text (WCAG 1.4.6, AAA) and 4.5:1 for edges and marks: black or white behind, the accent, error and syntax hues raised to 7:1. Frames draw with it when the desktop asks (the Settings portal's `contrast`) or the app does (`ui.high_contrast`, null to follow the desktop); `ui.theme` stays the app's. Colours only: line widths stay. Not in a release yet: follow main (`zig fetch` without `#v…`). | [#417](https://github.com/forinda/z-ui/issues/417) · [Themes](/guide/themes#high-contrast) |
| Animations | <span class="status partial">Partial</span> | Animated values: `f.animate(key, target, curve)` gives a number gliding to its target on the frame clock, kept per key; tweens (`linear`, CSS `cubic-bezier` easings: `ease`, `ease_in`, `ease_out`, `ease_in_out` or custom) and a critically damped spring (by settling time or stiffness). A new target starts from where it is (a spring keeps its speed); the first frame snaps; frames are asked for only while it moves, so an idle window stays idle. The switch knob slides. Floats only (colors and rects mix a 0..1 value); no transitions on popups, menus or toasts yet. Under reduced motion (the desktop's, or the app's own `ui.reduced_motion`) values jump to their target, a move under way included; GIFs keep playing, as in GNOME. Not in a release yet: follow main (`zig fetch` without `#v…`). | [#411](https://github.com/forinda/z-ui/issues/411) · [#412](https://github.com/forinda/z-ui/issues/412) · [E26](https://github.com/forinda/z-ui/issues/410) · [Animated values](/how-it-works/text-and-frames#animated-values) |
| Styles and icons | <span class="status planned">Planned</span> | Per-widget styles and themes for part of a window; Lucide icons (and any Iconify set) generated into Zig at build time. | [E27](https://github.com/forinda/z-ui/issues/415) · [#418](https://github.com/forinda/z-ui/issues/418) · zui v0.4.0 |
| Actions and shortcuts | <span class="status done">Done</span> | `zui.Action`: name, label, shortcut (`zui.Shortcut`, shown as "Ctrl+S"), enabled and checked set per frame, an icon name. Menu items and palette rows take one (`.action`), any widget fires one (`f.fire`); `zui.action.dispatch` once a frame gives each trigger once: menus, context menus, the palette, shortcuts and the desktop's activations by name; disabled actions never run. Shortcuts skip the keys a focused text field uses; menu items tell screen readers their shortcut (AT-SPI key binding). No key sequences; the toolbar comes with [#424](https://github.com/forinda/z-ui/issues/424). Not in a release yet: follow main. | [#396](https://github.com/forinda/z-ui/issues/396) · zui v0.4.0 · [Actions and shortcuts](/how-it-works/widgets#actions-and-shortcuts) |
| Wake the loop from other threads | <span class="status done">Done</span> | `Ui.wake` from any thread; an eventfd wakes a sleeping loop on Linux. | [#52](https://github.com/forinda/z-ui/issues/52) · M4 |

## Widgets

| Feature | Status | Notes | Links |
|---|---|---|---|
| Scrollbar and scroll view | <span class="status done">Done</span> | Drag the thumb, press the track, overlay bars. | [#57](https://github.com/forinda/z-ui/issues/57) |
| Label, icon, image, spacer, separator | <span class="status done">Done</span> | Labels cut with an ellipsis or wrapped, in their paragraph's direction; sizes for layout. | [#54](https://github.com/forinda/z-ui/issues/54) · [#274](https://github.com/forinda/z-ui/pull/274) |
| Button, checkbox, toggle, radio, slider, progress | <span class="status done">Done</span> | WAI-ARIA keys; focus ring; disabled. | [#55](https://github.com/forinda/z-ui/issues/55) · [#276](https://github.com/forinda/z-ui/pull/276) |
| Single-line text field | <span class="status done">Done</span> | Caret and selection by grapheme, word moves, clipboard, input methods, scrolling. Left-to-right layout only. | [#56](https://github.com/forinda/z-ui/issues/56) · [#277](https://github.com/forinda/z-ui/pull/277) |
| Multi-line text area | <span class="status done">Done</span> | Wrapped lines, each paragraph in its own direction; Up/Down keep the column; scrolling with the caret kept in view; undo and redo; read-only, maximum length, placeholder. For messages and notes, not large files. | [#323](https://github.com/forinda/z-ui/issues/323) · zui v0.1.0 |
| Split pane, tabs, panel, status bar | <span class="status done">Done</span> | Draggable, focusable divider; tabs by click or arrows. | [#58](https://github.com/forinda/z-ui/issues/58) · [#279](https://github.com/forinda/z-ui/pull/279) |
| Virtualized list and tree view | <span class="status done">Done</span> | Only rows in view built; select by click or keys, Shift for a range, Enter activates; tree rows indent and open/close. Fixed row height. | [#59](https://github.com/forinda/z-ui/issues/59) |
| Dropdown, context menu, menu bar, modal, tooltip | <span class="status done">Done</span> | Menus with shortcuts, checks and separators, driven by keys or pointer; a dropdown; a menu bar; modal dialogs that keep the focus; tooltips after a short wait, for the pointer or keyboard focus. Submenus one level deep. | [#60](https://github.com/forinda/z-ui/issues/60) · zui v0.1.0 |
| Number field, toasts | <span class="status done">Done</span> | Typed, stepped (keys, wheel notches), clamped and formatted; text that isn't a number kept and marked. Toasts stacked in the corner, timed, dismissed by Escape, with an action button; read as status. | [#327](https://github.com/forinda/z-ui/issues/327) · zui v1.0 |
| Table | <span class="status done">Done</span> | Columns fixed, fit or grow (min/max), resized by dragging, sorted by a click on the title (the app sorts); rows virtualized, a range selected; horizontal scroll; described as a grid in the semantic tree (screen readers see a table on Linux, on Windows and macOS in zui v1.0). Rows, not cells, take the keys. | [#326](https://github.com/forinda/z-ui/issues/326) |
| Command palette | <span class="status done">Done</span> | Fuzzy filter and sort (`zui.text.fuzzy`, after fzy), matched letters highlighted; swala's Ctrl+Shift+P runs commands that need no arguments. | [#61](https://github.com/forinda/z-ui/issues/61) |
| Image and PDF viewers | <span class="status planned">Planned</span> | Zoom, pan, pages and text selection around the decoders. | [#240](https://github.com/forinda/z-ui/issues/240) |
| More widgets | <span class="status planned">Planned</span> | Text field undo and password mode, rich labels with links, expander, toolbar, info bar, badges and segmented controls, a filtering combobox, form fields, preference rows, color and date pickers; menus that scroll, tabs that close and reorder. | [E28](https://github.com/forinda/z-ui/issues/420) · zui v0.4.0 |
| Editing building blocks | <span class="status planned">Planned</span> | Styled spans, a gutter, a find bar, folding and several carets in the text area, for any app that edits long text. | [E34](https://github.com/forinda/z-ui/issues/452) · zui v0.4.0 |
| Docking | <span class="status not-planned">Not planned yet</span> | Splits of any number of panes, docking into tab groups, panels detached into windows: a later epic. | [E29](https://github.com/forinda/z-ui/issues/433) |

## Accessibility

| Feature | Status | Notes | Links |
|---|---|---|---|
| Semantic tree | <span class="status done">Done</span> | What each widget is and where; the base for screen readers. Read by tests, the debug server and the AT-SPI bridge. | [#97](https://github.com/forinda/z-ui/issues/97) |
| AT-SPI bridge (screen readers on Linux) | <span class="status done">Done</span> | The semantic tree as AT-SPI objects at stable paths (Accessible, Application, Component, Properties), roles as GTK maps ARIA, and each frame's changes as events (focus, states, name and value, children, window activation), bounded against hostile clients. Orca speaks the widgets. | [#330](https://github.com/forinda/z-ui/issues/330) · [#480](https://github.com/forinda/z-ui/pull/480) · [#481](https://github.com/forinda/z-ui/pull/481) · [Screen readers](/how-it-works/screen-readers) · zui v0.4.0 |
| AT-SPI Action, Text, Value | <span class="status partial">Partial</span> | Screen readers press widgets (a click through zui's input), set sliders and number fields, and read text by character with the caret and selection; edits, caret moves and selections as events. Not yet: editing text from the screen reader, setting the caret, text attributes, wrapped lines. | [#330](https://github.com/forinda/z-ui/issues/330) · [#486](https://github.com/forinda/z-ui/pull/486) · [Screen readers](/how-it-works/screen-readers) · zui v0.4.0 |
| Screen readers on Windows and macOS (UIA, NSAccessibility) | <span class="status planned">Planned</span> | UI Automation on Windows and NSAccessibility on macOS in zui v1.0. For every platform: a fuller tree, with groups and relations ([#465](https://github.com/forinda/z-ui/issues/465), zui v0.4.0), and the per-frame diff in the core for UIA and NSAccessibility ([#466](https://github.com/forinda/z-ui/issues/466); AT-SPI has its own). | [#85](https://github.com/forinda/z-ui/issues/85) · [#329](https://github.com/forinda/z-ui/issues/329) · [#331](https://github.com/forinda/z-ui/issues/331) · [#332](https://github.com/forinda/z-ui/issues/332) · zui v1.0 |
| Keyboard navigation | <span class="status partial">Partial</span> | Tab/Shift+Tab focus; every control works from the keyboard, and open menus and dialogs take the focus. The menu bar opens from F10, Alt or Alt+letter mnemonics, context menus from the Menu key or Shift+F10 ([#339](https://github.com/forinda/z-ui/issues/339)); arrow keys between radios and in toolbars come with focus groups ([#419](https://github.com/forinda/z-ui/issues/419)). | [#50](https://github.com/forinda/z-ui/issues/50) · [#339](https://github.com/forinda/z-ui/issues/339) |

## App plumbing

| Feature | Status | Notes | Links |
|---|---|---|---|
| HiDPI | <span class="status done">Done</span> | Fractional and integer scales on Wayland; logical sizes for layout, pixels for drawing. | [#13](https://github.com/forinda/z-ui/issues/13) |
| Window title | <span class="status done">Done</span> | Set from the frame (`Frame.title`). | [Ui.zig](https://github.com/forinda/z-ui/blob/main/src/ui/core/Ui.zig) |
| App id | <span class="status done">Done</span> | `Window.setAppId` names the app's `.desktop` file, for its name and icon on the desktop. Linux (Wayland) and the headless window. | [#346](https://github.com/forinda/z-ui/issues/346) |
| Multiple windows | <span class="status planned">Planned</span> | One window per connection today. Several windows and native popups (xdg_popup). | [#230](https://github.com/forinda/z-ui/issues/230) · [E24](https://github.com/forinda/z-ui/issues/391) · zui v0.4.0 |
| Menus (app menu bar) | <span class="status partial">Partial</span> | The menu bar widget is built; the native macOS menu bar comes in zui v1.0. | [#60](https://github.com/forinda/z-ui/issues/60) · [#78](https://github.com/forinda/z-ui/issues/78) |
| Dialogs (modal) | <span class="status done">Done</span> | A modal dialog widget: the window dims, focus stays inside, Escape closes it. File dialogs are a separate story. | [#60](https://github.com/forinda/z-ui/issues/60) |
| File open and save dialogs | <span class="status done">Done</span> | `f.chooseFile(.open \| .save \| .folder, .{ .title, .accept_label, .multiple, .filters, .current_folder, .current_name })` through the FileChooser portal (Linux): the desktop's own dialog; the absolute paths come in a later frame's `f.chosen` (chosen, cancelled, failed). Only local `file:` answers are taken. Not modal to the window yet (no xdg-foreign). | [#385](https://github.com/forinda/z-ui/issues/385) · [File dialogs](/how-it-works/dbus#file-dialogs) |
| Notifications | <span class="status done">Done</span> | `f.notify(.{ .id, .title, .body, .icon, .priority, .default_action, .buttons })` and `f.withdraw(id)` (Linux): the same id replaces it; the button or click picked comes in a later frame's `f.notification_actions`, once. Through the Notification portal in a Flatpak, the notification server (`org.freedesktop.Notifications`) for host apps, which the portal drops on GNOME. Up to 3 buttons; themed icons only. | [#386](https://github.com/forinda/z-ui/issues/386) · [Notifications](/how-it-works/dbus#notifications) |
| Tray / status icon | <span class="status planned">Planned</span> | StatusNotifierItem with a menu. | [#390](https://github.com/forinda/z-ui/issues/390) · zui v0.4.0 |
| Open links and files | <span class="status done">Done</span> | `f.openUri`, `f.openFile`, `f.openDirectory` through the OpenURI portal (Linux): the default app, answered later in `f.opened` (opened, cancelled, failed). Only `http`, `https`, `mailto` and `file` links open. | [#387](https://github.com/forinda/z-ui/issues/387) · [Opening links and files](/how-it-works/dbus#opening-links-and-files) |
| Timers, fds and worker results | <span class="status done">Done</span> | `ui.sources.addTimer(ms, repeat)` (on the frame clock: a headless window's stepped clock drives it), `ui.sources.watchFd(fd, .{ .readable = true })` (Linux) and `ui.post(.{ .kind, .value })` from any thread; each heard once in the next frame, in `f.timers`, `f.fds` and `f.posts`. The loop sleeps until the next timer or a ready fd. At most 64 timers, 16 fds and 64 posts waiting; a hangup or an fd closed while watched is heard once and ends the watch. Heard only in frames built: a minimized window hears them when shown. No fds on Windows and macOS yet. | [#395](https://github.com/forinda/z-ui/issues/395) · [Timers, fds and results](/how-it-works/text-and-frames#timers-fds-and-results) |
| Keep awake (inhibit idle and sleep) | <span class="status done">Done</span> | `f.keepAwake(.{ .idle = true, .sleep = true }, reason)` every frame while working, through the Inhibit portal (Linux): the screen stays on, the computer doesn't suspend; also logout and user switch. Let go after the first frame built without it, or when the app quits. Compositors whose portal has no Inhibit (wlroots) aren't covered: no Wayland idle-inhibit yet. | [#389](https://github.com/forinda/z-ui/issues/389) · [Keeping awake](/how-it-works/dbus#keeping-awake) |
| Single instance | <span class="status done">Done</span> | `ui.singleInstance(env, app_id, files)` before the window (Linux): the first launch owns the app id on the session bus and exports `org.freedesktop.Application`; a second hands its files (as `file://` URIs) to it and gets `.handed_off`, so it exits without a window. The running app hears activate, open and action calls in `f.activations`, once; the launcher's activation token asks the compositor to raise its window (xdg-activation-v1): a launch from a terminal may have no token, and with one the compositor still decides. Calls from the bus are checked (signatures, 64 URIs a call, schemes). | [#388](https://github.com/forinda/z-ui/issues/388) · [Single instance](/how-it-works/dbus#single-instance) |
| Settings and data paths | <span class="status done">Done</span> | `zui.paths.dirs(gpa, env, app_id)`: config, data, cache and state directories per app id from the XDG variables (relative values ignored), else under `$HOME`; made on demand with mode 0700. `zui.Settings`: bools, integers, floats and strings by key in a `key = value` file (a TOML subset), read with budgets (malformed is an error, no file is empty), saved atomically (temporary file, sync, rename; 0600). The XDG layout on Windows and macOS too until their backends; no lists. | [#397](https://github.com/forinda/z-ui/issues/397) · [Settings and files](/guide/settings) |
| Theming and dark mode | <span class="status done">Done</span> | Theme tokens with dark and light presets. `ui.connectDesktop` follows the desktop through the Settings portal, live: dark or light and its accent colour (adjusted until it passes the contrast audit); the desktop's high contrast through `Theme.highContrast` (or the app's `ui.high_contrast`); reduced motion, caret blink and double-click time in `Ui.system`. | [#51](https://github.com/forinda/z-ui/issues/51) · [#384](https://github.com/forinda/z-ui/issues/384) · [#489](https://github.com/forinda/z-ui/pull/489) · [Themes](/guide/themes#following-the-desktop) |

## Tooling

| Feature | Status | Notes | Links |
|---|---|---|---|
| Debug server | <span class="status done">Done</span> | JSON-RPC over a Unix socket: screenshot, tree, click, type, key, scroll, wait_idle, stats (frame time percentiles, cache sizes and hits, the app's own numbers). Replies are queued and written as the client reads. | [#99](https://github.com/forinda/z-ui/issues/99) · [#210](https://github.com/forinda/z-ui/issues/210) · [Debug server](/how-it-works/debug-server) |
| MCP server for agents | <span class="status done">Done</span> | `zui-mcp`: the debug server's methods as MCP tools. | [#100](https://github.com/forinda/z-ui/issues/100) |
| Golden-image tests | <span class="status done">Done</span> | Render to a bitmap, compare with a PNG, exactly. | [#26](https://github.com/forinda/z-ui/issues/26) |
| Logging and tracing | <span class="status done">Done</span> | Scoped logs, levels chosen by the app; Wayland wire trace, font choices, frame timing. | [#122](https://github.com/forinda/z-ui/issues/122) · [#123](https://github.com/forinda/z-ui/issues/123) |
| CI on Linux, Windows, macOS | <span class="status done">Done</span> | `zig build test` on all three. | [#2](https://github.com/forinda/z-ui/issues/2) |
| API reference (autodoc) | <span class="status done">Done</span> | `zig build docs`, published at [forinda.github.io/z-ui](https://forinda.github.io/z-ui/). | [#3](https://github.com/forinda/z-ui/issues/3) · M3 |
| Getting started guide | <span class="status done">Done</span> | A first app on zui, from `zig fetch` to a window; the code is `examples/hello.zig`, tested. | [#81](https://github.com/forinda/z-ui/issues/81) · [Getting started](/guide/getting-started) · M3 |
| Example gallery | <span class="status done">Done</span> | `todo` (a to-do list) and `widgets` (every widget in one window) beside `hello`, each tested headless. | [#83](https://github.com/forinda/z-ui/issues/83) · [Examples](/guide/examples) · M3 |

## Packaging

| Feature | Status | Notes | Links |
|---|---|---|---|
| zui as a Zig package | <span class="status done">Done</span> | The `zui` module is exported from `build.zig` for package consumers. | [build.zig](https://github.com/forinda/z-ui/blob/main/build.zig) |
| Releases and installers | <span class="status planned">Planned</span> | AppImage, .zip/MSIX, .app/.dmg, each made by a build step. | [#87](https://github.com/forinda/z-ui/issues/87) · [#469](https://github.com/forinda/z-ui/issues/469) · [#470](https://github.com/forinda/z-ui/issues/470) · [#471](https://github.com/forinda/z-ui/issues/471) · zui v1.0 |
| macOS app bundle | <span class="status planned">Planned</span> | A build step for `.app`. | [#78](https://github.com/forinda/z-ui/issues/78) · zui v1.0 |

## swala

The editor's own features, built in this repository before swala moved to
[forinda/swala](https://github.com/forinda/swala); new ones are tracked there.

| Feature | Status | Notes | Links |
|---|---|---|---|
| Syntax safety limits | <span class="status done">Done</span> | A size cap and a time budget per parse, past which a small lexer colors comments, strings and numbers instead; a grammar that crashed swala is turned off at the next start (a flag per language in `~/.local/state/swala`). | [#259](https://github.com/forinda/z-ui/issues/259) · M4 |
| Config file | <span class="status done">Done</span> | `config.json` in the config directory, comments and trailing commas allowed: font, theme, tab width, line numbers, per-language tab width, file types. Reloaded when it changes; `set_option` changes options from a command. | [#263](https://github.com/forinda/z-ui/issues/263) · M5 |
| Keymap file | <span class="status done">Done</span> | `keymap.json` beside `config.json`: keys and chords bound to editor commands, save/copy/cut/paste or `set_option`, `null` unbinds; layered over the defaults, bad bindings reported and left out, reloaded when it changes. | [#264](https://github.com/forinda/z-ui/issues/264) · M5 |
| Command registry and `swala --remote` | <span class="status done">Done</span> | Every command listed with a description and a JSON Schema of its arguments; `swala --remote <command> [json]` runs one in the running swala over a Unix socket (JSON-RPC 2.0), as any author. Opening files remotely waits for several documents. | [#265](https://github.com/forinda/z-ui/issues/265) · M5 |
| Find and replace | <span class="status done">Done</span> | Find bar (Ctrl+F, Ctrl+H): case, whole word, regex; count, highlights and scrollbar marks; replace one or all with `$1`/`${name}` groups; select every match. Searches on a worker thread, so frames keep their pace on a 1 GB file. | [#243](https://github.com/forinda/z-ui/issues/243) · [Find and replace](/how-it-works/editor-core#find-and-replace) · M5 |
| Benchmarks | <span class="status done">Done</span> | `zig build bench`: frames while typing and scrolling on files up to 1 GB, startup, memory, find, project search and reparsing, as JSON; release builds, median of samples. Budgets in CI next. | [#307](https://github.com/forinda/z-ui/issues/307) · [Performance](/how-it-works/performance) |
| Project search | <span class="status done">Done</span> | Ctrl+Shift+F: every file in the folder as ripgrep picks them (ignore files, hidden and binary files skipped, globs), on worker threads; results stream in, Enter opens the file at the match. Replace across files with a preview, one undo step per file, files changed since the search left alone. `search_project`, `project_results`, `replace_project` for agents. | [#244](https://github.com/forinda/z-ui/issues/244) · [Project search](/how-it-works/editor-core#project-search) · M5 |
| Theme files | <span class="status done">Done</span> | JSON themes in the config directory (`theme` in config.json): inherit a preset or another file, name colors, set the window's colors and style any capture name, matched by its longest dotted prefix. Mistakes are logged with their place and left out. | [#257](https://github.com/forinda/z-ui/issues/257) · [Themes](/how-it-works/editor-core#themes) · M4 |

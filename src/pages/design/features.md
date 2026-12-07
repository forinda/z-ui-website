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
zui v0.1.0 is released and usable for apps on Linux (Wayland). The API can still change between 0.x releases; the
[changelog](https://github.com/forinda/z-ui/blob/main/CHANGELOG.md) says what changed and what to write instead.
:::

- **What works today:** Linux on Wayland only. swala, the editor, opens a file (even a huge one), scrolls it, edits
  it (selections, undo and redo, copy and paste, input methods) and saves it. JSON, Zig and Markdown files are syntax highlighted.
- **Widgets:** labels, buttons, checkboxes, switches, radios, sliders, progress bars, a text field, a text area, popups, split
  panes, tabs, panels, a status bar, virtualized lists and trees, a command palette, menus (context menus,
  dropdowns, a menu bar), modal dialogs and tooltips.
- **Not yet:** Windows, macOS, and everything in the gap list below.

| Milestone | Closed | Open |
|---|---|---|
| [M1 Show a file](https://github.com/forinda/z-ui/milestone/1) | 22 | 0 |
| [M2 Scroll and cursor](https://github.com/forinda/z-ui/milestone/2) | 23 | 0 |
| [M3 Edit and save](https://github.com/forinda/z-ui/milestone/3) | 30 | 0 |
| [M4 Syntax highlighting](https://github.com/forinda/z-ui/milestone/4) | 19 | 0 |
| [M5 Workbench](https://github.com/forinda/z-ui/milestone/5) | 18 | 5 |
| [zui v0.1.0](https://github.com/forinda/z-ui/milestone/7): usable on Linux | 6 | 0 |
| [zui v1.0](https://github.com/forinda/z-ui/milestone/8): ships on Linux, Windows and macOS | 0 | 22 |
| [swala v0.1.0](https://github.com/forinda/swala/milestone/1) | 0 | 10 |

Counts of stories, as of December 2026. M1 to M4 are done. swala now lives in its own repository,
[forinda/swala](https://github.com/forinda/swala), with its open issues; the swala rows on this page are its features.

**Released:** [zui v0.1.0](https://github.com/forinda/z-ui/releases/tag/v0.1.0), usable for Linux apps, as a Zig
package ([what's in it](https://github.com/forinda/z-ui/blob/main/CHANGELOG.md)). **What's next:** zui v1.0, which
ships apps on Linux, Windows and macOS.

## Needed for general apps

What blocks an app that isn't swala, roughly in the order it would hit you:

- **Widgets.** The basics are built: labels to text fields and areas, popups, split panes, tabs, lists and trees,
  tables, a number field and toasts (see [Widgets](/how-it-works/widgets)).
- **Windows and macOS.** Linux on Wayland is the only platform (zui v1.0). No X11, no Web.
- **Multiple windows.** One window per app (zui v1.0).
- **File dialogs, notifications, tray icons.** No story yet.
- **Following the desktop's dark or light setting.** Theme tokens and both presets exist; the app picks one.
- **Text layout.** No complex-script shaping (Arabic joining, Indic reordering, mark positioning).
- **Dragging out to other apps**, and clipboard formats beyond text (zui v1.0).
- **Accessibility.** The semantic tree exists; screen readers see it in zui v1.0 (AT-SPI, UI Automation,
  NSAccessibility).
- **Packaging.** No installers or app bundles (later epic, macOS bundle in zui v1.0).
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
| Linux (Wayland) | <span class="status done">Done</span> | Window, resize, close, title, frame callbacks, idle at 0% CPU, HiDPI (fractional scale). Wire protocol written from scratch, no libwayland. | [#6](https://github.com/forinda/z-ui/issues/6) · [Wayland](/how-it-works/wayland) |
| Linux (X11) | <span class="status not-planned">Not planned yet</span> | No epic. Wayland only. |  |
| Windows | <span class="status planned">Planned</span> | Win32 window and message loop, input, DPI, clipboard, IME, fonts. Nothing built yet. | [#69](https://github.com/forinda/z-ui/issues/69) · zui v1.0 |
| macOS | <span class="status planned">Planned</span> | Cocoa through the Objective-C runtime, Retina, IME, menu bar, app bundle. Nothing built yet. | [#74](https://github.com/forinda/z-ui/issues/74) · zui v1.0 |
| Web (WebAssembly) | <span class="status not-planned">Not planned yet</span> | A later epic, not scheduled. | [#86](https://github.com/forinda/z-ui/issues/86) |
| Headless (no screen) | <span class="status done">Done</span> | Frames drawn into memory, injected input, a clock stepped by tests. | [headless/Window.zig](https://github.com/forinda/z-ui/blob/main/src/ui/platform/headless/Window.zig) |
| Window decorations | <span class="status done">Done</span> | The desktop's title bar when it offers one (xdg-decoration), zui's otherwise: minimize, maximize, close, drag to move, double-click to maximize, the window menu, resize borders. Apps can draw their own title bar. | [#17](https://github.com/forinda/z-ui/issues/17) |

## Rendering

| Feature | Status | Notes | Links |
|---|---|---|---|
| Software renderer | <span class="status done">Done</span> | Premultiplied ARGB, blending in linear light, coverage rasterizer, clip stack. | [#18](https://github.com/forinda/z-ui/issues/18) · [Renderer](/how-it-works/renderer) |
| Shapes | <span class="status done">Done</span> | Rects and borders with per-corner radii, lines, anti-aliased. | [DrawList.zig](https://github.com/forinda/z-ui/blob/main/src/ui/render/DrawList.zig) |
| Vector paths | <span class="status done">Done</span> | Lines, quadratic and cubic curves, SVG arcs; filled non-zero or even-odd, or stroked (joins, caps, miter limit, dashes); solid, linear or radial gradients (pad, reflect, repeat); any affine transform. Curves flattened finer as they're scaled up; a path too big to draw is skipped with a warning. `zui.path`, the draw list's `path` command. | [#237](https://github.com/forinda/z-ui/issues/237) · [Renderer](/how-it-works/renderer) |
| Shadows | <span class="status done">Done</span> | Box shadows, blur approximated per pixel. | [#23](https://github.com/forinda/z-ui/issues/23) |
| Images | <span class="status done">Done</span> | Scaled into a rect, filtered in linear light; shrunk past 2×, every covered pixel averaged (no mip chain: big images drawn small cost their size per redraw). Decoders are planned. | [#24](https://github.com/forinda/z-ui/issues/24) · [#164](https://github.com/forinda/z-ui/issues/164) |
| Damage (redraw only what changed) | <span class="status done">Done</span> | Up to four rectangles: far-apart changes (a caret and a status bar) redraw two small areas. Commands are lined up from both ends: one typed in damages only itself. | [#25](https://github.com/forinda/z-ui/issues/25) · [#163](https://github.com/forinda/z-ui/issues/163) |
| Inflate (DEFLATE, zlib) | <span class="status done">Done</span> | From scratch, for PNG and PDF: every block type, the zlib checks, output capped by the caller (a decompression bomb is an error), malformed streams an error, mutation-tested. `zui.media.inflate`. | [#233](https://github.com/forinda/z-ui/issues/233) |
| PNG decoder | <span class="status done">Done</span> | Every color type and bit depth, palettes and transparency, interlacing, gamma to sRGB; size capped before memory is taken; malformed files an error. `zui.media.png`. No APNG frames; ICC profiles not applied. | [#234](https://github.com/forinda/z-ui/issues/234) |
| JPEG decoder | <span class="status done">Done</span> | Baseline and progressive, any chroma subsampling, restart markers; the same integer IDCT and color conversion as libjpeg, so pixels match other viewers; turned as the photo's Exif orientation says. Size and scan count capped; malformed files an error, cut-short files decode as far as they go; mutation-tested. `zui.media.jpeg`. Arithmetic coding, 12-bit, lossless and CMYK files are not read. | [#235](https://github.com/forinda/z-ui/issues/235) |
| GIF decoder and animation | <span class="status done">Done</span> | Still and animated GIFs: palettes, transparency, interlacing, each frame drawn over the last (disposal: left, cleared or put back), delays and loop counts as browsers show them. `zui.media.gif` gives whole frames (`zui.media.Animation`); `widgets.animation` plays one, waking the window only when the next frame is due. Canvas and frames together capped; malformed files an error, cut-short ones keep their frames; mutation-tested. | [#236](https://github.com/forinda/z-ui/issues/236) |
| SVG | <span class="status done">Done</span> | Static SVG drawn as vector paths, sharp at any size: path data, basic shapes, groups, `use` and symbols, transforms, the viewBox and preserveAspectRatio, fill and stroke (caps, joins, dashes, fill rules), opacity, linear and radial gradients, clip paths, CSS colors, `style` attributes and `<style>` sheets with simple selectors. `zui.media.svg.parse` reads a document; `Document.draw` adds it to a frame in any rectangle. Text, images, masks, filters, patterns and markers are not drawn yet. Malformed files an error; `use` loops cut and drawn elements capped; mutation-tested, checked by hand against librsvg. | [#238](https://github.com/forinda/z-ui/issues/238) |
| PDF reader | <span class="status done">Done</span> | Opens PDF files and draws their pages as vector paths, sharp at any zoom: cross-reference tables and streams, object streams, incremental updates, damaged files rebuilt by scanning; stream filters (Flate, LZW, ASCII85, ASCIIHex, RunLength, predictors); paths, clips, line styles, colors (device, ICC by component count, Lab, indexed, separations through their functions), axial and radial shadings, images (JPEG, masks, soft masks), forms and transparency groups; text in embedded TrueType, CFF and Type 3 fonts, composite fonts with CMaps, the bundled fonts standing in for those not embedded. `zui.media.pdf.Document.open` reads a document; `page` runs a page, `Page.draw` adds it to a frame in any rectangle, `Page.text` gives its text in reading order. Encrypted files, annotations, blend modes, soft-mask groups and tiling patterns are not drawn yet. Every limit capped (objects, streams, images, depth, operators); malformed files an error or as much as can be read; checked against poppler on real files. | [#239](https://github.com/forinda/z-ui/issues/239) |
| Damage (redraw only what changed) | <span class="status done">Done</span> | Up to four rectangles: far-apart changes (a caret and a status bar) redraw two small areas. Commands are matched by position, so one inserted early damages what follows. | [#25](https://github.com/forinda/z-ui/issues/25) · [#163](https://github.com/forinda/z-ui/issues/163) |
| GPU renderer | <span class="status not-planned">Not planned yet</span> | A later epic (Vulkan, Metal, D3D) behind the same draw list. | [#84](https://github.com/forinda/z-ui/issues/84) |

## Fonts and text

| Feature | Status | Notes | Links |
|---|---|---|---|
| TrueType fonts (glyf) | <span class="status done">Done</span> | Table directory, `.ttc` collections, cmap 4/12, simple and composite outlines, parsed defensively. | [#27](https://github.com/forinda/z-ui/issues/27) · [Font engine](/how-it-works/font-engine) |
| OpenType CFF/CFF2 fonts | <span class="status done">Done</span> | Type 2 charstrings (subroutines, hints skipped, flex), CID-keyed fonts, CFF2 at its default instance; cubics split into quadratics. Checked on real `.otf` fonts, Noto Sans CJK included. | [#34](https://github.com/forinda/z-ui/issues/34) · [#268](https://github.com/forinda/z-ui/pull/268) · [Font engine](/how-it-works/font-engine) |
| Glyph rasterizing and cache | <span class="status done">Done</span> | Quarter-pixel x positions, cache with a budget. | [GlyphCache.zig](https://github.com/forinda/z-ui/blob/main/src/ui/font/GlyphCache.zig) |
| System fonts and fallback | <span class="status partial">Partial</span> | Linux (XDG dirs) only; per-code-point fallback list. Windows and macOS discovery come with their platforms. | [#35](https://github.com/forinda/z-ui/issues/35) · [#73](https://github.com/forinda/z-ui/issues/73) · [#79](https://github.com/forinda/z-ui/issues/79) |
| Bundled fonts | <span class="status done">Done</span> | JetBrains Mono and Inter, OFL 1.1. | [#36](https://github.com/forinda/z-ui/issues/36) |
| Kerning | <span class="status done">Done</span> | GPOS pair adjustment (glyph pairs and classes, through extensions), else the `kern` table; matches HarfBuzz on the fonts tested. Not across fallback fonts or in fixed-pitch ones. | [#32](https://github.com/forinda/z-ui/issues/32) · M3 |
| Ligatures | <span class="status done">Done</span> | GSUB lookups 1, 2, 4, 5, 6, 7, 8 with the default features; code ligatures in JetBrains Mono, FiraCode, Iosevka… Matches HarfBuzz glyph for glyph on 36 fonts. Off per face. | [#33](https://github.com/forinda/z-ui/issues/33) · [#269](https://github.com/forinda/z-ui/pull/269) · [Font engine](/how-it-works/font-engine) |
| UTF-8 and grapheme clusters | <span class="status done">Done</span> | UAX #29, Unicode 17, checked against the Unicode test file. | [#38](https://github.com/forinda/z-ui/issues/38) · [Text and frames](/how-it-works/text-and-frames) |
| Measuring, shaped runs, hit testing | <span class="status done">Done</span> | Text width, glyph runs with a cache, caret and selection by grapheme. | [#39](https://github.com/forinda/z-ui/issues/39) · [#41](https://github.com/forinda/z-ui/issues/41) · [#42](https://github.com/forinda/z-ui/issues/42) |
| Line breaking and wrapping | <span class="status done">Done</span> | UAX #14, all default rules, Unicode 17, checked against the Unicode test file; greedy wrapping to a width with hanging spaces and emergency breaks. No dictionary breaking for Thai, Lao, Khmer, Myanmar. | [#40](https://github.com/forinda/z-ui/issues/40) · [#270](https://github.com/forinda/z-ui/pull/270) · [Text and frames](/how-it-works/text-and-frames) |
| Bidirectional text | <span class="status done">Done</span> | UAX #9, Unicode 17, checked against the Unicode test file; runs in visual order with mirrored brackets; carets with two places at a direction change, selections as several spans; swala lays such lines out whole for carets, selections and clicks, up to 4096 bytes; longer ones still go by column ([#272](https://github.com/forinda/z-ui/issues/272)). Complex-script shaping (Arabic, Indic) and colour emoji are non-goals for now. | [#167](https://github.com/forinda/z-ui/issues/167) · [#273](https://github.com/forinda/z-ui/pull/273) · [Text and frames](/how-it-works/text-and-frames) |
| Unicode general categories | <span class="status done">Done</span> | General_Category of every code point (Unicode 17); swala's regex `\p{..}`, `\d`, `\w` are built on it. | [#242](https://github.com/forinda/z-ui/issues/242) · [Regex](/how-it-works/regex) |

## Input

| Feature | Status | Notes | Links |
|---|---|---|---|
| Pointer and scroll | <span class="status done">Done</span> | Motion, buttons, precise and wheel scroll, gathered per pointer frame. | [#11](https://github.com/forinda/z-ui/issues/11) |
| Cursor shapes | <span class="status done">Done</span> | Through cursor-shape-v1; where the compositor lacks it, drawn from the cursor theme (XCursor: `XCURSOR_THEME`, `XCURSOR_SIZE`, inherited themes), sized for the scale. Animated cursors show their first frame. | [#14](https://github.com/forinda/z-ui/issues/14) · [#143](https://github.com/forinda/z-ui/issues/143) |
| Keyboard | <span class="status done">Done</span> | XKB keymap parsed by us, modifiers, key repeat, Caps Lock case matching xkbcommon (checked on real keymaps: Turkish İ, Georgian, µ, ß). | [#12](https://github.com/forinda/z-ui/issues/12) · [#153](https://github.com/forinda/z-ui/issues/153) · [#181](https://github.com/forinda/z-ui/issues/181) |
| Dead keys and Compose | <span class="status done">Done</span> | Dead keys accent ASCII letters only; Compose (Multi_key) sequences from the X11 Compose file. | [#151](https://github.com/forinda/z-ui/issues/151) · [#180](https://github.com/forinda/z-ui/issues/180) |
| Input methods (IME) | <span class="status done">Done</span> | text-input-v3, preedit and commit; the longest commits fit the event queue whole. | [#16](https://github.com/forinda/z-ui/issues/16) · [#209](https://github.com/forinda/z-ui/issues/209) |
| Clipboard | <span class="status partial">Partial</span> | Text copy and paste, never blocking the event thread (pastes read in the background). Other formats (images, files) are not offered. | [#15](https://github.com/forinda/z-ui/issues/15) · [#208](https://github.com/forinda/z-ui/issues/208) |
| Drag and drop | <span class="status done">Done</span> | Inside the app: any widget can be a drag source and any area a drop target, by kind of payload; the cursor shows whether a drop would land; Escape cancels. Lists reorder rows by dragging. From other apps (Wayland): files and text dropped on the window, file paths read from the URI list. Dragging out to other apps is not built yet. | [#328](https://github.com/forinda/z-ui/issues/328) |
| Touch and tablet | <span class="status not-planned">Not planned yet</span> | One seat, one pointer, one keyboard. |  |

## UI core

| Feature | Status | Notes | Links |
|---|---|---|---|
| Frame loop and per-frame arena | <span class="status done">Done</span> | Input → build → layout → draw list → render → present. | [#44](https://github.com/forinda/z-ui/issues/44) · [#46](https://github.com/forinda/z-ui/issues/46) · [Ui.zig](https://github.com/forinda/z-ui/blob/main/src/ui/core/Ui.zig) |
| Widget IDs and state | <span class="status done">Done</span> | Stable IDs from `@src()` and a key; state kept across frames, dropped when unused. | [#45](https://github.com/forinda/z-ui/issues/45) · [store.zig](https://github.com/forinda/z-ui/blob/main/src/ui/core/store.zig) |
| Layout | <span class="status partial">Partial</span> | Flexbox subset: rows, columns, padding, gap, fixed/fit/grow with min/max, align; content whose height follows its width (wrapped text). No flex-wrap or percentages. | [#47](https://github.com/forinda/z-ui/issues/47) · [#162](https://github.com/forinda/z-ui/issues/162) · [#271](https://github.com/forinda/z-ui/pull/271) |
| Input routing and focus | <span class="status done">Done</span> | Hover, press, click, held, focus by click and Tab/Shift+Tab, overlays that block; keys and text go to the widget focused when each came. | [#50](https://github.com/forinda/z-ui/issues/50) · [#149](https://github.com/forinda/z-ui/issues/149) |
| Scrolling | <span class="status done">Done</span> | Scroll offset per viewport, clipping, scrollbars (drag the thumb, press the track), overlay bars. | [#48](https://github.com/forinda/z-ui/issues/48) · [scroll.zig](https://github.com/forinda/z-ui/blob/main/src/ui/core/scroll.zig) |
| Semantic tree | <span class="status done">Done</span> | Role, label, value, state and bounds for every widget each frame. | [#97](https://github.com/forinda/z-ui/issues/97) · [#171](https://github.com/forinda/z-ui/issues/171) |
| Floating layers | <span class="status done">Done</span> | Layers drawn and routed over the base by z, then push order; popups placed by their anchor, closed by Escape or a press outside. | [#49](https://github.com/forinda/z-ui/issues/49) · [#278](https://github.com/forinda/z-ui/pull/278) |
| Theme tokens, dark and light | <span class="status done">Done</span> | Colours by role, spacing, radii and text sizes; dark and light presets held to WCAG AA contrast; every frame carries the app's theme. | [#51](https://github.com/forinda/z-ui/issues/51) · M4 |
| Syntax safety limits | <span class="status done">Done</span> | A size cap and a time budget per parse, past which a small lexer colors comments, strings and numbers instead; a grammar that crashed swala is turned off at the next start (a flag per language in `~/.local/state/swala`). | [#259](https://github.com/forinda/z-ui/issues/259) · M4 |
| Config file | <span class="status done">Done</span> | `config.json` in the config directory, comments and trailing commas allowed: font, theme, tab width, line numbers, per-language tab width, file types. Reloaded when it changes; `set_option` changes options from a command. | [#263](https://github.com/forinda/z-ui/issues/263) · M5 |
| Keymap file | <span class="status done">Done</span> | `keymap.json` beside `config.json`: keys and chords bound to editor commands, save/copy/cut/paste or `set_option`, `null` unbinds; layered over the defaults, bad bindings reported and left out, reloaded when it changes. | [#264](https://github.com/forinda/z-ui/issues/264) · M5 |
| Command registry and `swala --remote` | <span class="status done">Done</span> | Every command listed with a description and a JSON Schema of its arguments; `swala --remote <command> [json]` runs one in the running swala over a Unix socket (JSON-RPC 2.0), as any author. Opening files remotely waits for several documents. | [#265](https://github.com/forinda/z-ui/issues/265) · M5 |
| Find and replace | <span class="status done">Done</span> | Find bar (Ctrl+F, Ctrl+H): case, whole word, regex; count, highlights and scrollbar marks; replace one or all with `$1`/`${name}` groups; select every match. Searches on a worker thread, so frames keep their pace on a 1 GB file. | [#243](https://github.com/forinda/z-ui/issues/243) · [Find and replace](/how-it-works/editor-core#find-and-replace) · M5 |
| Benchmarks | <span class="status done">Done</span> | `zig build bench`: frames while typing and scrolling on files up to 1 GB, startup, memory, find, project search and reparsing, as JSON; release builds, median of samples. Budgets in CI next. | [#307](https://github.com/forinda/z-ui/issues/307) · [Performance](/how-it-works/performance) |
| Project search | <span class="status done">Done</span> | Ctrl+Shift+F: every file in the folder as ripgrep picks them (ignore files, hidden and binary files skipped, globs), on worker threads; results stream in, Enter opens the file at the match. Replace across files with a preview, one undo step per file, files changed since the search left alone. `search_project`, `project_results`, `replace_project` for agents. | [#244](https://github.com/forinda/z-ui/issues/244) · [Project search](/how-it-works/editor-core#project-search) · M5 |
| Theme files | <span class="status done">Done</span> | JSON themes in the config directory (`theme` in config.json): inherit a preset or another file, name colors, set the window's colors and style any capture name, matched by its longest dotted prefix. Mistakes are logged with their place and left out. | [#257](https://github.com/forinda/z-ui/issues/257) · [Themes](/how-it-works/editor-core#themes) · M4 |
| Syntax styles in the theme | <span class="status done">Done</span> | A colour, bold and italic for each kind of code token (keyword, string, comment... and Markdown's headings, links); every colour at 4.5:1 on the background. Any code view can use them. | [#256](https://github.com/forinda/z-ui/issues/256) · M4 |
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
| Table | <span class="status done">Done</span> | Columns fixed, fit or grow (min/max), resized by dragging, sorted by a click on the title (the app sorts); rows virtualized, a range selected; horizontal scroll; described as a grid in the semantic tree (screen readers see it in zui v1.0). Rows, not cells, take the keys. | [#326](https://github.com/forinda/z-ui/issues/326) |
| Command palette | <span class="status done">Done</span> | Fuzzy filter and sort (`zui.text.fuzzy`, after fzy), matched letters highlighted; swala's Ctrl+Shift+P runs commands that need no arguments. | [#61](https://github.com/forinda/z-ui/issues/61) |

## Accessibility

| Feature | Status | Notes | Links |
|---|---|---|---|
| Semantic tree | <span class="status done">Done</span> | What each widget is and where; the base for screen readers. Read today by tests and the debug server. | [#97](https://github.com/forinda/z-ui/issues/97) |
| Screen readers (AT-SPI, UIA, NSAccessibility) | <span class="status planned">Planned</span> | In zui v1.0: a D-Bus client and AT-SPI on Linux, UI Automation on Windows, NSAccessibility on macOS. | [#85](https://github.com/forinda/z-ui/issues/85) · [#329](https://github.com/forinda/z-ui/issues/329) · [#330](https://github.com/forinda/z-ui/issues/330) · [#331](https://github.com/forinda/z-ui/issues/331) · [#332](https://github.com/forinda/z-ui/issues/332) · zui v1.0 |
| Keyboard navigation | <span class="status partial">Partial</span> | Tab/Shift+Tab focus; every control works from the keyboard, and open menus and dialogs take the focus. The menu bar opens from F10, Alt or Alt+letter mnemonics, context menus from the Menu key or Shift+F10 ([#339](https://github.com/forinda/z-ui/issues/339)); arrow keys between radios and focus into plain popups are still to come. | [#50](https://github.com/forinda/z-ui/issues/50) · [#339](https://github.com/forinda/z-ui/issues/339) |

## App plumbing

| Feature | Status | Notes | Links |
|---|---|---|---|
| HiDPI | <span class="status done">Done</span> | Fractional and integer scales on Wayland; logical sizes for layout, pixels for drawing. | [#13](https://github.com/forinda/z-ui/issues/13) |
| Window title | <span class="status done">Done</span> | Set from the frame (`Frame.title`). | [Ui.zig](https://github.com/forinda/z-ui/blob/main/src/ui/core/Ui.zig) |
| App id | <span class="status done">Done</span> | `Window.setAppId` names the app's `.desktop` file, for its name and icon on the desktop. Linux (Wayland) and the headless window. | [#346](https://github.com/forinda/z-ui/issues/346) |
| Multiple windows | <span class="status not-planned">Not planned yet</span> | One window per connection. Named in the design as a platform must-have; no story yet. | [Design](/design) |
| Menus (app menu bar) | <span class="status partial">Partial</span> | The menu bar widget is built; the native macOS menu bar comes in zui v1.0. | [#60](https://github.com/forinda/z-ui/issues/60) · [#78](https://github.com/forinda/z-ui/issues/78) |
| Dialogs (modal) | <span class="status done">Done</span> | A modal dialog widget: the window dims, focus stays inside, Escape closes it. File dialogs are a separate story. | [#60](https://github.com/forinda/z-ui/issues/60) |
| File open and save dialogs | <span class="status not-planned">Not planned yet</span> | No story yet. |  |
| Notifications | <span class="status not-planned">Not planned yet</span> | No story yet. |  |
| Tray / status icon | <span class="status not-planned">Not planned yet</span> | No story yet. |  |
| Theming and dark mode | <span class="status partial">Partial</span> | Theme tokens with dark and light presets; following the desktop's setting (xdg-desktop-portal) is not done. | [#51](https://github.com/forinda/z-ui/issues/51) |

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
| Releases and installers | <span class="status not-planned">Not planned yet</span> | AppImage, .zip/MSIX, .app/.dmg: a later epic, not scheduled. | [#87](https://github.com/forinda/z-ui/issues/87) |
| macOS app bundle | <span class="status planned">Planned</span> | A build step for `.app`. | [#78](https://github.com/forinda/z-ui/issues/78) · zui v1.0 |

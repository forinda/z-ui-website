---
title: "Roadmap"
description: "How the work is planned: milestones (releases) and epics (layers and areas), with the stories in each."
group: "Decisions and plan"
order: 2
---

# Roadmap

Work is planned in **milestones** (releases) and **epics** (layers and areas). Epics are GitHub issues labelled
`epic`; stories are sub-issues labelled `story` + an area label. Each story belongs to one epic and at most one
milestone; stories with the label `later` have none yet. Editor work is planned in
[forinda/swala](https://github.com/forinda/swala).

## Milestones

| Milestone | Done when |
|-----------|-----------|
| M1 Show a file | Wayland window renders a text file with our font engine and software renderer. Read-only, no scroll |
| M2 Scroll and cursor | Smooth scrolling through a large file, gutter, click to place caret |
| M3 Edit and save | Typing, selection, undo/redo, clipboard, IME, save. Usable plain-text editor |
| M4 Syntax highlighting | tree-sitter highlighting, themes, ligatures, system fonts, wrapping |
| M5 Workbench | File tree sidebar, tabs, splits, command palette, menus, decorations |
| zui v0.1.0 | zui usable for Linux apps, released as a Zig package: swala in its own repo, window controls, menus and dialogs, a multi-line text area, the API reviewed |
| zui v0.2.0 | What swala v0.1.0 needs from zui: app id, shipped notices |
| zui v0.4.0 | zui complete on Linux: desktop integration over D-Bus (portals, AT-SPI screen readers), several windows and native popups, actions, scripts beyond Latin, motion, styles and icons, the widgets productivity apps expect, every clipboard format, layout II, editing building blocks, a faster renderer. Heavy on purpose |
| zui v1.0 | zui ships apps on Linux, Windows and macOS, stable: the Win32 and Cocoa backends (window controls, input, IME, fonts, screen readers), packaging for each, every `ponytail:` shortcut decided, an API kept stable from here |

M1 to M5 were swala's milestones while it shared this repository; M6 (cross-platform) became zui v1.0. swala's own
plan lives in [forinda/swala](https://github.com/forinda/swala/milestones). Story ↔ milestone assignment lives on
GitHub ([milestones](https://github.com/forinda/z-ui/milestones)). Epics E0 to E6, E10 and E17 are done.

# Epics

## E0 — Project foundation `area:build`
- CI: `zig build test` on Linux, Windows, macOS (GitHub Actions)
- `zig build docs` step publishing autodoc to GitHub Pages
- Replace `zig init` scaffold with library + `examples/` layout
- Code style + doc-comment conventions in CONTRIBUTING

## E1 — Linux platform: Wayland from scratch `area:platform`
- Wayland wire protocol: connect to socket, message encode/decode, object ids
- Registry, `wl_compositor`, `xdg_wm_base`: open a window (xdg_toplevel)
- `wl_shm` buffers: present a CPU pixel buffer (shared memory, double buffering)
- Frame callbacks + event loop that idles at 0% CPU (poll with timeout)
- Pointer input: motion, buttons, axis/precise scroll
- Keyboard input: keymap parsing (XKB text format, minimal), key repeat, modifiers
- Resize, close, HiDPI (`wl_output` scale, fractional-scale-v1)
- Cursor shapes (cursor-shape-v1 or themed cursor fallback)
- Clipboard (`wl_data_device`) copy/paste text
- IME via `text-input-v3`
- Client-side decorations (title bar drawn by us) or `xdg-decoration`

## E2 — Software renderer `area:render`
- Pixel buffer type, premultiplied alpha, sRGB-correct blending
- Draw list: rect, rounded rect, border, line, image, glyph, clip push/pop
- Scanline coverage rasterizer (shared with font engine)
- Anti-aliased rounded rects and borders
- Box shadow (approximate blur)
- Image blit with scaling
- Dirty-rectangle tracking (redraw only changed regions)
- Golden-image test harness (render to buffer, compare PNG)

## E3 — Font engine `area:font`
- OpenType table directory parser (`head`, `hhea`, `maxp`, `cmap`, `hmtx`)
- `glyf`/`loca` TrueType outlines (quadratic, composite glyphs)
- Outline rasterizer to coverage bitmap (via E2 rasterizer), subpixel x offsets
- Glyph cache keyed by (font, glyph, size, subpixel)
- Kerning: `kern` table and GPOS pair adjustment
- Ligatures: GSUB (ligatures, contextual alternates, code ligatures `=>`, `!=`)
- CFF/CFF2 outlines (OTF fonts)
- Font discovery on Linux (scan font dirs, parse names), fallback chain
- Bundled default fonts (mono + sans, OFL licensed)

## E4 — Text layout `area:text`
- UTF-8 decode/iterate, grapheme cluster segmentation (UAX #29 tables)
- Shaped run cache (per line/string)
- Line breaking and wrapping (UAX #14)
- Bidirectional text (UAX #9): levels, reordering, carets and selections
- Hit testing: x ↔ cluster, caret positions, selection rects
- Text measurement API for layout

## E5 — UI core `area:core`
- Frame loop: input → build → layout → draw list → render → present
- Stable widget IDs (`@src()` + key) and persistent state store
- Per-frame arena allocation
- Layout engine: flex row/column, gap, padding, fixed/fit/grow/min/max, align
- Scroll containers and clipping
- Floating layers: popups, tooltips, menus (z-order)
- Input routing, hover/active/focus, keyboard focus navigation
- Theme tokens (colours, spacing, radii, fonts); dark/light
- Redraw requests from other threads (wake the loop)

## E6 — Widgets `area:widgets`
- Label, icon, image, spacer, separator
- Button, icon button, checkbox, toggle, radio, slider, progress
- Single-line text input (selection, clipboard, IME)
- Scrollbar, scroll view
- Split pane (resizable), tabs, panel, status bar
- Virtualized list and tree view
- Dropdown/select, context menu, menu bar, modal, tooltip
- Command palette (fuzzy filter)

E7 (code editor view) moved to swala with the editor.

## E8 — Windows platform `area:platform`
- Win32 window + message loop, GDI DIB present
- Keyboard/mouse/scroll, DPI awareness (per-monitor v2)
- Clipboard, cursors, IME (IMM32 or TSF)
- Font discovery (`C:\Windows\Fonts`)
- Waking the loop and the debug server's transport on Windows

## E9 — macOS platform `area:platform`
- Objective-C runtime bindings from Zig (`objc_msgSend`, classes, selectors)
- NSApplication/NSWindow/NSView, present via CGImage/CALayer
- Input, Retina scale, clipboard, cursors, `NSTextInputClient` IME
- Menu bar, app bundle build step
- Font discovery (`/System/Library/Fonts`)
- Waking the loop and the debug server's transport on macOS

## E10 — Docs and examples `area:docs`
- Getting started guide
- "How it works" note per layer (Wayland, rasterizer, font engine, layout)
- Example gallery (hello, widgets demo, mini editor)

## E12 — Accessibility `area:a11y`
- D-Bus client from scratch (shared with E23)
- Semantic tree completeness: states, roles, actions, relations
- Tree changes as events (a diff per frame)
- AT-SPI bridge (Linux, zui v0.4.0); UI Automation (Windows) and NSAccessibility (macOS) in zui v1.0

## E14 — Packaging and releases `area:build`
- AppImage (and a Flatpak manifest), .zip and MSIX, .app bundle and .dmg, each a build step

## E18 — Media and documents `area:render`
- Done: vector paths, inflate, PNG, JPEG, GIF and animation, SVG, PDF
- Image and PDF viewer widgets; images drawn through any transform

## E20 — Performance: speed everywhere
Speed is a consideration in every epic; this one gives it numbers. Each part gets a benchmark and a budget.
- Benchmark harness: `zig build bench`, results as JSON
- Budgets in CI: a change slower than `main` fails
- Startup to first frame
- Frame time while typing and scrolling, at 4K, on big files
- Numbers readable from outside (debug server `stats`)
- zui's own benchmarks in CI (swala keeps the editor's)
- Faster software rendering: SIMD blending, rows across threads, cached downscales, fractional clips

E21 (Git) moved to swala with the editor.

## E22 — Deliberate shortcuts
Every `ponytail:` comment, one story per layer: lifted, or kept on purpose with a note, before zui v1.0.

## E23 — Desktop integration `area:platform` (zui v0.4.0)
Through D-Bus (our own client) and xdg-desktop-portal.
- Settings portal: color scheme, accent, contrast, reduced motion, followed live
- File chooser: open, save, choose a folder
- Notifications with actions; open a link or file in its default app
- Single instance; inhibit sleep and idle; tray icon with a menu

## E24 — App framework `area:core` (zui v0.4.0)
- Several windows; native popups (xdg_popup); the app can refuse a close
- Window constraints and saved state
- The app's own timers, fds and async results in the frame loop
- Actions: one command for menu, toolbar, palette and shortcut
- Settings and data paths; faster startup; distinct errors when the window can't open

## E25 — Text for every script, richer fonts `area:text` `area:font`
- Script runs (UAX #24); GPOS marks and cursive attachment; the Arabic shaper (zui v0.4.0)
- Colour emoji (CBDT, COLRv0); bundled bold and italic; text contrast and light hinting (zui v0.4.0)
- Variable fonts; Indic and the Universal Shaping Engine; COLRv1 (zui v0.10.0)

## E26 — Motion `area:core` `area:widgets` (zui v0.4.0)
- Animated values (tween, spring, easing); reduced motion; transitions on existing widgets; spinner and progress ring

## E27 — Styling, icons and themes `area:widgets` (zui v0.4.0)
- Per-widget styles and scoped themes; the system accent and high contrast
- Icons: Lucide bundled, any Iconify set generated into Zig at build time
- Arrow-key focus groups

## E28 — Widgets II `area:widgets` (zui v0.4.0)
- Text field undo and password mode; rich label with links; expander; toolbar; info bar; badge and segmented control
- Filtering combobox; form fields; preference rows and about dialog; color and date pickers
- Menus that scroll; tabs that overflow, close and reorder

## E30 — Clipboard and drag-and-drop `area:platform` (zui v0.4.0)
- Several MIME types, HTML and images; primary selection; dragging out to other apps

## E32 — Layout II `area:core` (zui v0.4.0)
- Flex wrap, percentages, grow weights, stretch; a grid layout; examples built on the layout engine

## E34 — Editing building blocks `area:widgets` `area:text` (zui v0.4.0)
- Styled spans, a gutter, a find bar, folding and several carets in the text area: general pieces for any app that edits long text

## Later (epics opened, not scheduled)
- E11 GPU renderer (Vulkan/Metal/D3D) `area:render`: a design spike first
- E13 WebAssembly target `area:platform`: a design spike first
- E29 Docking and workspaces `area:widgets`
- E31 Languages and locales `area:text` `area:core`
- E33 Media II: color profiles, WebP/BMP/ICO, fuller SVG and PDF `area:render`
- E35 Touch, tablet and pen `area:platform`

X11 is E39 ([#750](https://github.com/forinda/z-ui/issues/750), zui v0.13.0): the backend is built ([X11](/how-it-works/x11)), its remaining stories open. E15, E16, E19 and E21 are swala's.

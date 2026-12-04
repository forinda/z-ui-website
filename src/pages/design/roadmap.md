---
title: "Roadmap"
description: "How the work is planned: milestones (vertical slices of the editor) and epics (layers), with the stories in each."
group: "Decisions and plan"
order: 2
---

# Roadmap

Work is planned in **milestones** (vertical slices of the editor) and
**epics** (layers). Epics are GitHub issues labelled `epic`; stories are
sub-issues labelled `story` + an area label. Each story belongs to one
epic and one milestone. `area:editor` is editor code; every other area is
`zui` framework code.

## Milestones

| Milestone | Done when |
|-----------|-----------|
| M1 Show a file | Wayland window renders a text file with our font engine and software renderer. Read-only, no scroll |
| M2 Scroll and cursor | Smooth scrolling through a large file, gutter, click to place caret |
| M3 Edit and save | Typing, selection, undo/redo, clipboard, IME, save. Usable plain-text editor |
| M4 Syntax highlighting | tree-sitter highlighting, themes, ligatures, system fonts, wrapping |
| M5 Workbench | File tree sidebar, tabs, splits, command palette, menus, decorations |
| zui v0.1.0 | zui usable for Linux apps, released as a Zig package: swala in its own repo, window controls, menus and dialogs, a multi-line text area, the API reviewed |
| zui v1.0 | zui ships apps on Linux, Windows and macOS: the Win32 and Cocoa backends, multiple windows, screen readers, a stable API |

M1 to M5 were swala's milestones while it shared this repository; M6 (cross-platform) became zui v1.0. swala's own
plan lives in [forinda/swala](https://github.com/forinda/swala/milestones). Story ↔ milestone assignment lives on
GitHub (milestone pages).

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

## E7 — Code editor view `area:editor`
- Rope text buffer with line index and snapshots
- Virtualized line rendering, gutter with line numbers
- Cursor, selection, multi-cursor, undo/redo
- Keybinding/command system with chords
- tree-sitter integration: incremental parse + highlighting
- Decorations: squiggles, inline hints, highlights

## E8 — Windows platform `area:platform`
- Win32 window + message loop, GDI DIB present
- Keyboard/mouse/scroll, DPI awareness (per-monitor v2)
- Clipboard, cursors, IME (IMM32 or TSF)
- Font discovery (`C:\Windows\Fonts`)

## E9 — macOS platform `area:platform`
- Objective-C runtime bindings from Zig (`objc_msgSend`, classes, selectors)
- NSApplication/NSWindow/NSView, present via CGImage/CALayer
- Input, Retina scale, clipboard, cursors, `NSTextInputClient` IME
- Menu bar, app bundle build step
- Font discovery (`/System/Library/Fonts`)

## E10 — Docs and examples `area:docs`
- Getting started guide
- "How it works" note per layer (Wayland, rasterizer, font engine, layout)
- Example gallery (hello, widgets demo, mini editor)

## E20 — Performance: speed everywhere
Speed is a consideration in every epic; this one gives it numbers. Each part gets a benchmark and a budget.
- Benchmark harness: `zig build bench`, results as JSON
- Budgets in CI: a change slower than `main` fails
- Startup to first frame
- Frame time while typing and scrolling, at 4K, on big files
- Numbers readable from outside (debug server `stats`)

## E21 — Git, from scratch `area:editor`
swala reads repositories itself (no libgit2) and must not lose to the `git` CLI on a big repository.
- Repository reader: refs, loose objects, packfiles, the index
- Status: index against the working tree, untracked files through the project search's walk
- Diff engine: Myers and histogram, word diffs
- Gutter marks for changes since HEAD, live as you type
- Diff view, inline and side by side
- Later: staging hunks, blame

## Later (epics opened, not scheduled)
- E11 GPU renderer (Vulkan/Metal/D3D) `area:render`
- E12 Accessibility (AT-SPI, UIA, NSAccessibility) `area:a11y`
- E13 WebAssembly target `area:platform`
- E15 AI editing and agent harness `area:editor`
- E17 Debugging and agent access (semantic tree, headless backend, debug server / MCP) `area:debug`, stories scheduled in M2–M3
- E16 Real-time collaboration `area:editor`
- E14 Packaging and releases (AppImage, .zip/MSIX, .app/.dmg) `area:build`

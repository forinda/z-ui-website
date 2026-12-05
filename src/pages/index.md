---
title: "z-ui"
description: "A lean, composable, cross-platform desktop UI framework in Zig, built from the ground up, and swala, the code editor built on it."
---

# z-ui

<svg class="hero-mark" xmlns="http://www.w3.org/2000/svg" viewBox="4 4 56 56" width="96" height="96" aria-hidden="true"><path d="M6 12 L54 8 L54 15 L36 30 L44 30 L20 49 L58 52 L10 57 L10 50 L28 35 L20 35 L42 17 L6 16 Z" fill="currentColor" stroke="currentColor" stroke-width="0.6"/></svg>

A lean, composable, cross-platform desktop UI framework in Zig, built from the ground up, driven by **swala**, a
code editor built on top of it.

::: warning Pre-1.0
zui v0.1.0 is out: usable for apps on Linux (Wayland), with Windows and macOS coming in v1.0. The API can still change
between 0.x releases. See [where it stands](/design/features). Progress is tracked
in the [milestones](https://github.com/forinda/z-ui/milestones) and [issues](https://github.com/forinda/z-ui/issues).
:::

## Why

Editors like VS Code are great but heavy (Electron). z-ui aims to be the foundation for fast, compact desktop apps,
first target a code editor, without a browser engine underneath.

Everything is written in Zig and talks directly to the OS:

- **Platform:** the Wayland wire protocol over a Unix socket (no libwayland), Win32, Cocoa via the Objective-C runtime.
- **Rendering:** a software rasterizer first, GPU backends later.
- **Text:** its own font engine: TrueType and OpenType parsing, rasterization, kerning, ligatures.
- **UI:** an immediate-style API, state kept by stable ID, flexbox-like layout.

## Two parts

- **zui** ([forinda/z-ui](https://github.com/forinda/z-ui)) is the framework, a Zig package any app can use.
- **swala** ([forinda/swala](https://github.com/forinda/swala)) is the editor, the product that drives the framework.
  It builds on zui as a package, like any app.

## Try it

z-ui needs Zig 0.17 and nothing else: no other tools, no system libraries.

```sh
git clone https://github.com/forinda/z-ui
cd z-ui
zig build test   # all tests
zig build hello  # a first app (also: todo, widgets)
```

[Getting started →](/guide/getting-started)

## The docs

- **[Guide](/guide/getting-started)**: [getting started](/guide/getting-started), [contributing](/guide/contributing),
  [code style](/guide/code-style) and [writing docs](/guide/writing-docs).
- **[Design](/design)**: what z-ui is for, the decisions and why, the [roadmap](/design/roadmap), and
  [features](/design/features): where the project stands and what's still missing for general apps.
- **[How it works](/how-it-works)**: one page per layer, bottom up: [Wayland](/how-it-works/wayland), the
  [renderer](/how-it-works/renderer), the [font engine](/how-it-works/font-engine),
  [text and frames](/how-it-works/text-and-frames), then swala's [editor core](/how-it-works/editor-core) and the
  [debug server](/how-it-works/debug-server).

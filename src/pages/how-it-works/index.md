---
title: "Overview"
description: "zui's layers, bottom up, and swala's editor: the highlights of each, what they support, and their limits."
group: "Layers"
order: 1
---

# How it works

zui is built from scratch in layers, each on the one below. One page per layer, bottom up:

1. [Wayland](/how-it-works/wayland): the window, keyboard, clipboard and input methods, without libwayland.
   [X11](/how-it-works/x11) beside it: the same on an X server when there's no Wayland, without libX11 or libxcb.
   [Windows](/how-it-works/windows) beside them: a Win32 window, its messages as the same events.
   [D-Bus](/how-it-works/dbus) beside it: the desktop's services (screen readers, portals), without libdbus.
   [Screen readers](/how-it-works/screen-readers) on it: the semantic tree to Orca over AT-SPI.
2. [Renderer](/how-it-works/renderer): draw lists to pixels on the CPU, blended in linear light.
3. [Font engine](/how-it-works/font-engine): TrueType and OpenType fonts, kerning, ligatures, system fonts and
   fallback, without FreeType.
4. [Text and frames](/how-it-works/text-and-frames): Unicode text (segmentation, line breaks, bidi) and the
   immediate-mode frame, layout, theme and semantic tree.
5. [Widgets](/how-it-works/widgets): plain functions, from labels to split panes and tabs.

swala, the editor, has its own site: its [editor core](https://swala.forinda.org/how-it-works/editor-core) (huge
files, edits as operations, undo per author, commands) and its
[regex engine](https://swala.forinda.org/how-it-works/regex) (linear in time, Unicode-aware).

Tools:

- [Debug server](/how-it-works/debug-server): drive a running app over a socket, from the `zui` command line, or from an agent over MCP.

These pages give the highlights. For the API, see the [zui reference](https://forinda.github.io/z-ui/), generated
from the code. Decisions and their reasons are in [Design](/how-it-works/design); what comes next is in
[Roadmap](/how-it-works/design/roadmap).

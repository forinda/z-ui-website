---
title: "Overview"
description: "The layers of zui, bottom up, one note each, written to be read next to the code."
group: "Layers"
order: 1
---

# How it works

One note per layer, written to be read next to the code. Bottom up:

1. [Wayland](/how-it-works/wayland): the window, without libwayland. Wire format, objects, shared-memory buffers, frame
   callbacks, HiDPI.
2. [Renderer](/how-it-works/renderer): draw list to pixels. Premultiplied ARGB, blending in linear light, the coverage
   rasterizer, clipping, golden-image tests.
3. [Font engine](/how-it-works/font-engine): TrueType/OpenType tables, cmap, glyf outlines, glyph rasterizing and cache, system
   font discovery and fallback.
4. [Text and frames](/how-it-works/text-and-frames): UTF-8, grapheme clusters, measuring and drawing text, the per-frame arena
   and the frame loop, layout (rows and columns), and swala as the worked example.
5. [Widgets](/how-it-works/widgets): plain functions drawing into a rect; input, focus and keys; controls, the text
   field, layers and popups, split panes and tabs.
6. [Editor core](/how-it-works/editor-core): swala's model without a window. The rope, edits as operations, anchors, undo per
   author, selections, commands.
7. [Debug server](/how-it-works/debug-server): driving a running app over a Unix socket: screenshots, the semantic tree,
   injected input.

Decisions and their reasons are in [Design](/design); what comes next is in [Roadmap](/design/roadmap).
Each note lists the layer's deliberate limits (`ponytail:` comments in the code).

---
title: "How it works"
description: "The layers of zui, bottom up: Wayland, the renderer, the font engine, text and frames, swala's editor core and the debug server."
group: "How it works"
order: 1
---

# How it works

zui is built in layers, each small enough to read in an afternoon. Widgets and layout produce a flat **draw list**;
renderers consume it. Nothing above the renderer touches pixels.

```text
app code
  └─ widgets        (plain functions)
      └─ ui core    (frame, IDs, state store, input routing, focus, layout, theme)
          ├─ text   (UTF-8, segmentation, line layout, hit testing)
          │   └─ font (TrueType/OpenType parse, rasterize, shape, glyph cache)
          └─ draw list (rects, rounded rects, glyphs, images, clips)
              └─ renderer: software (now) | GPU (later)
                  └─ platform: wayland | win32 | cocoa  (window, input, IME, clipboard, present)
```

## The layers

1. **Wayland:** the window, without libwayland. Wire format, objects, shared-memory buffers, frame callbacks, HiDPI.
2. **Renderer:** draw list to pixels. Premultiplied ARGB, blending in linear light, the coverage rasterizer,
   clipping, golden-image tests.
3. **Font engine:** TrueType/OpenType tables, cmap, glyf outlines, glyph rasterizing and cache, system font discovery
   and fallback.
4. **Text and frames:** UTF-8, grapheme clusters, measuring and drawing text, the per-frame arena and the frame loop,
   layout (rows and columns), and swala as the worked example.
5. **Editor core:** swala's model without a window. The rope, edits as operations, anchors, undo per author,
   selections, commands.
6. **Debug server:** driving a running app over a Unix socket: screenshots, the semantic tree, injected input.

::: tip Coming to this site
Each layer gets its own page here. Until then, the notes live beside the code in
[docs/how-it-works](https://github.com/forinda/z-ui/tree/main/docs/how-it-works), with the decisions and their reasons
in [design.md](https://github.com/forinda/z-ui/blob/main/docs/design.md) and what comes next in
[roadmap.md](https://github.com/forinda/z-ui/blob/main/docs/roadmap.md).
:::

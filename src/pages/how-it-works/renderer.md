---
title: "Renderer"
description: "zui's software renderer: how a frame becomes pixels, without a GPU or graphics library, and what it draws."
group: "Layers"
order: 4
---

# Renderer

zui draws every frame on the CPU, with a renderer of its own. Widgets never touch pixels: they produce a flat **draw
list** of commands, and the renderer turns that list into pixels. A GPU renderer can later consume the same list.

## What it draws

- Rectangles with a different radius at each corner, borders, soft shadows, and lines.
- Images, scaled into a rectangle.
- Vector paths: lines, curves and arcs, filled or stroked, in a color or a gradient, through any transform (what SVG
  and PDF pages are drawn with).
- Glyphs from the [font engine](/how-it-works/font-engine), cached once rasterized.
- Clipping, nested; groups drawn on a layer of their own and put back through a clip path at an opacity (SVG's
  clip-path and group opacity).

## Highlights

- **Correct blending.** Colours are blended in linear light, not as raw sRGB values, so anti-aliased edges and text
  keep their weight on light and dark backgrounds alike.
- **Images scaled smoothly.** Scaled images mix their pixels in linear light; shrunk past 2×, each screen pixel
  averages every image pixel it covers, so thumbnails don't shimmer or skip detail.
- **Anti-aliased shapes.** Every outline goes through one coverage rasterizer, the method fast font renderers use.
- **Paths stay smooth at any size.** Curves are cut into lines just fine enough for the scale they're drawn at; strokes
  become polygons with their joins and caps, filled by the non-zero or even-odd rule; gradients are worked out per
  pixel.
- **Only what changed.** Two frames' draw lists are compared, and only the damaged areas are redrawn and sent to the
  compositor: up to four rectangles, so a caret blinking at the top and a clock ticking at the bottom redraw two small
  areas, not everything between them. Areas that overlap or nearly touch are merged.
- **Fast at 4K.** Big rounded rectangles and borders fill their straight parts directly and anti-alias only their
  corners; text far outside the redrawn area is skipped. In a 3840x2160 window, typing in a 400-line text area beside a
  100,000-row list takes about 1.3 ms a frame, scrolling the list 5 ms, scrolling the text 9 ms (release build).
- **Golden-image tests.** Widgets and shapes are drawn and compared pixel for pixel with PNGs kept in the repository,
  in dark and light themes.

## Further reading

- Raph Levien, [Inside the fastest font renderer in the world](https://medium.com/@raphlinus/inside-the-fastest-font-renderer-in-the-world-75ae5270c445):
  the rasterizer this one follows.
- [sRGB transfer function](https://en.wikipedia.org/wiki/SRGB#Transfer_function_(%22gamma%22)).

## Limits

- CPU only; a GPU renderer is planned.
- Draw commands are lined up from both ends, so commands added or removed in one place (a typed letter) damage only
  themselves; changes in two far-apart places of the list damage everything between them.
- Clip edges are whole pixels, not anti-aliased (a group's clip path is anti-aliased). A group's layer is the size of
  its rectangle, allocated each time it is drawn.
- A stroke is drawn as overlapping pieces, so pixels on the edge where a join meets its line are a little heavier in a
  translucent stroke. A path that would take over a million points (a curve scaled far past any screen, dashes too fine
  for their length) is left out.
- Images shrunk past 2× average every pixel they cover, each time they are drawn: a large image drawn small costs its
  whole size per redraw (no mip chain yet). PNG, JPEG and GIF (animated too) are the image formats decoded so far, and SVG the vector one.

API: [zui reference](https://forinda.github.io/z-ui/).

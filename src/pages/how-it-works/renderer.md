---
title: "Renderer"
description: "zui's software renderer: how a frame becomes pixels, without a GPU or graphics library, and what it draws."
group: "Layers"
order: 5
---

# Renderer

zui draws every frame on the CPU, with a renderer of its own. Widgets never touch pixels: they produce a flat **draw
list** of commands, and the renderer turns that list into pixels. A GPU renderer can later consume the same list.

## What it draws

- Rectangles with a different radius at each corner, borders, soft shadows, and lines.
- Images, scaled into a rectangle, or through a transform: turned and sheared, each pixel of the turned shape read
  through the transform's inverse with the same filtering, its edges anti-aliased (`transform` on the `image` command;
  on main for [zui v0.9.0](https://github.com/forinda/z-ui/milestone/13), not in a release yet:
  [#382](https://github.com/forinda/z-ui/issues/382)). PDF images use it.
- Vector paths: lines, curves and arcs, filled or stroked, in a color or a gradient, through any transform (what SVG
  and PDF pages are drawn with).
- Glyphs from the [font engine](/how-it-works/font-engine), cached once rasterized.
- Clipping, nested, its edges anti-aliased where they fall between pixels ([soft clip edges](#soft-clip-edges));
  groups drawn on a layer of their own and put back through a clip path at an opacity (SVG's
  clip-path and group opacity), through a luminance mask (SVG's mask: drawn first on a layer of its own) and
  through filter effects: Gaussian blur, offset, flood, drop shadow, merge and composite, in linear light, over the
  group's whole rectangle (on main for [zui v0.11.0](https://github.com/forinda/z-ui/milestone/15), not in a release
  yet: [#450](https://github.com/forinda/z-ui/issues/450)). A group can also take an alpha mask and a blend mode
  (multiply, screen, overlay, darken, lighten, color dodge and burn, hard and soft light, difference, exclusion, hue,
  saturation, color, luminosity: PDF's and CSS's): the mode mixes the group with what is beneath it in plain sRGB
  values, as PDF viewers and browsers do, and the result is then put back in linear light, so a translucent group
  comes out a little lighter than in viewers that composite in sRGB
  ([#451](https://github.com/forinda/z-ui/issues/451), not in a release yet).

## Highlights

- **Correct blending.** Colours are blended in linear light, not as raw sRGB values, so anti-aliased edges keep
  their weight on light and dark backgrounds alike. Text gets a correction of its own:
  [text contrast and gamma](#text-contrast-and-gamma).
- **Images scaled smoothly.** Scaled images mix their pixels in linear light; shrunk past 2×, each screen pixel
  averages every image pixel it covers, so thumbnails don't shimmer or skip detail. The average is worked out once
  and kept ([the image cache](#the-image-cache)), so redrawing a big image small costs a hash of its pixels and a
  copy; a new size, or an image over the cache's budget, is averaged again.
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
- **Rows across threads, 8 pixels at a time.** A frame is split into bands of rows drawn at once on several
  threads, and runs of pixels are blended 8 at a time with SIMD; the pixels are the same, bit for bit
  ([threads and SIMD](#threads-and-simd)). A full 1280×800 frame of the widgets example draws in about 0.2 ms
  instead of 0.75.
- **Golden-image tests.** Widgets and shapes are drawn and compared pixel for pixel with PNGs kept in the repository,
  in dark and light themes.

## Soft clip edges

At a fractional scale (1.25, 1.5) a widget's logical edges land between device pixels, and so do the clips of
lists, fields and labels; content scrolled by part of a pixel too. A clip that cut there to whole pixels would put
an edge a pixel off and drop or keep a whole row of what it cuts. Instead, the pixel an edge crosses gets as much of
what's drawn as the clip covers of it, the way a shape's edge is anti-aliased:

- A `push_clip` whose edges are whole pixels (within 1/512 px) is a plain clip: drawing goes into a sub-view of the
  bitmap, as before, the same pixels.
- Otherwise drawing goes into every pixel the clip touches. The pixels around its edge are saved first, and at the
  `pop_clip` each is mixed back toward what it held, in linear light, keeping the clip's coverage of that pixel of
  what was drawn: a coverage mask, applied once, at the edges only. Inside, nothing changes, so text and shapes
  are drawn exactly as without the clip.
- Nested clips sharing an edge (a list's clip inside a panel's) cover it once: each mixes back only the share of the
  pixel beyond what the clip around it covers.
- When only part of the window is redrawn and a clip's fractional edges are outside that part, the clip is a plain
  one there.
- Damage covers the pixels a fractional edge crosses, and a clip moved within a pixel is a change.

The cost is a few pixels per clip: the edge saved and mixed back, no layer. In the widgets example at 1.25 (1500×1000,
84 fractional clips in the Table tab) a full redraw takes about 10 ms before and after, the same within the noise
(release build).

## Threads and SIMD

A frame's area is cut into bands of rows, two per thread at least, one thread per core up to 8. A big window gets more
bands, each no bigger than a core's L2 cache (128K pixels, 512 KiB), up to 64: threads drawing bands too big for their
caches wait on memory together, and a 4K window drew barely faster on 8 threads than on 4. Each thread takes the next
band nobody has started, so a thread held up by another program leaves its second band to the others; the thread
that asked for the frame draws bands too, and waits only for the bands under way when it runs out.

Each band is drawn as the whole frame would draw it there, so the result doesn't depend on where the bands fall:

- Every command keeps its whole clip for its geometry. A shape is anti-aliased on the same canvas it would have
  drawn whole, its coverage summed from its top in the same order, so a band gets the very same edge pixels; a
  clip's soft edges are where they'd be; a group's layer holds the band's rows of it. Only pixel writes stay in the
  band, so no two threads touch the same pixel.
- Glyph masks are looked up, and rasterized if missing, before the threads start; the threads then only read the
  glyph cache. A frame whose glyphs don't all fit the cache's budget is drawn on one thread.
- Each band reads only its own commands: before the threads start, every command is put in the bands its pixels may
  fall in (its bounds, as damage tracking finds them; a glyph by its mask as drawn), and every clip and group in all
  of them, in order. A glyph outside a band's rows is skipped before anything is looked at. A terminal's full window
  of cells, some 75,000 glyphs at 4K, is read once, not once per band.
- Square-cornered rectangles and borders with edges between pixels (a PDF page, rectangles at a fractional scale)
  are anti-aliased without a canvas at all, from their few edge cells per row, summed in the same order as the
  rasterizer: the same pixels, without its memory.

Blending a run of pixels (a glyph's mask, a shape's coverage, a translucent fill) goes 8 pixels at a time in Zig
vectors (`@Vector`), with the same integer arithmetic as one at a time. Lanes over a translucent pixel go one at a
time, as before.

`Ui.run` draws with threads from its `std.Io`; set `ui.render_threads.count` to choose how many (1: the frame
loop's thread alone). Small areas (a blinking caret), one core, or a single-threaded build draw on one thread. Tests
draw on one thread unless they turn threads on, and check that every band split gives the same bitmap.

| Benchmark (1280×800 unless said) | Before | One thread | Threads (8) |
|---|---|---|---|
| `render_widgets` | 0.75 ms | 0.70 ms | 0.21 ms |
| `render_widgets_2x` (2560×1600) | 1.0 ms | 0.96 ms | 0.27 ms |
| `render_svg` (1024×1024) | 19 ms | 18 ms | 4.2 ms |
| `render_pdf` (1024×1024) | 10 ms | 6.2 ms | 3.7 ms |
| `render_image_down` (before the [image cache](#the-image-cache)) | 3.0 ms | 3.0 ms | 0.76 ms |

The fastest of ten samples, on an AMD Ryzen 5 5600G (6 cores, 12 threads; zui draws on 8, its `max_threads`), Linux, release build ([Performance](/how-it-works/performance)).
On one thread SIMD saves a few percent; the PDF page is faster for its page-sized rectangle drawn without a canvas.

## The image cache

An image shrunk past 2× is drawn by averaging every image pixel each screen pixel covers, which reads the whole image.
`Ui.images` (an `ImageCache`) keeps the result: the screen pixels themselves, worked out by the same arithmetic, so a
cached image draws bit for bit as an averaged one, at the cost of a copy.

- **Found by memory and place.** An entry is found by the image's pixels (their address, width and height) and where
  its rectangle falls: its width and height and the fractions of its x and y. An image moved by whole pixels
  (scrolled) is found again; each pixel's average depends only on those.
- **Checked every draw.** The pixels are hashed each time the image is drawn (as the damage tracker already does), so
  an image rebuilt in the same memory is averaged again, never drawn stale.
- **Kept on the second sighting.** An image is averaged into the cache the second time it is drawn unchanged, so one
  that changes every frame (a video, an animation) is never kept: it is averaged on every draw, as without the cache,
  plus the hash.
- **Bounded.** The cache holds at most 16 MiB of pixels (`ui.images.budget`): the least recently drawn entries make
  room, those the current frame uses are spared, and an image bigger than the whole budget is averaged each time
  instead. After each frame shown, entries for images that frame doesn't draw are dropped. Its entries, bytes,
  budget, hits and misses are in `Ui.stats` (`caches.images`), which the debug server's `stats` answers.
- **Safe on threads.** Images are looked up, and averaged on a miss, before a render's threads start; the threads
  only read the cached pixels, as they read glyph masks.

Why not a mip chain: averages of averages (each level half the last) only approximate the average at the size drawn,
and would change the pixels. The cache keeps one size: an image whose size changes every frame (a zoom animation) is
averaged every frame, as before.

| Benchmark | Before | After |
|---|---|---|
| `render_image_down` (an 800×600 photo at 200×150, from the cache) | 0.77 ms | 0.10 ms |
| the same image changing every frame (never cached: hashed and averaged) | 0.77 ms | 0.85 ms |

The fastest of ten samples, AMD Ryzen 5 5600G, Linux, release build, on threads. What's left of a cached draw is
mostly the hash of the 800×600 pixels.

## Text contrast and gamma

Linear light is right for shapes but not for text. Eyes judge a stem by how light its pixels look, which is closer to
sRGB-encoded values than to linear light. So a pixel half covered by a dark glyph on a light background comes out too
light, and dark-on-light text looks thin and grey, while light-on-dark text looks heavy. Measured on Inter at small
sizes, the light theme's text carried only about 60% of the dark theme's ink.

zui corrects glyphs the way Skia does with its preblend tables
([`SkMaskGamma`](https://skia.googlesource.com/skia/+/main/src/core/SkMaskGamma.cpp)), with
[DirectWrite's](https://learn.microsoft.com/windows/win32/api/dwrite/nf-dwrite-idwritefactory-createcustomrenderingparams)
grayscale defaults: **contrast 1**, **gamma 1.8**.

- **A table per text luminance.** The text colour's luminance picks one of **8 buckets**, each with a 256-entry table
  built for that luminance over its opposite (the background isn't known when the table is built). Contrast thickens
  partial coverage for dark text; gamma mixes it in a space flatter than linear light.
- **One lookup per pixel.** Each glyph pixel's coverage goes through the table before the usual linear-light blend.
  Full and empty coverage stay put; only the edges of stems move.
- **Glyphs only.** Shapes, paths and images keep exact linear-light blending.

Ink of dark-on-light text over light-on-dark text (bundled Inter, the light and dark themes' text on their
surfaces; 1 is the same weight):

| Size | Before | After |
|---|---|---|
| 11 px | 0.617 | 0.976 |
| 12 px | 0.599 | 0.974 |
| 13 px | 0.649 | 0.976 |
| 14 px | 0.646 | 0.976 |

An app tunes it, or turns it off for plain linear light, on the glyph cache:

```zig
ui.glyphs.contrast = zui.TextContrast.init(.{ .contrast = 0.5, .gamma = 2 });
ui.glyphs.contrast = .off;
```

Build the tables once when the settings change, not per frame; the change shows where the window is drawn next.
[TextContrast.zig](https://github.com/forinda/z-ui/blob/main/src/ui/render/TextContrast.zig) has the details.

## Further reading

- Raph Levien, [Inside the fastest font renderer in the world](https://medium.com/@raphlinus/inside-the-fastest-font-renderer-in-the-world-75ae5270c445):
  the rasterizer this one follows.
- Skia, [SkMaskGamma.cpp](https://skia.googlesource.com/skia/+/main/src/core/SkMaskGamma.cpp) and Microsoft,
  [DirectWrite rendering parameters](https://learn.microsoft.com/windows/win32/api/dwrite/nf-dwrite-idwritefactory-createcustomrenderingparams):
  the text contrast and gamma zui follows.
- [sRGB transfer function](https://en.wikipedia.org/wiki/SRGB#Transfer_function_(%22gamma%22)).

## Limits

- CPU only; a GPU renderer is planned.
- A shape taller than a band is rasterized from its top in every band it reaches, so the bands get its exact
  coverage: a page-high path costs up to half as many canvases as there are bands, in time and memory. Square
  rectangles skip this. A path's flattening still allocates, through one lock shared by the threads, so a page of
  thousands of small paths scales less well than a UI frame.
- Text contrast guesses the background as the text colour's opposite and rounds the text colour to one of 8
  luminances, so weights match only approximately: within about 3% as measured for Inter at 11–14 px in the two
  preset themes (the table above), not for every pair of colours. Hinting is vertical only, the x-height snapped:
  [light autohinting](/how-it-works/font-engine#light-autohinting).
- Draw commands are lined up from both ends, so commands added or removed in one place (a typed letter) damage only
  themselves; changes in two far-apart places of the list damage everything between them.
- Clips are rectangles; a group's rectangle still rounds to whole pixels (its clip path is anti-aliased). Clip
  edges are mixed back once the clip pops, so a pixel where two edges of different clips meet is a step of rounding
  off the exact coverage. A group's layer is the size of its rectangle, allocated each time it is drawn.
- A filter reads its whole layer (a blur reaches across bands), so a frame with a filter is drawn on one thread,
  and a change inside a filtered group repaints all of it. Offsets move by whole pixels. A blur of σ 2 or more is
  three box blurs, as the spec allows and browsers do.
- A stroke is drawn as overlapping pieces, so pixels on the edge where a join meets its line are a little heavier in a
  translucent stroke. A path that would take over a million points (a curve scaled far past any screen, dashes too fine
  for their length) is left out.
- Images shrunk past 2× are averaged once and kept ([the image cache](#the-image-cache)), at one size and place
  within a pixel: a zoom changing the size every frame averages every frame, and an image is hashed every time it's
  drawn. The first average of an image runs on one thread. Images through a transform are never cached: shrunk past 2×
  each pixel averages its footprint's bounds in the image (a box, not the turned square), every frame, and a sliver of
  the image touching none of a pixel's corners or its centre is left out. PNG, JPEG, GIF and WebP (animated too), BMP and ICO are the image formats
  decoded so far, and SVG the vector one.

API: [zui reference](https://forinda.github.io/z-ui/).

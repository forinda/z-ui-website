---
title: "Performance"
description: "How fast zui is, measured: the benchmarks, how to run them, the budgets CI holds them to, and today's numbers."
group: "Tools"
order: 2
---

# Performance

Speed is a goal everywhere in zui and swala, not only while typing (epic
[E20](https://github.com/forinda/z-ui/issues/305)). It starts with numbers anyone can reproduce: zui's own benchmarks, of the kit's layers, and swala's, of the
editor on top.

## zui's benchmarks

In [tools/bench](https://github.com/forinda/z-ui/tree/main/tools/bench), headless (no compositor needed):

```sh
zig build bench                                    # everything, about a minute after the build
zig build bench -- --area render                   # one area: build, render, text, layout, images, damage
zig build bench -- --filter widgets                # only names holding "widgets"
zig build bench -- --area render > before.jsonl    # numbers before a change...
zig build bench -- --area render --compare before.jsonl   # ...and after, side by side
zig build bench -- --check tools/bench/budgets.zon        # what CI runs
```

- **Always a release build** (`ReleaseFast`, zui and the examples too), whatever `-Doptimize` says.
- **One operation, timed over samples** (10, after 2 warm-ups; `--samples`, `--warmup`). An operation shorter than
  2 ms is repeated within a sample, so the clock's resolution doesn't swamp it; times are per operation, in ms.
- **Memory is counted** through `zui.stats.Counting` from the benchmark's setup on: the peak KiB in use and the
  allocations per operation. Unlike time, these are nearly exact: the same code gives the same numbers on any
  machine, but renders are split across threads (one per core, up to 8, as `Ui.run` does), so theirs move a
  little with the cores and the timing.
- **One JSON line per result** on stdout (`name`, `area`, `ms` (median), `min_ms`, `max_ms`, `spread`, `runs`,
  `peak_kb`, `allocs`), a table on stderr.
- **`--compare`** reads an earlier run's JSON and prints both runs' fastest samples, their ratio (under 1 is
  faster), the medians and the memory. The fastest sample is what's compared: on a desktop doing other things it
  moves least between runs (medians moved by up to 2× between two runs here; fastest samples mostly within 20%).
  For a small change, run each side a few times.
- **Tested small** in `zig build test`, which also checks that the budgets file names every benchmark and no other.

| Area | Benchmark | What |
|---|---|---|
| build | `build_<example>` | One frame of each example (hello, todo, widgets, form, signup) built at 1280×800, after the first: the app's `build`, widgets, layout, cached text runs, the draw list. |
| render | `render_<example>` | That frame drawn whole by the software renderer: every pixel, no damage. |
| render | `render_widgets_2x` | The widgets frame at 2560×1600, scale 2 (HiDPI). |
| render | `render_svg`, `render_pdf` | The SVG and PDF below drawn into 1024×1024. |
| build, render | `build_grid_*`, `render_grid_*` | A terminal's window of 14 px monospace cells, every one changing each frame: three kinds of color (16 named, 256 indexed, true color), a background on a quarter, every eighth bold, a few wide. At 1920×1080 (`_1080p`), 1920×1080 at scale 2 (`_1080p_2x`: 4K pixels, glyphs twice the size) and 3840×2160 (`_4k`), on every core and on one (`_4k_1t`). |
| render | `render_image_down` | An 800×600 photo drawn at a quarter of its size: averaged into the [image cache](/how-it-works/renderer#the-image-cache) during warm-up, then drawn from it. |
| damage | `damage_widgets` | The dirty rectangles between the widgets frame and a copy with one rect changed. |
| text | `shape_latin`, `shape_code` | A 16 KiB paragraph shaped in Inter; code in JetBrains Mono, ligatures on. |
| text | `wrap_latin` | The paragraph's run cut into lines 480 px wide. |
| layout | `layout_rows` | 1,000 rows of three boxes laid out from scratch, as a frame does. |
| images | `decode_png`, `decode_jpeg` | An 800×600 image (a Mandelbrot made with ffmpeg: zlib's PNG, baseline 4:2:0 JPEG). |
| images | `parse_svg` | 400 shapes: paths with curves and arcs, gradients, dashes, groups at an opacity. |
| images | `open_pdf` | A one-page PDF of 60 lines of text and paths: opened, its page run. |

### Budgets in CI

The CI job `bench` (ubuntu-latest) runs `--check tools/bench/budgets.zon` and fails past a budget; the results are
kept as an artifact, to compare against. Shared runners are slower than a desktop and noisy (other jobs share the
machine), so the budgets are set for that:

- **Time is held to the fastest sample, not the median.** Noise only ever adds time, so the fastest of ten samples
  is the steadiest number a loaded machine gives.
- **Time budgets are generous:** ten times the fastest of two runs on a desktop, at least 0.05 ms. They catch a step
  change (an O(n²), a cache that stopped hitting), not a few percent; smaller changes show with `--compare`.
- **Memory budgets are close:** the peak plus a quarter. Memory hardly depends on the machine (renders on threads
  move a little), so it gates without noise.
- **The budgets file stays in step:** a benchmark without a budget fails the check, and so does a budget for a
  benchmark that's gone. A change that moves a number past its budget on purpose changes the budget in the same pull
  request, with the numbers in it.

### zui's numbers

An AMD Ryzen 5 5600G, Linux, December 2026; the fastest sample of each, in ms:

| Benchmark | ms | Benchmark | ms |
|---|---|---|---|
| `build_widgets` | 0.09 | `render_widgets` | 0.22 |
| `build_form` | 0.03 | `render_widgets_2x` | 0.29 |
| `damage_widgets` | 0.02 | `render_svg` | 4.2 |
| `layout_rows` | 0.30 | `render_pdf` | 3.7 |
| `shape_latin` (16 KiB) | 40 | `render_image_down` | 0.10 |
| `shape_code` (16 KiB) | 58 | `decode_png` | 17 |
| `wrap_latin` | 0.6 | `decode_jpeg` | 10 |
| `parse_svg` | 1.1 | `open_pdf` | 2.0 |

Renders are drawn on the machine's 12 threads ([threads and SIMD](/how-it-works/renderer#threads-and-simd)): 3 to
4 times faster than on one, where they took 0.75 ms (`render_widgets`), 19 ms (`render_svg`) and 3.0 ms
(`render_image_down`, before the [image cache](/how-it-works/renderer#the-image-cache) took it to 0.10 ms; its budget
is now 1.1 ms, so a cache that stops hitting fails CI). Building a frame costs little next to rendering it. Shaping is
slow, but grows with the text: `shape_latin` at 1, 4, 16 and 64 KiB takes 2.0, 7.7, 30 and 121 ms (measured for
[#401](https://github.com/forinda/z-ui/issues/401)). Nine tenths of it is GSUB: every lookup of the script's
features tried at every glyph (without it, 2.6 ms for Latin and 0.9 ms for code); skipping lookups that can't match
a glyph, as HarfBuzz's set digests do, is the next step. GPOS ([marks](/how-it-works/font-engine#marks-and-positioning),
[#402](https://github.com/forinda/z-ui/issues/402)) does that already: a lookup is tried only at glyphs within its
coverage's first and last glyph, so it costs nothing measurable on `shape_latin` (29.5 ms before, 29.2 after) and
`shape_code` (42.8, 43.7); tried at every glyph it took 5 to 8% more. Its positions take 20 bytes a glyph while a run
is shaped, so the 16 KiB paragraph's peak went from 621 to 1,330 KiB.

### A full window of text

swala's terminal and its editor at 4K redraw nearly every glyph each frame: no damage to skip. The `grid` benchmarks
([#748](https://github.com/forinda/z-ui/issues/748)) measure that on the same machine, in ms:

| Benchmark | Before | After |
|---|---|---|
| `render_grid_1080p` | 2.9 | 2.2 |
| `render_grid_1080p_2x` | 8.4 | 5.8 |
| `render_grid_4k` | 16.9 | 10.6 |
| `render_grid_4k_1t` | 25.5 | 25.7 |

Building the frame takes 0.2 ms at 1080p and 0.8 ms at 4K. Before, every band read all 75,000 glyph commands and
blended each one only to clip it away, and bands of 2 MB had 8 threads waiting on memory; now each band reads its own
commands and fits a core's cache ([threads and SIMD](/how-it-works/renderer#threads-and-simd)). What's left is the
blend itself (each glyph pixel mixed in linear light, about 1.7 ns on one core) and the glyph look-up before the
threads start (about 2.8 ms at 4K, on one thread). A 4K screen at scale 2 fits a 60 Hz frame; 4K at scale 1, 14 px
text, is two thirds of one here and more on a slower machine: the case for the
[GPU renderer](https://github.com/forinda/z-ui/issues/472).

### Limits

- One size per benchmark, Latin text only, a baseline JPEG only (no progressive, no other scripts).
- Budgets for Linux only: Windows and macOS runners don't run the benchmarks yet.
- Frames are built without input: a frame after typing or a click isn't measured yet.

## swala's benchmarks

The editor's benchmarks, of typing, scrolling, startup and search on files up to 1 GB, are on
[swala's Performance page](https://swala.forinda.org/how-it-works/performance).

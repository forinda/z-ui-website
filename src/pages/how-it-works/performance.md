---
title: "Performance"
description: "How fast zui and swala are, measured: the benchmarks, how to run them, the budgets CI holds them to, and today's numbers."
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

### Limits

- One size per benchmark, Latin text only, a baseline JPEG only (no progressive, no other scripts).
- Budgets for Linux only: Windows and macOS runners don't run the benchmarks yet.
- Frames are built without input: a frame after typing or a click isn't measured yet.

## swala's benchmarks

The editor's benchmarks are swala's, in [forinda/swala](https://github.com/forinda/swala):

```sh
zig build bench                      # everything, about half a minute after the build
zig build bench -- --filter scroll_  # only benchmarks whose name has "scroll_"
zig build bench > results.jsonl      # keep the numbers
```

- **Always a release build,** whatever `-Doptimize` says: debug numbers mislead.
- **Headless:** the editor's real view in a window with no screen, 1920×1080. No compositor needed.
- **Frames are timed as the frame loop times them:** build, render and present (zui keeps them in
  `Ui.last_frame`), with the file's lines already counted.
- **Warm-up runs, then samples.** Each benchmark reports the median of its samples (one slow run moves it
  little), the fastest and slowest, and the spread: how much the samples agree.
- **One JSON line per result** on stdout (`name`, `metric`, `value`, `unit`, `runs`, `min`, `max`, `spread`), a table
  on stderr. Budgets in CI will read the JSON.
- **Inputs are generated:** text files of 1 MB, 100 MB and 1 GB, and a tree of 5,000 files, kept in
  `.zig-cache/bench` so later runs skip making them.
- **Each benchmark checks it did its work:** characters typed, pages scrolled, every file of the tree found. A
  benchmark that measures nothing fails instead.

### What's measured

| Benchmark | What |
|---|---|
| `type_<size>` | A frame after typing a character: edit, layout, draw, render. |
| `scroll_<size>` | A frame after the wheel scrolls a page. |
| `startup_1MB` | Read the font, open a 1 MB file, draw the first frame. |
| `memory_open_<size>`, `memory_edited_<size>` | Heap for an open file, then after 1,000 edits. Files are mapped, not read, so their bytes don't count. |
| `find_literal_<size>`, `find_regex_<size>` | Find's search through the whole text, in MB/s. |
| `project_search_5000_files` | [Project search](/how-it-works/editor-core#project-search) over 100 MB in 5,000 files, to done. |
| `highlight_edit_1MB` | A 1 MB Zig file parsed again after one edit (on a worker thread). |

### Today's numbers

An 11th-gen Intel Core i7-1185G7 (8 threads), Linux, December 2026:

| Benchmark | Median |
|---|---|
| Typing, 1 MB / 100 MB / 1 GB | 3.0 / 2.9 / 3.5 ms a frame |
| Scrolling a page, any size | 16 to 17 ms a frame |
| Startup, 1 MB file | 44 ms |
| Heap, 1 GB file open / after 1,000 edits | 13 KB / 529 KB |
| Find, literal / regex | 270 / 42 MB/s |
| Project search, 5,000 files | 686 ms (165,000 matches) |
| Reparse after an edit, 1 MB | 26 ms |

Typing costs the same on a 1 GB file as on a 1 MB one. Scrolling a page takes a whole frame at 60 Hz, and find is
far from memory speed. Those are the first targets.

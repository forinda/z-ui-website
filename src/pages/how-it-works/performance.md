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
- **One JSON line per result** on stdout (`name`, `metric`, `value`, `unit`, `runs`, `min`, `max`, `spread`,
  `allocs`, `peak_kb`), a table on stderr.
- **Memory is counted:** everything the benchmarks allocate goes through a counting allocator, so each result has its
  allocations per operation and its peak heap in KiB.
- **Inputs are generated:** text files of 1 MB, 100 MB and 1 GB, and a tree of 5,000 files, kept in
  `.zig-cache/bench` so later runs skip making them.
- **Each benchmark checks it did its work:** characters typed, pages scrolled, every file of the tree found. A
  benchmark that measures nothing fails instead.

### swala's budgets in CI

The CI job `bench` (ubuntu-latest) runs `zig build bench -- --check src/bench/budgets.zon` and fails past any
budget, naming it ([swala#27](https://github.com/forinda/swala/issues/27)). Each benchmark has a budget for its best
sample, its allocations per operation and its peak heap, held as tightly as the number is steady on a shared runner:

- **Allocations and peak heap are close:** a quarter over what was measured (the peak rounded up to 64 KiB). They're
  counted, not timed, so they barely move between machines: 4 threads or 12 changed only a few allocations in a start
  or a project search. Find allocates nothing, so its budget is 0.
- **Times are wide:** the fastest sample within 10 times a desktop's, throughput's best within a tenth. Noise only
  makes a run slower, so the best of several samples is the steadiest a loaded runner gives; the margin catches a step
  change (an O(n²), a cache that stopped hitting), not a few percent. The warm start's own 31 ms (see
  [the budget](#the-budget)) is checked on a desktop; CI holds it, like every time, to 10 times its fastest run there.
- **Bytes held** (`memory_*`, one exact count) are a quarter over, like memory.
- **The file stays in step:** a benchmark without a budget fails the check, and so does a budget for a benchmark
  that's gone; `zig build test` checks the file names every benchmark of a full run. A startup's phases are parts of
  a budgeted whole and need none.
- **Every number beside its budget** goes into the job summary (`--summary`, a Markdown table); the JSON and the table
  are kept as the `bench` artifact.

A change that moves a number past its budget on purpose changes `budgets.zon` in the same pull request:
`zig build bench -- --propose` prints budgets for the numbers just measured. Instruction counts aren't gated yet:
shared runners often refuse `perf_event_open`.

### What's measured

| Benchmark | What |
|---|---|
| `type_<size>` | A frame after typing a character: edit, layout, draw, render. |
| `scroll_<size>` | A frame after the wheel scrolls a page. |
| `startup_cold_1MB`, `startup_warm_1MB` | swala's own start, as `main` runs it: settings, fonts, theme, syntax set-up, a 1 MB file, the view and its keys, then the first frame. Cold without the font catalog's cache, warm with it. Each phase as `startup_warm_1MB/<phase>`, the first frame as its build, render and present. |
| `font_catalog_cold`, `font_catalog_warm` | The system's fonts found: a scan of 1,200 font files, or the cache checked with a `stat` each. |
| `memory_open_<size>`, `memory_edited_<size>` | Heap for an open file, then after 1,000 edits. Files are mapped, not read, so their bytes don't count. |
| `find_literal_<size>`, `find_regex_<size>` | Find's search through the whole text, in MB/s. |
| `project_search_5000_files` | [Project search](/how-it-works/editor-core#project-search) over 100 MB in 5,000 files, to done. |
| `highlight_edit_1MB` | A 1 MB Zig file parsed again after one edit (on a worker thread). |
| `git_read_head` | [Git](/how-it-works/editor-core#git): swala's own repository opened, HEAD's commit read, then every tree and blob under it (`--git <folder>` reads another's; a folder in no repository is an error). |
| `git_status` | [Git status](/how-it-works/editor-core#status): swala's own repository opened and its status worked out: the index against HEAD, every tracked file's stat data, untracked files walked (`--git <folder>` another's). |

### Startup

The time from `main` to the first frame shown with a file open
([swala#26](https://github.com/forinda/swala/issues/26)). swala sets everything up in one function,
`Startup.init`, that both `main` and the startup benchmarks run, and times each part of it:

| Phase | What |
|---|---|
| `config` | config.json read. |
| `fonts` | The system's fonts found, the setting's faces loaded and added to the glyph cache. |
| `theme` | The theme picked, its file read. |
| `syntax` | Highlighting set up, grammars' crash flags read. |
| `file` | The file mapped, its language found, its parse started on a worker thread. |
| `view` | The view made: the widest line measured, for the horizontal scroll range. |
| `keymap` | keymap.json read over the default keys. |
| `window` | The Wayland connection and window (real runs only). |
| `servers` | Screen readers, the desktop's settings, the config watches, remote commands (real runs only). |
| `run` | The frame loop's own set-up before the first build: the time zone, the system bus (real runs only). |
| `first frame` | Build, render and present of the first frame. |

#### The budget

**31 ms warm, cold reported**, for a 1 MB file in the headless benchmark (`startup_warm_1MB`): the first
measurement, 63.4 ms on an AMD Ryzen 5 5600G (12 threads), halved, rounded down. Today's warm start is 19.7 ms. In CI it's held with the
other times ([swala's budgets in CI](#swalas-budgets-in-ci)).

Two cuts got there, each landed for the phase it showed in:

| `startup_*_1MB` | Before | After |
|---|---|---|
| Warm, whole start | 63.4 ms | 19.7 ms |
| Cold, whole start | 64.1 ms | 29.8 ms |
| `fonts`, warm | 12.9 ms | 2.8 ms |
| `view` | 36.9 ms | 2.6 ms |
| `first frame` (build, render) | 13.3 ms | 13.6 ms (11.2, 2.0) |

- **The font catalog is cached.** zui's `scanCached` keeps it in `$XDG_CACHE_HOME/swala/fonts.cache` (else
  `~/.cache/swala`), with the modification time of every font folder and file: a start with no font changed
  checks them with a `stat` each and opens no font. 1,200 fonts: 12.3 ms scanned, 2.6 ms from the cache. A font
  added, removed or changed is a scan, written back for the next start. A cold start (the first, or after a font
  change) still scans before the first frame.
- **Lines of ASCII are counted a byte at a time.** The view measures its widest line in grapheme clusters; an ASCII
  byte followed by another is a cluster of its own (UAX #29; only CR LF joins two), so code's usual lines no longer
  go through the segmenter. That also took typing in a 1 MB file from 1.5 to 0.7 ms a frame.

What's left is mostly the first frame's build: text shaped and glyphs found for the first time.

#### Measuring a start

`SWALA_LOG=startup:info` logs one line once the first frame is shown, for example:

```text
   0.084213 info(startup): first frame 84.2 ms after main: config 0.3, fonts 61.0 (catalog cached), theme 0.1, syntax 0.2, file 0.4, view 0.6, keymap 0.1, window 9.8, servers 0.3, run 0.5, first frame 11.4 (build 3.1, render 7.9, present 0.4)
```

From outside, with the time from exec to `main` too, `SWALA_STARTUP_EXIT=1` ends swala once the first frame is
shown:

```sh
hyperfine 'SWALA_STARTUP_EXIT=1 swala file.zig'                                    # warm
hyperfine --prepare 'rm -f ~/.cache/swala/fonts.cache' 'SWALA_STARTUP_EXIT=1 swala file.zig'  # cold
```

The exit waits for the compositor's next frame callback (a refresh, about 16 ms), which hyperfine counts and the
log line doesn't. "Shown" is the first frame handed to the compositor, not pixels on the screen.

In the benchmarks:

```sh
zig build bench -- --filter startup_
zig build bench -- --filter font_catalog
```

They run in a home of their own under `.zig-cache/bench`: a config.json, a theme file, keymap.json and a tree of
1,200 fonts (the bundled fonts as hard links, as many as a desktop has, though not its mix of formats), so the
numbers don't hang on the machine's fonts. Each checks its start was the one named: the warm one's catalog came from
the cache, the cold one's from a scan.

### Today's numbers

An 11th-gen Intel Core i7-1185G7 (8 threads), Linux, December 2026:

| Benchmark | Median |
|---|---|
| Typing, 1 MB / 100 MB / 1 GB | 3.0 / 2.9 / 3.5 ms a frame |
| Scrolling a page, any size | 16 to 17 ms a frame |
| Startup, 1 MB file | 44 ms (see [Startup](#startup) for today's) |
| Heap, 1 GB file open / after 1,000 edits | 13 KB / 529 KB |
| Find, literal / regex | 270 / 42 MB/s |
| Project search, 5,000 files | 686 ms (165,000 matches) |
| Reparse after an edit, 1 MB | 26 ms |

Typing costs the same on a 1 GB file as on a 1 MB one. Scrolling a page takes a whole frame at 60 Hz, and find is
far from memory speed. Those are the first targets.

---
title: "Performance"
description: "How fast swala is, measured: the benchmarks, how to run them, and today's numbers."
group: "Tools"
order: 2
---

# Performance

Speed is a goal everywhere in zui and swala, not only while typing (epic
[E20](https://github.com/forinda/z-ui/issues/305)). It starts with numbers anyone can reproduce.

## Running the benchmarks

The benchmarks are swala's, in [forinda/swala](https://github.com/forinda/swala):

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

## What's measured

| Benchmark | What |
|---|---|
| `type_<size>` | A frame after typing a character: edit, layout, draw, render. |
| `scroll_<size>` | A frame after the wheel scrolls a page. |
| `startup_1MB` | Read the font, open a 1 MB file, draw the first frame. |
| `memory_open_<size>`, `memory_edited_<size>` | Heap for an open file, then after 1,000 edits. Files are mapped, not read, so their bytes don't count. |
| `find_literal_<size>`, `find_regex_<size>` | Find's search through the whole text, in MB/s. |
| `project_search_5000_files` | [Project search](/how-it-works/editor-core#project-search) over 100 MB in 5,000 files, to done. |
| `highlight_edit_1MB` | A 1 MB Zig file parsed again after one edit (on a worker thread). |

## Today's numbers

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

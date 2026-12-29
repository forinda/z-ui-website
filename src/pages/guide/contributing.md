---
title: "Contributing"
description: "How to help with z-ui: reporting bugs, proposing features, picking a story, the test-first workflow, commits, pull requests and the license."
group: "Contributing"
order: 1
---

# Contributing to z-ui

Thanks for helping. z-ui is a young project built from scratch on purpose: the point is to understand every layer,
from the Wayland socket to the font rasterizer. The most useful contributions right now are stories from the
[milestones](https://github.com/forinda/z-ui/milestones), bug reports with a small reproduction, and feedback on the
design in [Design](/how-it-works/design).

## Before you start

- **Bugs:** open an issue with what you did, what you expected, what happened, and your OS, compositor and Zig version.
- **Features and design changes:** open an issue first. Some things are fixed on purpose (no third-party dependencies
  except tree-sitter, zui never imports editor code, everything drawn by us), and it's better to talk before you write
  code.
- **Security problems:** don't open an issue; follow [SECURITY.md](https://github.com/forinda/z-ui/blob/main/SECURITY.md).
- **Conduct:** everyone taking part follows the [Code of Conduct](https://github.com/forinda/z-ui/blob/main/CODE_OF_CONDUCT.md), which also says how to report a
  problem privately.

## Setup

You need [Zig 0.17](https://ziglang.org/download/). Nothing else: no system libraries, no package manager.

```sh
zig build test   # all tests
zig build hello  # run an example (hello, todo, widgets)
zig fmt src tools examples test build.zig
```

| Path | What |
|---|---|
| `src/ui/` | zui, the framework |
| `src/ui/platform/wayland/` | Wayland client from scratch: `wire.zig` (wire format), `Connection.zig` (socket, fd passing), `Window.zig` (toplevel window) |
| `src/ui/platform/dbus/` | D-Bus client from scratch: `wire.zig` (wire format), `address.zig` (bus addresses), `auth.zig` (SASL EXTERNAL), `Connection.zig` (calls, signals, fds) |
| `src/ui/render/` | software renderer: colors and sRGB, pixel buffer and blending, coverage rasterizer, draw list, PNG and golden-image tests |
| `src/ui/font/` | font engine: OpenType parsing, glyph rasterizing and cache, system font discovery, bundled fonts |
| `src/ui/text/` | UTF-8, grapheme clusters (UAX #29), measuring and drawing text |
| `src/ui/core/` | frame loop: per-frame arena, draw list, render, present |
| `tools/` | generators for Unicode tables |
| `examples/` | small apps on zui, built and tested with everything else |
| [z-ui-website](https://github.com/forinda/z-ui-website) | the docs, on this site: [Design](/how-it-works/design) (decisions, why, background and references), [Roadmap](/how-it-works/design/roadmap) (epics and milestones), [How it works](/how-it-works) (one note per layer); see [Writing docs](/guide/writing-docs) |

[AGENTS.md](https://github.com/forinda/z-ui/blob/main/AGENTS.md) has the full layout and the rules the code follows. They apply to people as much as to AI tools.

[Getting started](/guide/getting-started) has the build commands; [Code style](/guide/code-style) has
what `zig fmt` can't check.

## Making a change

1. Pick a **story** issue (a sub-issue of an **epic**, assigned to a **milestone**) and comment that you're taking it.
2. Branch from `main`: `<issue-number>-short-name`, e.g. `8-wayland-window`.
3. **Write the test first.** Add a failing test that shows the bug or the new behavior, watch it fail, then make it
   pass. Bug fixes always start with a test that reproduces the bug. Tests live next to the code (`test "..." {}`).
   Rendering tests can compare against a golden image with `golden.expectMatches(bitmap, "name")`: the first run
   writes `src/ui/render/testdata/golden/name.png` and fails so you look at it before committing; a mismatch writes
   `name.actual.png` and `name.diff.png` (the different pixels in red) beside it (only `.actual.png` when the sizes
   differ). To accept a changed rendering,
   run the tests with `ZUI_UPDATE_GOLDENS=1`. Apps use the same checks: [Testing](/guide/testing).
4. Run `zig fmt` and `zig build test`. Both must be clean. Platform code you can't unit test (a window opening, a key
   press) gets checked by hand on a real system: say which in the PR.
5. Commit with [Conventional Commits](https://www.conventionalcommits.org) and a scope: `feat(wayland):`,
   `fix(font):`, `docs:`, `test:`, `build:`, `chore:`.
6. Open a pull request that says `Closes #<issue>`, what changed, why, and how you tested it. One story per PR.
   **Its title is its line in the changelog**, generated when the next release is made. Write it as a conventional
   commit, for app authors: `feat(widgets): multi-line text area with undo`, not `feat: text_area.zig`. `feat` lands
   under Added, `fix` under Fixed, `refactor` and `perf` under Changed; `docs`, `test`, `build`, `ci`, `chore` and
   `style` are left out. When a line isn't enough, add a change file, `.changes/<name>.md`, whose text replaces the
   title's ([`.changes/README.md`](https://github.com/forinda/z-ui/blob/main/.changes/README.md)). A change that
   breaks apps gets a `!` (`refactor(api)!: zui.text holds all of text`) **and** a change file saying what to write
   instead; CI checks.

## Pull request checklist

- [ ] Tests added or updated, and `zig build test` passes
- [ ] `zig fmt --check src tools examples test build.zig` is clean
- [ ] Public declarations have `///` doc comments; new files have a `//!` header and the license header
- [ ] Docs updated if a design decision changed ([Design](/how-it-works/design), README), with a matching pull request on the
  [website](https://github.com/forinda/z-ui-website) if behaviour changed (see [Writing docs](/guide/writing-docs))
- [ ] The title reads as a changelog line; `!` and a change file in `.changes/` if it breaks apps

## License

By contributing, you agree that your contributions are licensed under the [MIT License](https://github.com/forinda/z-ui/blob/main/LICENSE).
New source files start with:

```zig
// SPDX-License-Identifier: MIT
```

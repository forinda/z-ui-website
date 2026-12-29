---
title: "z-ui"
description: "A lean, composable, cross-platform desktop UI framework in Zig, built from the ground up."
layout: /src/layouts/home.tscl
---

## Start building

z-ui needs [Zig 0.17](https://ziglang.org/download/) and nothing else: no other tools, no system libraries. Run the
tests and the examples:

```sh
git clone https://github.com/forinda/z-ui
cd z-ui
zig build test   # all tests
zig build hello  # a first app (also: todo, widgets, form, signup)
```

Then add zui to an app of your own, at its latest release, and import its `zui` module in `build.zig`:

```sh
zig fetch --save git+https://github.com/forinda/z-ui#{zui-version}
```

[Getting started](/guide/getting-started) walks through a first app line by line.

### Read the docs

- **[Guide](/guide/getting-started):** [getting started](/guide/getting-started), the [examples](/guide/examples),
  [themes](/guide/themes), [forms](/guide/forms) and [validation](/guide/validation); then
  [contributing](/guide/contributing), [code style](/guide/code-style) and [writing docs](/guide/writing-docs).
- **[Design](/how-it-works/design):** what z-ui is for and the decisions behind it, the [roadmap](/how-it-works/design/roadmap), and
  [features](/how-it-works/design/features): where the project stands and what's still missing for general apps.
- **[How it works](/how-it-works):** one page per layer, bottom up: [Wayland](/how-it-works/wayland), the
  [renderer](/how-it-works/renderer), the [font engine](/how-it-works/font-engine),
  [text and frames](/how-it-works/text-and-frames), and the [debug server](/how-it-works/debug-server). swala's
  editor core and regex engine are on [swala's site](https://swala.forinda.org/).

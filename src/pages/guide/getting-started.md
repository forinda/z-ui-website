---
title: "Getting started"
description: "Build z-ui and run its tests and swala, the editor, with Zig 0.17 and nothing else; how the repository is laid out."
group: "Start"
order: 1
---

# Getting started

z-ui is a lean, composable, cross-platform desktop UI framework in Zig, built from the ground up, driven by
**swala**, a code editor built on top of it.

::: warning Status
Early design. Nothing usable yet. Progress is tracked in [milestones](https://github.com/forinda/z-ui/milestones) and
[issues](https://github.com/forinda/z-ui/issues) (epics and stories).
:::

The framework (`zui`, `src/ui/`) and swala (`src/editor/`) live together for now. Once swala is ready it moves to its
own repo; zui stays here.

## Build

Requires [Zig 0.17](https://ziglang.org/download/). Nothing else: no other tools, no system libraries, no package
manager.

```sh
git clone https://github.com/forinda/z-ui
cd z-ui
zig build test                 # all tests (zui + swala)
zig build run                  # run swala
zig build run -Ddebug-server   # swala with the debug server
zig fmt src tools build.zig    # format; CI checks with --check
zig build docs                 # API docs into zig-out/docs (once E0 lands)
```

`-Ddebug-server` lets a test, a script or an agent drive the running editor over a Unix socket: see
[Debug server](/how-it-works/debug-server).

Run `zig fmt --check src tools build.zig` and `zig build test` before calling work done.

## Layout

```text
src/ui/     zui framework (never imports editor code)
src/editor/ swala, the editor app
tools/      generators for Unicode tables
```

The design (with background research) is in [Design](/design), the plan in [Roadmap](/design/roadmap), and one note
per layer in [How it works](/how-it-works). [AGENTS.md](https://github.com/forinda/z-ui/blob/main/AGENTS.md) has the
full layout, file by file, and the rules the code follows.

## More

- [Contributing](/guide/contributing)
- [Code style](/guide/code-style)
- [Writing docs](/guide/writing-docs)
- [Agent and code rules](https://github.com/forinda/z-ui/blob/main/AGENTS.md)
- [Security policy](https://github.com/forinda/z-ui/blob/main/SECURITY.md)
- [Code of Conduct](https://github.com/forinda/z-ui/blob/main/CODE_OF_CONDUCT.md)

## License

[MPL-2.0](https://github.com/forinda/z-ui/blob/main/LICENSE). Use it in open or closed, commercial or personal
projects. Changes to z-ui files must stay under MPL-2.0 and copyright notices must be kept.

The bundled fonts in `src/ui/font/bundled/` (JetBrains Mono, Inter) are third-party works under the
[SIL Open Font License 1.1](https://github.com/forinda/z-ui/blob/main/src/ui/font/bundled/JetBrainsMono-OFL.txt), not
MPL-2.0; their license texts sit beside them.

---
title: "Getting started"
description: "Build z-ui with Zig 0.17 and nothing else, run swala and the examples, and write a first app on zui: a window with text and a button."
group: "Start"
order: 1
---

# Getting started

z-ui is a lean, composable, cross-platform desktop UI framework in Zig, built from the ground up, driven by
**swala**, a code editor built on top of it.

::: warning Status
Pre-1.0: zui is released (v0.11.0, the latest), usable on Linux (Wayland); Windows and macOS come with v1.0. The API will
still change between 0.x releases, and the changelog says how. Progress is tracked in [milestones](https://github.com/forinda/z-ui/milestones) and
[issues](https://github.com/forinda/z-ui/issues).
:::

This repository holds the framework (`zui`, `src/ui/`) and its examples. swala, the editor, lives in its own:
[forinda/swala](https://github.com/forinda/swala), whose [README](https://github.com/forinda/swala#readme) says how
to install, use, configure and build it.

## Build

Requires [Zig 0.17](https://ziglang.org/download/). Nothing else: no other tools, no system libraries, no package
manager.

```sh
git clone https://github.com/forinda/z-ui
cd z-ui
zig build test                        # all tests (zui and the examples)
zig build hello                       # run the hello example (also: todo, widgets)
zig fmt src tools examples test build.zig  # format; CI checks with --check
zig build docs                        # API reference into zig-out/docs
```

The API reference is also published at [forinda.github.io/z-ui](https://forinda.github.io/z-ui/).

An app can turn on zui's debug server, so a test, a script or an agent drives it over a Unix socket: see
[Debug server](/how-it-works/debug-server).

Run `zig fmt --check src tools examples test build.zig` and `zig build test` before calling work done.

## Your first app

A window with a line of text and a button that counts its clicks. It's
[`examples/hello.zig`](https://github.com/forinda/z-ui/blob/main/examples/hello.zig) in the repository.

Start a project and add zui to it, at its latest release (the
[changelog](https://github.com/forinda/z-ui/blob/main/CHANGELOG.md) says what each one changed):

```sh
mkdir hello && cd hello
zig init --minimal
zig fetch --save git+https://github.com/forinda/z-ui#v0.11.0
```

Leave out `#v0.11.0` to follow the main branch instead; these docs follow main, so what came after v0.11.0 needs it;
`zig fetch` records the commit it got either way, so your build
stays put until you fetch again. Zig keeps fetched packages in `zig-pkg/` in your project: add it to `.gitignore`.

In `build.zig`, build an executable that imports the `zui` module:

```zig
const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const zui = b.dependency("z_ui", .{ .target = target, .optimize = optimize }).module("zui");

    const exe = b.addExecutable(.{
        .name = "hello",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{.{ .name = "zui", .module = zui }},
        }),
    });
    b.installArtifact(exe);
    const run = b.addRunArtifact(exe);
    b.step("run", "Run the app").dependOn(&run.step);
}
```

Then `src/main.zig`:

```zig
const std = @import("std");
const zui = @import("zui");

/// zui logs every Wayland message at `debug`; keep the terminal quiet.
pub const std_options: std.Options = .{ .log_level = .info };

pub const App = struct {
    clicks: u32 = 0,

    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        const w = zui.widgets;
        f.title = "hello";
        // zui draws only what's built: the window's background first.
        try f.add(.{ .rect = .{ .bounds = .{ .x = 0, .y = 0, .w = f.width, .h = f.height }, .color = f.theme.colors.background } });

        var buf: [64]u8 = undefined;
        const text = switch (app.clicks) {
            0 => "Hello from zui.",
            1 => "Clicked once.",
            else => try std.fmt.bufPrint(&buf, "Clicked {d} times.", .{app.clicks}),
        };

        // A column, padded from the window's edges: the text, then the
        // button, each as big as its content (`labelContent`,
        // `buttonContent`). `solve` places them in `f.content`: the
        // window less its title bar, when zui draws one.
        const pad = f.theme.spacing.xl * f.scale;
        var l: zui.layout.Layout = .init(f.arena);
        const column = try l.node(.none, .{ .dir = .column, .padding = .all(pad), .gap = pad });
        // The text is a title in the theme's type scale (bold, larger).
        const label = try l.node(column, .{ .content = try w.labelContent(f, text, .{ .role = .title }) });
        const button = try l.node(column, .{ .content = try w.buttonContent(f, "Click me") });
        l.solve(f.content);

        // Then each widget is drawn at its node's rect. `@src()` gives
        // the button a stable identity across frames, so zui can tell
        // it's the one pressed (and keep its hover, focus).
        try w.label(f, l.rect(label), text, .{ .role = .title });
        if (try w.button(f, @src(), l.rect(button), "Click me", .{ .kind = .primary })) app.clicks += 1;
    }
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;

    var ui = zui.Ui.init(gpa);
    defer ui.deinit();
    var sans: zui.fonts.Sans = undefined;
    try sans.init(&ui);

    var window = try zui.Window.openFromEnv(gpa, init.environ_map, "hello", null);
    defer window.close();

    var app: App = .{};
    try ui.run(init.io, &window, &app, App.build);
}
```

`zig build run` opens the window. The result is one static binary: zui needs no libc and no system libraries.

What the code does:

- **Immediate mode.** `ui.run` calls `build` whenever something changed: input, a resize, a request from another
  thread. `build` draws the whole window from the app's state, and each widget returns what happened to it, so
  `button` is true on the frame it's clicked. Your data stays in your struct; zui keeps only what widgets need
  between frames (hover, focus, a text field's caret).
- **Identity.** `@src()` names the button by its place in your code, so zui knows it's the same button from frame to
  frame. Widgets built in a loop also take a `key` option.
- **Layout.** The text and the button are nodes of a `zui.layout.Layout`: a column with padding and a gap between
  its children, each as big as its content (`labelContent`, `buttonContent`). `solve` places them, then each widget
  is drawn at its node's `rect`. Rows, columns, grids and sizes that grow are in
  [Layout](/how-it-works/text-and-frames#layout).
- **Content.** `f.content` is where your app goes: the whole window, less the title bar when zui draws one (GNOME
  leaves that to apps; KDE and Sway draw their own).
- **Background.** zui draws only what you build, so the window's background is the first thing drawn.
- **Pixels.** Rectangles are in pixels. The theme's spacings and text sizes are logical, so multiply them by
  `f.scale` (2 on a HiDPI screen); `controlHeight` already does.
- **Fonts.** Widgets draw text with `ui.faces`. zui bundles Inter (Regular, SemiBold and Bold) and JetBrains Mono
  (`fonts.mono`) and can [find system fonts](/how-it-works/font-engine). `fonts.Sans` sets up Inter's three weights as
  `ui.faces`, so titles and headings draw in real weights, not made-up bold. It is planned for
  [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11); until then, set `ui.faces` to Inter Regular yourself.
- **Type scale.** A label's `role` (`.title`, `.heading`, `.body`, `.caption`) picks its size, weight and colour from
  the theme ([Themes](/guide/themes#type-scale)).
- **Testable.** The same app runs on a [headless window](/how-it-works/text-and-frames) with injected clicks; the
  example's test does that.

Next: the [widgets](/how-it-works/widgets) there are, and how [frames and layout](/how-it-works/text-and-frames) work.

## On the desktop

Desktops show an app's name and icon, and group its windows with its launcher, through its **app id**: a reverse DNS
name like `org.example.Hello`. Give the window yours after opening it, before `ui.run` (zui 0.2.0 and later; on
Linux, like the rest of zui for now):

```zig
try window.setAppId("org.example.Hello");
```

Then install a [`.desktop` file](https://specifications.freedesktop.org/desktop-entry-spec/latest/) of the same name,
`share/applications/org.example.Hello.desktop`, with the app's `Name`, the command (`Exec`) and the icon (`Icon`).
An id that isn't a reverse DNS name is `error.InvalidAppId`.

## Layout

```text
src/ui/     zui framework
examples/   small apps on zui, each `zig build <name>`
tools/      generators for Unicode tables
```

The design (with background research) is in [Design](/design), the plan in [Roadmap](/design/roadmap), and one note
per layer in [How it works](/how-it-works). [AGENTS.md](https://github.com/forinda/z-ui/blob/main/AGENTS.md) has the
full layout, file by file, and the rules the code follows.

## Shipping your app

zui compiles third-party data into your binary: tables from the Unicode Character Database, X11's keysym names, and
the Inter and JetBrains Mono fonts. Their licenses ask that the notices go along with it. zui gathers them in one
folder (zui 0.2.0 and later). In `build.zig`, keep the dependency in a name of its own
and install that folder with your app, in `share/licenses/<your app>`:

```zig
const zui_dep = b.dependency("z_ui", .{ .target = target, .optimize = optimize });
const zui = zui_dep.module("zui");
// ... the executable, as above ...
b.installDirectory(.{
    .source_dir = zui_dep.namedLazyPath("licenses"),
    .install_dir = .prefix,
    .install_subdir = "share/licenses/hello",
});
```

Anything else your app links (a C library, its own fonts) brings its own notices.

## The docs in your AI tools

`zui-docs-mcp` serves these docs to AI tools over [MCP](https://modelcontextprotocol.io/specification), on stdio: no
hosting, no keys, always the site as published. Its tools:

- `list_pages`: every page's path, title, group and description.
- `read_page(path)`: a page as markdown.
- `search_docs(query, limit)`: the pages for a query, best first, with the lines that matched.
- `features(area)`: what zui has built, from the [Features](/design/features) page.
- `example(name)`: an example's whole source, from the z-ui you built it from.

Build it in z-ui:

```sh
zig build docs-mcp        # zig-out/bin/zui-docs-mcp
```

Then add it to your tool. Claude Code:

```sh
claude mcp add zui-docs -- /path/to/z-ui/zig-out/bin/zui-docs-mcp
```

Zed, in its `settings.json`:

```json
{ "context_servers": { "zui-docs": { "command": "/path/to/z-ui/zig-out/bin/zui-docs-mcp", "args": [] } } }
```

VS Code, in `.vscode/mcp.json`:

```json
{ "servers": { "zui-docs": { "type": "stdio", "command": "/path/to/z-ui/zig-out/bin/zui-docs-mcp" } } }
```

It reads `pages.json` and each page's markdown copy over HTTPS ([For AI tools](/guide/writing-docs#for-ai-tools)),
keeping what it read for a quarter of an hour. Only pages `pages.json` lists are read, and only from the site.
`--site <url>` or `$ZUI_DOCS_SITE` points it at another copy of the site.

## More

- [Examples](/guide/examples): a to-do list and a tour of every widget
- [Tutorial: Tasks](/tutorials/tasks/01-window): an issue tracker built in eight steps, from a window to forms,
  dates, saving and preferences
- [Contributing](/guide/contributing)
- [Code style](/guide/code-style)
- [Writing docs](/guide/writing-docs)
- [Agent and code rules](https://github.com/forinda/z-ui/blob/main/AGENTS.md)
- [Security policy](https://github.com/forinda/z-ui/blob/main/SECURITY.md)
- [Code of Conduct](https://github.com/forinda/z-ui/blob/main/CODE_OF_CONDUCT.md)

## License

[MIT](https://github.com/forinda/z-ui/blob/main/LICENSE). Use it in open or closed, commercial or personal
projects; keep the copyright and permission notices (the `LICENSE` text) with the code. Releases up to v0.5.0 are under MPL-2.0.

The bundled fonts in `src/ui/font/bundled/` (JetBrains Mono, Inter) are third-party works under the
[SIL Open Font License 1.1](https://github.com/forinda/z-ui/blob/main/src/ui/font/bundled/JetBrainsMono-OFL.txt), not
MIT; their license texts sit beside them.

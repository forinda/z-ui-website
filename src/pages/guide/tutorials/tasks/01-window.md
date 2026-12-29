---
title: "1. A window"
description: "The Tasks tutorial, step 1: a project that depends on zui, a window with a sidebar, a page header and what it shows with no issues, and a test that runs it with no screen."
group: "Tasks: an issue tracker"
order: 1
---

# 1. A window

This tutorial builds **Tasks**, an issue tracker for one person, in eight steps: a small Jira on your desktop. Each
step is a whole project that builds and passes its tests, and each adds one thing zui does:

1. A window (this page)
2. [Issues as cards](/guide/tutorials/tasks/02-issues)
3. [A form that checks what's typed](/guide/tutorials/tasks/03-validation)
4. [Due dates and times](/guide/tutorials/tasks/04-dates)
5. [Saving to a file](/guide/tutorials/tasks/05-saving)
6. [A profile](/guide/tutorials/tasks/06-profile)
7. [Search, filter, sort](/guide/tutorials/tasks/07-finding)
8. [Preferences](/guide/tutorials/tasks/08-preferences)

The finished app is also zui's `tasks` example
([examples/tasks.zig](https://github.com/forinda/z-ui/blob/main/examples/tasks.zig)). You need Zig 0.17 and, to see
the window, a Wayland desktop on Linux; the tests run anywhere Zig does.

![Step 1: a sidebar with the app's mark and its Issues page; beside it the Issues title, "0 open · 0 done", a New Issue button and, in the middle, an inbox icon over "No issues yet"](/tutorials/tasks/01-window.png)

## The project

A zui app is an ordinary Zig package with zui as a dependency. Start one and fetch zui, pinned to a release:

```sh
mkdir tasks && cd tasks
zig init --minimal
zig fetch --save git+https://github.com/forinda/z-ui?ref={zui-version}
```

`zig fetch --save` downloads the release, checks it, and writes its URL and hash into `build.zig.zon`:

<<< @/code/tutorials/tasks/steps/01-window/build.zig.zon

Zig keeps fetched packages in `zig-pkg/` in your project: add it to `.gitignore`, with `.zig-cache/` and `zig-out/`.

### Against a zui checkout

To build against zui as it is on your disk (a branch, a change of your own), pack it and fetch the archive instead:

```sh
git -C ../z-ui archive --format=tar.gz -o "$PWD/zui.tar.gz" HEAD
zig fetch --save=z_ui ./zui.tar.gz
```

The archive holds what's committed; pack it again (and fetch again) after each change. To follow uncommitted edits
as you make them, point the dependency at the folder instead, in `build.zig.zon`:
`.z_ui = .{ .path = "../z-ui" },`.

`build.zig` (written over the one `zig init` made) makes the executable and its tests from one module,
`src/main.zig`, which imports zui:

<<< @/code/tutorials/tasks/steps/01-window/build.zig

## Building a frame

zui draws in *immediate mode*: each frame, the app's `build` function describes the whole window, and zui works out
what changed. There's no tree of widget objects to keep in step with your data. The screen is built with
[`zui.builder`](/guide/building-screens): nodes chained with `.set(...)` and `.mount(...)`, laid out and drawn by
`render`, a click coming back to `update` as a message. Widgets' state (focus, hover, a text field's caret) is kept
by zui under an id taken from each node's place in the tree.

Everything starts from `App`, a plain struct holding the app's state. With it go the builder's `Ui` for this app,
`Msg`, the messages its widgets send, and `update`, which hears them. Step 1 has one message, the New Issue button's,
and nothing to do with it yet:

<<< @/code/tutorials/tasks/steps/01-window/src/main.zig#app

`build`, also in `App`, draws each frame from that state. Its `screen` lays the window out as nodes:

<<< @/code/tutorials/tasks/steps/01-window/src/main.zig#build

The tree is a small flexbox: a row of a sidebar 232 pixels wide and the page, a column of a header and the body
(`.grow` takes what's left). A label's size is its text's, measured. Sizes are logical pixels, scaled by the window's
scale, so it's sharp on a HiDPI screen.

Two parts are `custom` nodes: a function drawing into the rectangle the layout gave it. The sidebar lays out its own
pieces with `zui.layout` (the app's mark, an accent tile with a Lucide icon on it; its name; its pages as a `list`,
so they take the keyboard and a screen reader reads them as a list). With no issues yet, the page says so, centred,
with what to do about it.

## Running it

`main` opens a window on the desktop (Wayland, else X11) and hands `build` to `ui.run`, which runs until the window
closes. Text is drawn in zui's bundled Inter unless the app sets faces of its own:

<<< @/code/tutorials/tasks/steps/01-window/src/main.zig#main

```sh
zig build run
```

## Testing it

The same `App` runs on `zui.headless.Window`: frames are drawn into memory, nothing needs a screen. Tests read the
window as a screen reader would, through its accessibility tree, so they find a button by its role and label, not by
its pixels. `audit` checks every frame drawn for unnamed controls, small targets, low contrast and focus order:

<<< @/code/tutorials/tasks/steps/01-window/src/main.zig#test

```sh
zig build test
```

## The files

::: code-group
<<< @/code/tutorials/tasks/steps/01-window/build.zig.zon [build.zig.zon]
<<< @/code/tutorials/tasks/steps/01-window/build.zig [build.zig]
<<< @/code/tutorials/tasks/steps/01-window/src/main.zig [main.zig]
:::

Next: [issues as cards](/guide/tutorials/tasks/02-issues).

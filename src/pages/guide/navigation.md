---
title: "Navigation"
description: "Screens that lead to other screens: zui.Router, a typed back stack of routes with titles and guards, the builder's navigation node over it, a sidebar beside the pages that folds when narrow, deep links, and a start screen and splash window for while the app loads."
group: "Start"
order: 27
---

# Navigation

An app of several screens needs to know which one is showing, how it got there, and how to go back. zui keeps that
as a **router**: a back stack of routes you type yourself ([#1135](https://github.com/forinda/z-ui/issues/1135)).

## Routes

A route is one screen and the values it needs. Routes are a `union(enum)`, one variant per screen:

```zig
const Projects = struct {
    pub fn title(_: *const Projects) []const u8 {
        return "Projects";
    }
};

const Editor = struct {
    path: []const u8,
    dirty: bool = false,

    pub fn title(_: *const Editor) []const u8 {
        return "Editor";
    }
    // Back is refused while there are unsaved changes.
    pub fn canLeave(e: *const Editor) bool {
        return !e.dirty;
    }
};

const Route = union(enum) { projects: Projects, editor: Editor };
```

Every payload has `title`. It may have `canLeave` (a guard) and `deinit(*P, gpa)` (what it owns is freed after the
frame that last drew it). A payload without `title`, or with a near miss such as `Title`, doesn't compile.

## The router

```zig
pub const App = struct {
    router: zui.Router(Route, 8),   // at most 8 deep
    ...
    pub fn update(app: *App, f: *zui.Ui.Frame, msg: Msg) !void {
        switch (msg) {
            .open => |path| try app.router.push(f, .{ .editor = .{ .path = path } }),
            .close => _ = app.router.pop(),
        }
    }
};
```

`push` remembers the focused widget, so going back puts the focus where it was. `pop` only lets go of a route whose
`canLeave` agrees. `popTo`, `replace` and `reset` cover the rest, and `top` and `at(depth)` read the stack. An
`update` that takes the frame (`update(app, f, msg)`) is how a message reaches `push`.

## The navigation node

The builder shows the router with one node:

```zig
ui.navigation(.router, page)

fn page(app: *const App, ui: *Ui, depth: usize) Ui.Node {
    return switch (app.router.at(depth).*) {
        .projects => projectsPage(app, ui),
        .editor => |*e| editorPage(app, ui, e),
    };
}
```

It draws a header with the top route's title and a Back button, and slides pages in and out as routes are pushed
and popped. Back, Alt+Left, Escape and the mouse's back button all pop, but only a route that lets go: while the
editor has unsaved changes its Back is disabled. Pages under the top keep their widget state. With `ui.confirm_close = true` ([App setup](/guide/app-setup)) the
window closes only when every route lets go; left `false` (the default), a close ends the app whatever the routes
say, unsaved edits and all. The same holds for `navigationSplit`.

## A sidebar beside the pages

`ui.navigationSplit(.router, sidebar, page)` ([#1136](https://github.com/forinda/z-ui/issues/1136)) puts a sidebar
next to the pages, like a mail app's folders beside the messages. Narrower than `.fold_width` (600 px by default),
the two fold into one stack: the sidebar first, the page sliding over it when you choose something, and Back going
back to the sidebar. Widgets keep their ids either way, so the focus survives a resize across the fold.

## Deep links

Give `Route` a `fromUri(uri) ?Route` and call `router.follow(f)` each frame. A link opened from another program
(`myapp:/editor?path=...`, with the app's [URL schemes](/guide/app-setup) declared) reaches the running app as an
activation, and the router pushes the route it names.

## A start screen and a splash

`widgets.startScreen` ([#1137](https://github.com/forinda/z-ui/issues/1137)) is what an app shows before a
document is open: its title, a line under it, its start actions as buttons (the first focused), pinned places and
recent files as rows. With nothing recent it says "No recent files".

For a slow start, open a splash window first with `WindowOptions.splash`. It opens at a fixed size without
decorations; on X11 it's marked as a splash so the window manager centres it. zui closes every splash once another
window has shown a frame. Wayland has no splash type, and on Windows it opens as a plain window for now.

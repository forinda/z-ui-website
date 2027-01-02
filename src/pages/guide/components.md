---
title: "Components"
description: "Split a builder app into components: self-contained pieces with their own state, messages and events, checked at compile time. What Msg and Event are, how a component talks to the app, actions scoped to a component, and keeping a hidden page's state."
group: "Start"
order: 26
---

# Components

A builder app starts as one `App` with one `Msg` and one `update`. That's enough for a screen or two. Past that,
every button of every screen ends up as a variant of the same `Msg`, handled in one long `update`. Components split
the app ([#1133](https://github.com/forinda/z-ui/issues/1133)): each piece keeps its own state, its own messages and
its own `update`, and tells the app only what the app needs to know.

## Msg and Event, plainly

Two words come up throughout, and they mean two different things.

- **`Msg` is what happened inside.** A button was clicked, a field's text changed, a row was opened. Widgets send a
  `Msg` when you write `.on(.click, .save)`; the piece that owns the widgets handles it in its `update`. Nobody
  outside sees it.
- **`Event` is what a piece tells its parent.** After handling a `Msg`, a component may return an `Event`: "a
  folder was opened", "a note was picked". The parent hears it as one of its own messages and decides what it means
  for the rest of the app.

So a `Msg` goes *down into* a piece's `update`, and an `Event` comes *up out of* it. The app itself has a `Msg` and no
`Event`: there is nobody above it.

## A component

A component is a struct with five declarations:

```zig
pub const Sidebar = struct {
    chosen: usize = 0,

    pub const name = "Folders";                             // its group's name for screen readers
    pub const Msg = enum { chose };                         // what its widgets send
    pub const Event = union(enum) { opened: usize };        // what it tells the app

    pub fn update(s: *Sidebar, msg: Msg) ?Event {
        return switch (msg) {
            .chose => .{ .opened = s.chosen },
        };
    }

    pub fn view(s: *const Sidebar, ui: *zb.Ui(Sidebar)) zb.Ui(Sidebar).Node {
        _ = s;
        return ui.column().set(.padding, .all(.md)).mount(.{
            ui.label("Folders").set(.role, .heading),
            ui.radioGroup(&folders, .chosen).on(.change, .chose),
        }).node();
    }
};
```

`view` builds with a `zb.Ui(Sidebar)` of its own, so its bindings name the sidebar's fields and its `.on` sends the
sidebar's `Msg`. `update` returns `null` when the app needn't hear anything. A component with nothing to say has
`Event = void`. One that owns memory adds `deinit(*C, gpa)`.

Each piece missing or of the wrong shape is a compile error naming what to add. So is a near miss: `Update` in place
of `update` is caught, not silently ignored.

## Mounting it

The app keeps the component's state as a field and mounts it by pointer, with the tag its events arrive under:

```zig
pub const App = struct {
    sidebar: Sidebar = .{},
    list: List = .{},

    pub const Msg = union(enum) { sidebar: Sidebar.Event, list: List.Event };

    pub fn update(app: *App, msg: Msg) void {
        switch (msg) {
            .sidebar => |e| switch (e) {
                .opened => |i| app.list = .{ .folder = i },
            },
            .list => |e| switch (e) { ... },
        }
    }

    fn screen(app: *const App, ui: *Ui) void {
        const a: *App = @constCast(app);
        _ = ui.root().mount(.{ui.row().set(.height, .grow).mount(.{
            ui.component(&a.sidebar, .sidebar).set(.width, .fixed(180)),
            ui.component(&a.list, .list).set(.width, .fixed(240)),
        })});
    }
};
```

`screen` gets the app as `*const App`: it reads the app but doesn't change it. A component's `update` does change its
state, so `ui.component` takes a mutable pointer to the field that holds it; `@constCast(app)` gives the app back
as `*App` to take that pointer from (`&a.sidebar`). The builder calls the component's `update` after the frame's
widgets, as it does the app's, never while `screen` runs.

The app's `Msg` needs a variant named by the tag, carrying that component's `Event`; a component whose `Event` is
`void` mounts with `.none`. A component grows unless it's sized, is a `group` node named by its `name`, and keeps its
widgets' state under its own path. Its messages reach its `update` in the order of the input behind them, and the
events that come back reach the app at the same point in that order. The `notes` example is a sidebar, a list and a
detail pane built this way.

## Actions scoped to a component

A component can carry its own actions ([#1134](https://github.com/forinda/z-ui/issues/1134)): an
`actions(self: *const C) []const zui.Action` function, and a `Msg` with `action: []const u8` (the name of the one
chosen). Their shortcuts work
while the keyboard's focus is inside the component, and the nearest scope wins: Ctrl+S in the editor pane saves the
note even if the app binds Ctrl+S to something else. A shortcut a component takes doesn't reach the app's own list.

Scoped actions aren't listed in the menu bar or the command palette yet.

## Keeping a hidden page's state

zui drops a widget's state when a frame doesn't build it. That's right for a dialog that closed, and wrong for a tab
the user will come back to. `Frame.retain` (and the builder's tabs, which use it) keeps the state of widgets in a
scope while it's hidden, so a text field's caret and a list's scroll are where the user left them.

## Where state should live

- **In a component**, when only its own widgets read it: a draft's text, which row is selected.
- **In the app**, when two pieces need it: the open folder that the list shows and the sidebar highlights. The
  component reports the change as an `Event`; the app stores it and hands it down when it mounts the next piece.
- **In a [`zui.State`](/guide/app-state)**, when something outside the frame loop changes it: a worker thread, a
  timer, a server.

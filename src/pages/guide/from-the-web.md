---
title: "Coming from the web"
description: "For web developers new to desktop apps: where onClick went, how a button changes your app, what messages and update are, where actions come from, and why the whole screen is drawn again."
group: "Start"
order: 3
---

# Coming from the web

On the web, you build a page once and attach handlers to it: `button.onclick = () => { ... }`. The browser calls
your function later, when the click happens, and your function reaches into the page to change it. zui works the
other way round. Once you see how, there's much less to learn.

## The page is drawn from your data, every time

A zui app is three things:

1. **Your data**: one plain struct, `App`. Everything the screen shows comes from it: the counter, the list, whether
   the theme is light.
2. **A screen function**: it reads `App` and says what's on screen. It never changes anything.
3. **An `update` function**: it changes `App` when something happens.

Whenever something might have changed (a click, a key, a timer), zui calls your screen function again and draws
the result. You never find a label and set its text. You change the data, and the next drawing shows it.

If you've used React, this is the same idea: the screen is a function of the state. If you've used Elm, it's the
same idea with the same names: messages and `update`.

## Where onClick went

On the web:

```js
let light = false;
const label = document.querySelector("#greeting");
document.querySelector("#theme").onclick = () => {
  light = !light;
  label.style.color = light ? "black" : "white";
  document.body.style.background = light ? "white" : "#222";
};
```

In zui, the same screen: a label, and a button that switches between a dark and a light theme.

```zig
pub const App = struct {
    light: bool = false, // 1. the data

    // What can happen. Each button says which of these it sends.
    pub const Msg = enum { change_theme };

    // 3. Change the data when something happens.
    pub fn update(app: *App, msg: Msg) void {
        switch (msg) {
            .change_theme => app.light = !app.light,
        }
    }

    // 2. Say what's on screen, from the data.
    fn screen(app: *const App, ui: *Ui) void {
        _ = ui.root().set(.padding, .all(.xl)).set(.gap, .lg).mount(.{
            ui.label(if (app.light) "Light and bright." else "Dark and calm.").set(.role, .title),
            ui.button("Change theme").on(.click, .change_theme),
        });
    }

    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        // Every widget is drawn in the frame's theme: the label's text, the button, the background.
        // pushTheme keeps what the user asked of every theme: high contrast, the desktop's accent.
        try f.pushTheme(if (app.light) zui.Theme.light else zui.Theme.dark);
        defer f.pop();
        try zui.builder.render(f, app, screen);
    }
};

const Ui = zui.builder.Ui(App);
```

Read `.on(.click, .change_theme)` as `onClick`. The difference: you don't hand the button a function. You hand it
a **message**, a name for what happened. When the button is clicked, zui gives that message to your `update`. Your
`update` flips `light`. Then zui draws the screen again: `build` picks the light theme, and the label shows its new
text in the new colors.

So the "callback" is still there. It's `update`, and there's one of it for the whole app. Each `case` in its
`switch` is one handler.

## Why one update instead of many callbacks

It looks like more typing at first. It pays back quickly:

- **Everything that changes your data is in one place.** To learn what the app does, read `update`. On the web,
  handlers are spread over every element.
- **Nothing gets out of step.** On the web, a handler that forgets to update one label leaves it wrong. In zui
  nothing is left over from before: every label is drawn from the data, every time.
- **Messages are checked by the compiler.** `.on(.click, .chnage_theme)` doesn't compile: `Msg` has no such value.
  A button with an event it doesn't have doesn't compile either.
- **Order is kept.** Press Enter in a field and click a button in the same instant, and `update` hears them in the
  order you did them.

## Messages can carry data

A row in a list needs to say which row. Make `Msg` a tagged union, and put the row's id in it:

```zig
pub const Msg = union(enum) { add, remove: u64 };

// in screen, for each item:
ui.button("Remove").on(.click, .{ .remove = item.id }),

// in update: find the row by its id, then remove it.
.remove => |id| for (app.items.items, 0..) |it, i| {
    if (it.id == id) {
        _ = app.items.orderedRemove(i);
        break;
    }
},
```

This is like `onclick = () => remove(item.id)` on the web, but the id travels inside the message. Send an id rather
than the row's index: two clicks can reach `update` before the screen is drawn again, and after the first removal
the second index would point at a different row.

## Fields that edit themselves: bindings

Some widgets only change one value: a checkbox's `bool`, a text field's text. For those you don't need a message
at all. Name the field, and the widget edits it directly:

```zig
ui.switch_("Light theme", .light), // edits app.light; no Msg, no update
```

This is like `v-model` in Vue or a controlled `<input>` in React. The theme example above could use a switch bound
to `.light` and have no `update` at all. Use a message when something should *happen* (save, send, remove). Use a
binding when the widget only *holds* a value.

## Actions: one command, many places

A desktop app often lets you do the same thing from several places. Switching the theme might be a button, a
**View** menu item, and Ctrl+T. On the web you'd wire three handlers to one function. In zui you describe the
command once, as an **action**:

```zig
pub const Msg = union(enum) { action: []const u8 };

const theme_action: zui.Action = .{ .name = "change_theme", .label = "Change Theme", .shortcut = .ctrl(.t) };

fn screen(_: *const App, ui: *Ui) void {
    ui.actions(&.{theme_action}); // listen for it: its shortcut, and wherever it's shown
    _ = ui.root().mount(.{
        ui.menuBar(&.{.{ .label = "View", .items = &.{.{ .action = &theme_action }} }}),
        // A button of your own sends the action's message itself: give it the action's state too.
        ui.button("Change theme").set(.disabled, !theme_action.enabled).on(.click, .{ .action = "change_theme" }),
    });
}

pub fn update(app: *App, msg: Msg) void {
    switch (msg) {
        .action => |name| if (std.mem.eql(u8, name, "change_theme")) {
            app.light = !app.light;
        },
    }
}
```

The action is just data: a name, the words people see, a shortcut, and whether it's `enabled` or `checked` right
now. zui reads it to draw the menu item (with "Ctrl+T" beside it), and to tell screen readers about it. Whichever
way it's chosen (the menu, the shortcut, a toolbar, the command palette), your `update` gets the same message:
`.{ .action = "change_theme" }`.

So when you see an action in an example, that's where it comes from: the app's own list, given to `ui.actions`.
zui listens for each action's shortcut and for each place it's shown. A disabled action (`.enabled = false`) is
greyed out in menus, toolbars and the palette, and its shortcut sends nothing. A button that sends the action's
message with `.on` is your own control: zui doesn't know it stands for the action, so disable it from the action's
`enabled`, as above.

## A big app: one message per part

A big app doesn't put every message in one long list. It splits the app into parts, the way you'd split a web app
into components: a sidebar, an editor, a settings page. Each part has its own data, its own `Msg` and its own
`update`, in its own file. The app's `Msg` only says which part a message is for:

```zig
// sidebar.zig: one part, on its own.
pub const State = struct { open: bool = true, filter: usize = 0 };
pub const Msg = union(enum) { toggle, filter: usize };

pub fn update(s: *State, msg: Msg) void {
    switch (msg) {
        .toggle => s.open = !s.open,
        .filter => |i| s.filter = i,
    }
}
```

```zig
// main.zig: the app holds its parts and hands each message on.
const sidebar = @import("sidebar.zig");
const editor = @import("editor.zig");

pub const App = struct {
    sidebar: sidebar.State = .{},
    editor: editor.State = .{},

    pub const Msg = union(enum) { sidebar: sidebar.Msg, editor: editor.Msg };

    pub fn update(app: *App, msg: Msg) void {
        switch (msg) {
            .sidebar => |m| sidebar.update(&app.sidebar, m),
            .editor => |m| editor.update(&app.editor, m),
        }
    }
};

// A button in the sidebar's screen sends a message for the sidebar:
ui.button("Hide").on(.click, .{ .sidebar = .toggle }),
```

The top-level `update` stays a few lines however big the app gets, and each part's `update` holds only its own
cases. A part can split again the same way. Adding a part is adding one line to `Msg` and one to `update`, and the
compiler points at any `switch` that misses it.

So you don't write one enum with every state in the app. You write a small `Msg` per part, and data that only a
widget holds (a field's text, a checkbox) needs no message at all: bind it. Commands used from menus and shortcuts are
actions, which arrive as one `.action` message by name.

## Without the builder

Underneath the builder, a widget is a plain function. It draws itself and returns `true` when it was clicked. With
widget functions you handle the click right where you draw the button:

```zig
if (try zui.widgets.button(f, @src(), rect, "Change theme", .{})) {
    app.light = !app.light;
}
```

That's the most direct form: no message and no `update`, just an `if`. The builder is built on these. You'll meet
them in [custom widgets](/guide/custom-widgets) and in the parts of the examples that sit in `custom` nodes.

## A few more differences

- **No DOM to query.** There's nothing like `querySelector`. If you need to change something, it should already be in
  `App`.
- **No `setTimeout` for redrawing.** zui draws again when input comes. For a clock or an animation, ask for a frame:
  `f.redrawIn(1000)` draws again in a second.
- **Ids are made for you.** zui tells widgets apart by where they are in your code and in the tree, so a text field
  keeps its caret and selection between drawings. In a list, give each row `.set(.key, item.id)`, like React's
  `key`.
- **Long work goes off the screen's thread.** A slow file or network call in `update` freezes the window, as a slow
  handler freezes a tab. Use [`f.fetch`](/guide/network) or a [`zui.Task`](/guide/app-state), and update the data
  when the answer comes.
- **Where's my store and my data-fetching hook?** The store is your `App`; the hook is a `Task` and a look at the
  source each frame: [External data](/guide/external-data) shows it for a JSON file and a database.

Next: [Building screens](/guide/building-screens) covers every part of the builder; the
[examples](/guide/examples) show these ideas in whole apps.

## Limits

- What isn't built isn't kept: a widget's own state (a field's caret, a list's scroll) goes when it leaves the screen,
  as in a tab or panel not shown. Keep what must last in `App`. [Building screens](/guide/building-screens#limits)
  lists the builder's other limits.
- Messages are heard after the whole screen is built, so a frame's `update` can't change what that frame already
  drew; zui draws a frame that took input again before showing it, so you see the change at once.
- A button sending an action's message doesn't follow the action's `enabled` or `checked` by itself.

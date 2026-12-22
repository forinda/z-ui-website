---
title: "Migrating to the builder"
description: "From widget functions and hand-made layouts to zui.builder: rects become rows, columns and grids, options become set, return values become messages, pointers become bindings. What maps to what, and what stays on widget functions."
group: "Start"
order: 12
---

# Migrating to the builder

An app written on the widget functions lays out rectangles with `zui.layout` and then calls each widget at its
rectangle with `@src()`. On [`zui.builder`](/guide/building-screens), a screen is a tree of nodes instead: you set
each node's props, and its events send messages to your app's `update`. The widget functions are still there, and
the builder calls them. So you can move an app over one screen at a time, and keep any part on widget functions in a
`custom` node.

The [examples](/guide/examples) were moved this way ([#868](https://github.com/forinda/z-ui/issues/868)), with their
tests unchanged. Read `examples/form.zig` or `examples/widgets.zig` next to this page.

## What maps to what

| Widget functions | Builder |
|---|---|
| `var l: zui.layout.Layout = .init(f.arena)`, `l.node(...)`, `l.solve(f.client)`, `l.rect(n)` | `ui.root()`, `ui.row()`, `ui.column()`, `ui.grid()`, `.mount(.{ ... })`; `render` lays it out |
| `.{ .width = .grow, .height = .fixed(h), .gap = gap }` in pixels times `f.scale` | `.set(.width, .grow)`, `.set(.height, .fixed(32))`, `.set(.gap, .sm)` in logical pixels and theme steps |
| `w.button(f, @src(), rect, "Save", .{ .kind = .primary })` returning `true` | `ui.button("Save").set(.kind, .primary).on(.click, .save)` |
| `w.checkbox(f, @src(), rect, "Wrap", &app.wrap, .{})` | `ui.checkbox("Wrap", .wrap)`: bound to the field by name, its type checked at compile time |
| `@src()` and `.key = k` for ids | paths in the tree; `.set(.key, id)` for rows that move |
| state changed where the widget returns | messages, in the order of the events behind them, to `update(app, msg)` or `update(app, f, msg)` |
| `f.draw(.{ .rect = ... })` for the background | done by `render` |

## A screen, before and after

Before: a label and a button in a padded column.

```zig
pub fn build(app: *App, f: *zui.Ui.Frame) !void {
    const w = zui.widgets;
    const s = f.scale;
    try f.draw(.{ .rect = .{ .bounds = .{ .x = 0, .y = 0, .w = f.width, .h = f.height }, .color = f.theme.colors.background } });
    var l: zui.layout.Layout = .init(f.arena);
    const col = try l.node(.none, .{ .dir = .column, .padding = .all(@round(f.theme.spacing.lg * s)), .gap = @round(f.theme.spacing.md * s) });
    const text = try l.node(col, .{ .content = try w.labelContent(f, "Hello", .{}) });
    const go = try l.node(col, .{ .content = try w.buttonContent(f, "Count") });
    l.solve(f.client);
    try w.label(f, l.rect(text), "Hello", .{});
    if (try w.button(f, @src(), l.rect(go), "Count", .{})) app.clicks += 1;
}
```

After: the same screen on the builder.

```zig
const Ui = zui.builder.Ui(App);
pub const Msg = enum { count };

pub fn update(app: *App, msg: Msg) void {
    switch (msg) {
        .count => app.clicks += 1,
    }
}

fn screen(_: *const App, ui: *Ui) void {
    _ = ui.root().set(.padding, .all(.lg)).set(.gap, .md).mount(.{
        ui.label("Hello"),
        ui.button("Count").on(.click, .count),
    });
}

pub fn build(app: *App, f: *zui.Ui.Frame) !void {
    try zui.builder.render(f, app, screen);
}
```

## Step by step

1. **Give the app a `Msg` and an `update`.** Each `if (try w.button(...))` body becomes a case of `update`. If the
   body needs the frame (a form's `next` or `submit`, `f.focus`, `f.setZoom`, `f.openUri`), write
   `update(app: *App, f: *zui.Ui.Frame, msg: Msg)`. The builder passes the frame when `update` takes three parameters.
2. **Turn the layout into nodes.** Each `l.node(parent, style)` becomes a `row`, `column` or `grid` mounted in its
   parent, with the style's fields set through `.set`. Sizes and gaps are logical pixels or theme steps (`.sm`,
   `.lg`, `.px(6)`): the builder multiplies them by the scale.
3. **Replace each widget call by its maker.** The props are the widget's `Options`, set by name. Pass values the
   widget changed through a pointer as bindings, which name the app field: `.wrap`, `.volume`, `.tab`. A radio group
   binds a `usize` or an enum.
4. **Move return values to `.on`.** Each event (`click`, `change`, `submit`, `close`, `sort`, `website`) sends the
   message you give it. Messages can carry data: `.on(.click, .{ .remove = link.id })`. A list or a tab bar sends its
   row's index with `.onIndex(.tag)`, and a move with `.onMove(.tag)`.
5. **Delete the background draw and the `@src()` ids.** `render` draws the background. Ids come from each node's
   place in the tree; keyed rows (`.set(.key, id)`) keep their state when they're reordered.

## Forms

`ui.formField(.form, "email", .{}, "Email")` builds a `zui.Form` field and its control, chosen by the value's type:

- text becomes a text field (`.control = .password` or `.text_area` for those);
- `bool` becomes a checkbox (`.control = .@"switch"` for a switch);
- `f64` becomes a number field;
- `usize` or an enum becomes a dropdown with `.options` (`.control = .segmented` for a segmented control).

`.on(.submit, msg)` sends when Enter is pressed in a text field. `.checking` names the spinner, and adds a `status`
node, while an async check waits.

For labels beside the fields, as `Options.label_rect` did, put each `formLabel(.form, path, text)` in a grid's `fit`
column, followed by its `formField(...).set(.beside, true)`. `formErrors(.form)` is the error summary. Calls such as
`form.next(f)`, `form.submit(f)` and `form.back(f)` go in `update(app, f, msg)`.

## Toolbars, menus and shortcuts

Register the frame's actions with `ui.actions(list)` and give `Msg` an `action: []const u8` field. Toolbars, menus,
the palette and the actions' shortcuts then reach `update` as `.{ .action = name }`. The list must outlive the screen
function: build it in `ui.f.arena`, or keep it in the app.

Actions are heard after the widgets are built. A shortcut that must act before them still calls
`zui.action.dispatch` itself, before `render`. In the Tasks example, Ctrl+S makes the date field take its text before
the issue is saved. Use only one of the two for a given frame's actions, because a key is heard once.

## What stays on widget functions

`ui.custom(ctx, draw)` takes a draw function that gets the node's rect: `fn (ctx, *Frame, Rect) !void`. Use it for
what the builder doesn't make:

- the dock, the find bar, the gutter and the window's own chrome;
- views laid out by their own code (a text area with spans and folds);
- navigation views and popups, which are pushed from a frame;
- a preferences dialog with sub-pages.

A value a custom part works out while it draws (the text of a status bar) goes in an app field. Nodes are built in
tree order, so a later `custom` reads the field after the first has set it: the widgets example's status bar is a
`custom` for that reason. Text made with `ui.fmt` in the screen function is formatted before anything is drawn, so it
shows the value from the frame before. Work such a value out before `render`, or read it in a later `custom`.

## Screen files

A screen that doesn't change shape can be a [screen file](/guide/building-screens#screens-as-files) (`hello.zon`), with
its props, bindings, messages, icons by name (`App.icons`) and styles. Lists, tables, menus, customs and the standard
dialogs take functions or pointers, so a file holds those as a `slot` that the app fills.

## Limits

- Actions are heard after the widgets (see above).
- A tab strip's panel takes its tab's label. A test that finds the panel by an empty label has to change.
- The builder's preferences dialog builds no sub-pages, and there is no navigation view or popup maker yet.

---
title: "Building screens"
description: "zui.builder: screens as chains on one node model. Make a node, set its props with one generic set checked at compile time, send messages on events, bind widgets to your app's fields, mount children; rows, columns and grids placed for you."
group: "Start"
order: 2
---

# Building screens

`zui.builder` composes a screen as chains ([#848](https://github.com/forinda/z-ui/issues/848)). You make a node,
set its props, say what message an event sends, and mount its children. `render` lays the tree out with
[`zui.layout`](/how-it-works/text-and-frames#layout), builds each widget at its place, and then hands the frame's
messages to your app's `update`. You write no rectangles and no `@src()`.

```zig
const zui = @import("zui");
const zb = zui.builder;

pub const App = struct {
    clicks: u32 = 0,

    pub const Msg = enum { clicked };

    pub fn update(app: *App, msg: Msg) void {
        switch (msg) {
            .clicked => app.clicks += 1,
        }
    }

    fn screen(app: *const App, ui: *Ui) void {
        _ = ui.root().set(.padding, .all(.xl)).set(.gap, .xl).mount(.{
            ui.label(ui.fmt("Clicked {d} times.", .{app.clicks})).set(.role, .title),
            ui.button("Click me").set(.kind, .primary).on(.click, .clicked),
        });
    }

    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        try zb.render(f, app, screen);
    }
};

const Ui = zb.Ui(App);
```

`build` is what `ui.run` calls, as for any zui app. The `hello` and `todo` examples are built this way.

## Make, set, on, mount

- **Make.** `ui.root()` is the screen's root: a column filling the window, less zui's title bar when it draws one.
  Under it go `row`, `column`, `grid`, `label`, `button`, `iconButton`, `checkbox`, `switch_`, `segmented`,
  `textField`, `dialog`, `tabs` and `custom`.
- **Set.** `.set(.prop, value)` sets one prop. The prop must be one of that kind's props, and the value of its type:
  `ui.label("x").set(.kind, .primary)` doesn't compile, and neither does `ui.row().set(.gap, true)`. A widget's props
  are its options (`.kind` and `.variant` on a button, `.placeholder` and `.max_len` on a text field, `.role` and
  `.wrap` on a label), so your editor completes them.
- **On.** `.on(.click, .save)` sends `.save` (a value of your `App.Msg`) when the button is clicked. A button has
  `click`; a checkbox, switch, segmented control and tabs have `change`; a text field has `change` and `submit`
  (Enter); a dialog has `close` (Escape). Another event, or a message `Msg` doesn't have, doesn't compile.
- **Mount.** `.mount(.{ a, b, c })` adds children in order. Only containers take children.

`Msg` is usually a tagged union, so a message can carry what it's about: `.on(.change, .{ .toggle = i })`. `update`
returns `void` or an error union; `render` returns its error. An app without `Msg` uses bindings only.

## Messages

`render` builds every widget first, then calls `update` once for each message, in the order of the input behind
them. Press Enter in a field and then click a button in the same frame, and `update` hears the field's `submit`
before the button's `click`, even if the button comes first in the screen. zui builds a frame that took input twice
before showing it; messages come from the first build only.

## Bindings

A widget can edit one of your app's fields directly. Name the field:

| Widget | Field type |
|---|---|
| `checkbox`, `switch_` | `bool` |
| `segmented`, `tabs` | `usize`: the chosen index |
| `textField` | `std.ArrayList(u8)`, grown with `App.gpa` |
| `dialog` | `bool`: open while true |

```zig
ui.checkbox("Wrap lines", .wrap_lines),
ui.textField("Name", .name).on(.submit, .save),
```

A field that doesn't exist, or has the wrong type, doesn't compile. The field is written while the widget is built,
so `update` sees the new value. A bound text field's list can grow, and move, while the frame is built: to show its
text somewhere else on the screen, copy it with `ui.fmt("{s}", .{app.name.items})`.

A checkbox or switch that is neither bound nor sends a message is an error from `render`: its toggle would go
nowhere.

Rows built in a loop can't name a field. Give them a value and a message:

```zig
for (app.items.items, 0..) |it, i| {
    _ = list.mount(.{ui.checkbox(it.text, null).set(.checked, it.done).set(.key, it.id).on(.change, .{ .toggle = i })});
}
```

## Sizes and spacing

Sizes are [`zui.layout.Size`](/how-it-works/text-and-frames#layout) in logical pixels; `render` multiplies them by
the window's scale:

- `.fit`: its content, the default;
- `.grow` or `.growBy(2)`: a share of what's left;
- `.fixed(420)`: exactly that;
- `.percent(25)`: of its parent's room;
- `.{ .kind = .grow, .min = 0 }`: one that may shrink past its content.

Spacing (`.gap`, `.padding`, a grid's `.row_gap`) is a theme step (`.xs`, `.sm`, `.md`, `.lg`, `.xl`, `.xxl`) or
pixels (`.px(6)`). Padding is `.all(.md)`, `.xy(.lg, .sm)` or per side: `.{ .top = .px(4) }`.

## Flex

Rows and columns lay out their children along a line, as CSS's flexbox does.

```zig
ui.row().set(.gap, .sm).set(.main_align, .end).mount(.{
    ui.button("Cancel").on(.click, .cancel),
    ui.button("Save").set(.kind, .primary).on(.click, .save),
}),
```

They take `main_align` and `cross_align` (`start`, `center`, `end`, `stretch`); a row also takes `wrap`.

## Grid

A grid takes `zui.layout`'s tracks as `.columns` and `.rows`: `.fit`, `.fr(n)` or `.fixed(px)`. Children are placed
for you, row by row, as CSS Grid's auto-placement places them, and rows are added as they're needed. Inserting a
field doesn't mean numbering the rows below it again.

```zig
// a form: labels as wide as the longest, fields take the rest
ui.grid().set(.columns, &.{ .fit, .fr(1) }).set(.gap, .lg).set(.row_gap, .sm).mount(.{
    ui.label("Name"),  ui.textField("Name", .name),
    ui.label("Email"), ui.textField("Email", .email),
    ui.row().set(.column_span, 2).set(.main_align, .end).set(.gap, .sm).mount(.{
        ui.button("Cancel").on(.click, .cancel),
        ui.button("Save").set(.kind, .primary).on(.click, .save),
    }),
})
```

A child spans with `.column_span` and `.row_span`. Set `.column`, `.row` or both only to take it out of the flow:
the others go round it. Children are built, and take Tab, in the order of their cells. In its area it sits by `.cell_main_align` and `.cell_cross_align` (stretch by default). Those
are named apart from a row's own `main_align`, which places that row's children.

## Ids and keys

Each widget's identity comes from its place in the tree: its parent's, then its kind and its place among its
siblings of that kind. So it keeps its focus, hover and caret from frame to frame, and a label you show above a field
while the user types doesn't move the field's. In a list that changes, give each row `.set(.key, id)` with the row's
own id (a database id, a hash of what it is), never its index. A keyed row keeps its identity wherever it moves, as
React's keys do.

## Dialogs and tabs

A dialog is bound to a `bool` and always mounted, open or not, anywhere in the screen (a tab page not shown too); its
state goes with the field it's bound to. Built while closed, it gives the focus back to what had it. Its first control takes the focus, Tab stays inside, and Escape sets the field to false and sends `close`. It
is 400 logical pixels wide unless you set `.width` (never wider than the window), and as tall as its content unless you
set `.height`. A dialog inside a dialog is an error.

```zig
ui.dialog("Settings", .settings_open).set(.width, .fixed(420)).on(.close, .closed).mount(.{ ... }),
```

Tabs are a tab strip over their children, one page per label (a different count is an error). Only the chosen page
is built.

## What the builder doesn't wrap

`ui.custom(ctx, draw)` calls `draw(ctx, f, rect)` at the node's rect, with any widget or drawing. `ctx` is copied.
The node is 0 × 0 unless you size it.

```zig
ui.custom(ui.fmt("{d} of {d} done", .{ done, total }), statusBar).set(.width, .grow).set(.height, .fixed(24)),
```

## Text and errors

Text is borrowed until `render` returns. String literals and your app's data live long enough. Text you format for
the frame goes through `ui.fmt`, which writes it into the frame's arena. Chains take no `try`: the first error
(running out of memory) is kept, and `render` returns it.

## Limits

- Messages only, no callbacks.
- Lists, tables, menus and the find bar go through `custom` for now.
- A container doesn't scroll or clip. `.set(.cut, true)` leaves out children that pass its end (along a row, past its
  right; down a column or grid, past its bottom). A dialog taller than the window isn't cut.
- A text field shows no label of its own: its first argument is its name for screen readers. Put a label beside it,
  or build `beginField` through `custom`.
- The window's minimum size isn't set from the screen's: set it with `window.setLimits`.
- A text field's fit width is 200 logical pixels; set `.width` to change it.
- A node without a key takes its identity from its place. One inserted before its siblings moves their state.
- Grids have no named areas and no dense packing.
- Screens saved as ZON files come with [#850](https://github.com/forinda/z-ui/issues/850).

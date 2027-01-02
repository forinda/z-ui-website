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

`Msg` is your app's list of things that can happen: "the button was clicked", "the draft changed". A widget sends
one with `.on`, and your `update` decides what it means. It's usually a tagged union, so a message can carry what
it's about: `.on(.change, .{ .toggle = i })`. `update` returns `void` or an error union; `render` returns its error.
An app without `Msg`, or with an empty one, uses bindings only. A larger app splits into
[components](/guide/components), each with a `Msg` of its own and an `Event` it tells the app.

### Modifiers and other buttons

`.onWith(event, msg, options)` narrows when a message is sent ([#1138](https://github.com/forinda/z-ui/issues/1138)):

```zig
ui.button("Delete").onWith(.click, .delete_forever, .{ .mods = .{ .shift = true } }),
ui.button("Open").onWith(.click, .open_beside, .{ .button = .middle }),
ui.label(name).onWith(.click, .{ .menu = i }, .{ .button = .secondary }),
ui.button("Start tour").onWith(.click, .tour, .{ .once = true }),
```

`.mods` is compared exactly by default (those held and no others, locks aside); `.match = .at_least` allows more,
and `.ignore` leaves some out of the comparison. `.button` catches a right or middle click over the node. `.once`
sends the message the first time only, while the node stays built. A `.button` on an event that isn't a click, or
`.match` without `.mods`, doesn't compile. Builder events don't bubble: each comes from its own widget.

A shortcut's key can be written with the platform's primary modifier (`Shortcut.primary`: Ctrl, Cmd on macOS), can
fire on repeats (`.repeat`), is matched by its physical key on a keyboard layout without Latin letters, and fires
nowhere while an input method is composing.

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

A column stretches its children across its width by default, as CSS's flex columns do
([#1158](https://github.com/forinda/z-ui/issues/1158)); `.set(.cross_align, .start)` gives each its fit width
instead. So do scroll views, panels and context menus, which lay their children out in a column.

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

They take `main_align` and `cross_align` (`start`, `center`, `end`, `stretch`); a row also takes `wrap`. Every option, with a picture of what it does: [Rows and columns](/how-it-works/reference/rows-and-columns).

More, on any node ([#1153](https://github.com/forinda/z-ui/issues/1153)):

- **`.margin`**: space outside it, in logical px, taken from its parent's flow. A negative margin pulls it over
  what's beside it.
- **`.overlay`**: laid over its parent, out of its flow, like CSS's `position: absolute`. `.{ .h = .start, .v = .end,
  .x = 16, .y = 36 }` puts an avatar over a cover's bottom-left corner, moved 16 right and 36 down.
- **`.aspect`**: its height is its width over this (`16.0 / 9.0` for a video's box).
- **`.group`**: while it's hovered, or the keyboard's focus is inside it, the [styles](/guide/styles-as-data) of
  what it holds take their `group_hover` and `group_focus` looks
  ([#1154](https://github.com/forinda/z-ui/issues/1154)): a tile's caption lights up wherever the pointer is on the
  tile.

On rows: **`.equal`** gives every child the same length whatever it holds (tabs of one width), and
**`.switch_below`** lays the children out as a column when the row is narrower than that many logical px (side by
side on a wide window, stacked on a narrow one).

On containers: **`.clip`** keeps what's inside within the container's box, like CSS's `overflow: hidden`
([#1157](https://github.com/forinda/z-ui/issues/1157)). Children are drawn only inside it (a panel's rounded
corners included) and take the pointer only there; the container's own shadow isn't cut. A picture takes
`.radius`, rounding its own corners (half its side makes a circle).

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

See [Grids](/how-it-works/reference/grids) for pictures of each. A child spans with `.column_span` and `.row_span`. Set `.column`, `.row` or both only to take it out of the flow:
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

## Every widget

Every widget has a maker (#862–#866): controls (`radioGroup`, `toggleButton`, `toggleGroup`, `slider`,
`numberField`, `searchField`, `progress`, `spinner`, `icon`, `richLabel`...), fields and pickers (`field`,
`formField`, `combobox`, `dropdown`, `dateField`, `timeField`, `colorButton`, `textArea`...), containers (`scroll`,
`panel`, `split`, `expander`, `viewStack`, `infoBar`, `statusBar`, `preferencesGroup` and its rows), collections
(`list`, `table`, `tabBar`), docks (`dock`, `dockLayout`, below), and actions, menus and dialogs (`toolbar`, `menuBar`, `menuButton`, `contextMenu`,
`palette`, `toasts`, `shortcutsDialog`, `aboutDialog`, `preferencesDialog`), and media (`picture`, `imageView`,
`pdfView`, `preview`: [Images, files and assets](/guide/images-files-and-assets)). Any node takes `.tooltip`. Text
draws in `ui.faces` ([Fonts](/guide/fonts)). Coming from widget functions:
[Migrating to the builder](/guide/migrating-to-builder).

## Docks

`ui.dock(.bind, make_panel)` puts dock areas ([Dock areas](/how-it-works/widgets#dock-areas)) around its one child,
the center (none, or more than one, is an error). `bind` names the app's `zui.widgets.Dock` field. Each area shown
builds its shown panel: the node `make_panel(app, ui, i)` makes for index `i` in the dock's panels. Dragging a tab
moves its panel in that list, so `i` moves with it: branch on `panels[i].id`, not on `i`.

`ui.dockLayout(.bind, panels, make_panel)` builds a [dock layout](/how-it-works/widgets#dock-layouts) of splits and
tab stacks: the app's `zui.widgets.DockLayout` field over `panels` (copied), each stack's shown panel made by
`make_panel` the same way, here by an index that stays. `.onIndex(.detached)` sends the panel's index once when it
leaves the layout (a tab let go outside the window, or a command); `update` opens a window for it or docks it back,
and sets `detached` to null.

```zig
// A dock's panels are its own: `i` indexes `app.dock.panels`.
fn dockPanel(app: *const App, ui: *Ui, i: usize) Ui.Node {
    if (std.mem.eql(u8, app.dock.panels[i].id, "terminal")) return ui.label("Terminal").node();
    return ui.label("Problems").node();
}

// A layout's are the list given to it: `i` indexes `app.panels`.
fn layoutPanel(app: *const App, ui: *Ui, i: usize) Ui.Node {
    return ui.label(app.panels[i].title).node();
}

ui.dock(.dock, dockPanel).mount(.{ui.label("Editor")}),
// or, with Msg's `detached: usize`:
ui.dockLayout(.layout, &app.panels, layoutPanel).onIndex(.detached),
```

`.stripActions(make_actions)` (a dock's only) builds the shown panel's own controls in its strip: the node
`make_actions(app, ui, i)` makes, `panels[i].actions_width` wide.

```zig
fn dockActions(app: *const App, ui: *Ui, i: usize) Ui.Node {
    if (!std.mem.eql(u8, app.dock.panels[i].id, "output")) return ui.row().node();
    return ui.button("Clear").on(.click, .clear_output).node();
}

ui.dock(.dock, dockPanel).stripActions(dockActions).mount(.{ui.label("Editor")}),
```

A panel's widgets keep their state by its id wherever it is docked. Both grow unless sized. The widgets' options are
props: `.set(.min, 120)` (the least an area or pane is, logical pixels), `.cap` (the share of the room a dock's area
may take, 0.5 by default) and `.edge` (how near the layout's edges a dropped tab docks across all of it).

## What the builder doesn't wrap

`ui.custom(ctx, draw)` calls `draw(ctx, f, rect)` at the node's rect, with any widget or drawing. `ctx` is copied.
The node is 0 × 0 unless you size it.

```zig
ui.custom(ui.fmt("{d} of {d} done", .{ done, total }), statusBar).set(.width, .grow).set(.height, .fixed(24)),
```

A widget of your own (a knob, a chart, a canvas) goes in a `custom` node: [Custom widgets](/guide/custom-widgets)
builds two from scratch.

## Screens as files

A screen can also be a `.zon` file of the same nodes: Zig's own data syntax, which a design tool can read and write
exactly. The keys are the props `.set` takes, by the same names. Here is `hello` as a file:

```zig
// hello.zon
.{ .column = .{ .padding = .xl, .gap = .xl, .cross_align = .start, .children = .{
    .{ .slot = .text },
    .{ .button = .{ .text = "Click me", .kind = .primary, .on_click = .clicked } },
} } }
```

```zig
pub const Slot = enum { text };

fn text(app: *const App, ui: *Ui) Ui.Node {
    return ui.label(ui.fmt("Clicked {d} times.", .{app.clicks})).set(.role, .title).node();
}

pub fn build(app: *App, f: *zui.Ui.Frame) !void {
    try zui.builder.show(f, app, @import("hello.zon"), .{ .text = text });
}
```

- **Kinds:** the top node is the screen's root: it fills the window, as `ui.root()` does. A file holds these, by the
  names of their makers in snake case:
  - layout: `row`, `column`, `grid`, `scroll`, `split`, `panel`, `expander`, `view_stack`, `separator`, `status_bar`;
  - text and pictures: `label`, `icon`, `picture`, `image_view`, `pdf_view`, `preview` (by `.asset` name);
  - buttons and choices: `button`, `icon_button` (`.icon` by name), `checkbox`, `switch`, `toggle_button`,
    `segmented`, `radio_group`, `tabs`, `tab_bar`, `dropdown`, `combobox`, `slider`;
  - fields: `field` (one control under a label), `text_field`, `search_field`, `text_area`, `number_field`,
    `date_field`, `calendar`, `time_field`, `color_button`, `color_picker`;
  - status: `progress`, `progress_ring`, `spinner`, `info_bar`;
  - preferences: `preferences_group` of `action_row`, `switch_row`, `combo_row`, `entry_row`, `spin_row`,
    `button_row`;
  - `dialog`, and `slot` for anything else.
- **Text:** `text` (labels, buttons, checks, rows, fields), `title` (dialogs, panels, expanders, preference groups),
  `labels` (segmented controls, tabs, tab bars, radio groups, dropdowns, comboboxes, view stacks). A text field's name
  is its `label` prop.
- **Messages:** `.on_click`, `.on_change`, `.on_submit` and `.on_close` take a value of `App.Msg`.
- **Bindings:** `.bind = .autosave` names a field of `App` of the type the kind binds: a `bool` (checks, switches,
  dialogs, expanders, info bars), a `usize` (segmented controls, tabs, radio groups, dropdowns, view stacks), a
  `std.ArrayList(u8)` (text fields and areas, search fields, comboboxes, entry rows), an `f32` (sliders, splits), an
  `f64` (number fields, spin rows), a `?PlainDate`, a `PlainTime`, a `Color`, a `?PdfView` or a `?Preview`.
- **Children:** containers always write `.children`, `.{}` for none.
- **Slots:** `.slot = .text` is filled by the function of that name you pass `show`: anything that depends on the app's
  state, such as lists, conditions and formatted text. Name the slots in `App.Slot`.
- **Values a chain writes with a function** are spelled out: sizes `.grow`, `.{ .fixed = 80 }` or `.{ .percent = 50
  }`; grid tracks `.fit`, `.{ .fr = 1 }`, `.{ .fixed = 60 }`; padding `.xl`, `.{ .pixels = 6 }` or `.{ .sides = .{
  .left = .sm, .top = .md } }`; spacing `.md` or `.{ .pixels = 6 }`.

`@import` checks the file when your app compiles. An unknown kind or prop, a message `App.Msg` lacks, a binding that
names no field of the right type, or a slot `show` isn't given a function for is a compile error that says where.

### Reading and writing files at run time

A design tool reads a screen while the app runs, with the same checks:

```zig
var problem: zui.builder.Problem = .{};
defer problem.deinit();
var loaded = zui.builder.load(App, gpa, bytes, &problem) catch |err| {
    if (err == error.ParseZon) std.log.err("{f}", .{problem.fmt("home.zon")}); // home.zon:3:14: error: ...
    return err;
};
defer loaded.deinit();
try zui.builder.show(f, app, loaded.screen, slots);
```

A file read at run time is untrusted. It is at most 1 MiB, nests at most 32 nodes deep and holds at most 4,096 nodes;
past those, `load` returns `TooLarge`, `TooDeep` or `TooManyNodes`. A grid's tracks and a segmented control's or tab
strip's labels count as nodes. Anything ZON doesn't have (brackets, operators, keywords) is `Malformed`, and anything
else wrong is `ParseZon` with the first 16 errors in `problem`, never a crash. A dialog can't be a screen's root.
`zui.builder.write(screen, writer)` writes a screen back: fields in a fixed order, those at their defaults left out.
What it writes loads back to the same screen, and writing that again gives the same bytes.

### Following a file as it's saved

`zui.builder.Live(App)` ([#725](https://github.com/forinda/z-ui/issues/725)) reads a screen file from a path, shows it,
and reads it again when it changes on disk (its size and modification time looked at twice a second), while you edit
it in a text editor or a designer saves it:

```zig
var live: zui.builder.Live(App) = try .init(gpa, "ui/main.zon");
defer live.deinit();
// each frame:
try live.show(f, &app, App.slots);
```

Widgets keep their state by their node's path, so a field keeps its text and the focus where the nodes around it
didn't move. A file that doesn't load (a half-done save) leaves the last good screen drawn and says why in an error bar
over it, with the `path:line:column: error:` of the problem. `zui.LiveStyles` follows a styles file the same way
([Styles as data](/guide/styles-as-data)).

### An app's own untrusted ZON

`load` and `zui.Styles.load` check a file's tokens before Zig's parser reads it, so a hostile file can't make the
parser recurse past a bound. An app reading ZON of its own (a project file, saved settings) can run the same check
first ([#1032](https://github.com/forinda/z-ui/issues/1032)):

```zig
try zui.builder.shallow(bytes, 32); // bytes: [:0]const u8; error.Malformed (a token ZON lacks), error.TooDeep
var diagnostics: std.zon.parse.Diagnostics = .{};
const project = try std.zon.parse.fromSlice(Project, .{ .gpa = gpa, .arena = arena, .source = bytes, .diagnostics = &diagnostics });
```

It refuses any token ZON lacks, a name not after a period but `true`, `false`, `null`, `inf` and `nan`, a `-` not
before a number, a number past 64 bytes, and braces nested past the limit.

## Text and errors

Text is borrowed until `render` returns. String literals and your app's data live long enough. Text you format for
the frame goes through `ui.fmt`, which writes it into the frame's arena. Chains take no `try`: the first error
(running out of memory) is kept, and `render` returns it.

## Limits

- Messages only, no callbacks.
- A panel not shown (an area hidden) isn't built, so its widgets' own state goes (a tab behind keeps it:
  [`Frame.retain`](/guide/components#keeping-a-hidden-pages-state)); so does the center's
  while an area is maximized. Dialogs inside a panel aren't built. A detached panel's window is the app's to open.
- The find bar, the gutter and popups go through `custom`
  ([Migrating to the builder](/guide/migrating-to-builder#what-stays-on-widget-functions)); navigation has a node of
  its own ([Navigation](/guide/navigation)).
- Only `scroll` scrolls. `.set(.clip, true)` hides what passes a container's box; `.set(.cut, true)` leaves out
  children that pass its end (along a row, past its right; down a column or grid, past its bottom). A dialog taller
  than the window isn't cut.
- A text field shows no label of its own: its first argument is its name for screen readers. Mount it in
  `ui.field(label)` for a label, a hint and an error.
- Actions (`ui.actions`) are heard after the widgets are built.
- The window's minimum size isn't set from the screen's: set it with `window.setLimits`.
- A text field's fit width is 200 logical pixels; set `.width` to change it.
- A node without a key takes its identity from its place. One inserted before its siblings moves their state.
- Grids have no named areas and no dense packing.
- Files hold no `custom` nodes, lists, tables, menus, docks or standard dialogs: put those in a slot.

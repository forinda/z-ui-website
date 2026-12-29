---
title: "Several ways to do one thing"
description: "Where zui offers more than one way to do the same thing, each way side by side, with when to pick which: screens as widget functions, builder chains or ZON files; dock layouts in code or saved text; styles in code or a file; text roles, spans and headings; media by name, from bytes or built in; untrusted ZON."
group: "Start"
order: 23
---

# Several ways to do one thing

Some things in zui can be written in more than one way: a screen as calls, as a chain or as a file; a dock layout as
calls or as saved text. Each way is the same machinery underneath, so they mix: a file's slot is a chain, a chain's
`custom` node calls widget functions. This page puts each way next to the others and says when to pick which. The
guides it links go further.

## Screens

### Widget functions

A widget is a function drawing into a rect you give it. You lay out the rects yourself (with `zui.layout` or by
hand) and read each widget's result where you call it.

```zig
pub fn build(app: *App, f: *zui.Ui.Frame) !void {
    const w = zui.widgets;
    try w.label(f, .{ .x = 16, .y = 16, .w = 200, .h = 24 }, "Clicked", .{ .role = .title });
    if (try w.button(f, @src(), .{ .x = 16, .y = 56, .w = 120, .h = 32 }, "Click me", .{})) app.clicks += 1;
}
```

### Builder chains

The same screen as nodes: the builder lays them out (flexbox and grid), gives each widget its id from its place, and
sends messages to `update` in the order the input came.

```zig
fn screen(app: *const App, ui: *Ui) void {
    _ = ui.root().set(.padding, .all(.xl)).set(.gap, .xl).mount(.{
        ui.label(ui.fmt("Clicked {d} times.", .{app.clicks})).set(.role, .title),
        ui.button("Click me").set(.kind, .primary).on(.click, .clicked),
    });
}
```

### A ZON file

The same nodes as data, imported (checked when the app compiles), loaded at run time (checked as it loads), or
followed as it's saved:

```zig
try zui.builder.show(f, app, @import("hello.zon"), .{ .text = text });            // imported
var loaded = try zui.builder.load(App, gpa, bytes, &problem);                      // at run time
var live: zui.builder.Live(App) = try .init(gpa, "ui/main.zon"); try live.show(f, &app, App.slots); // followed
```

**Which to use.** Chains for most screens. A file when the layout is data: a designer writes it, a tool generates it,
or you want to change it while the app runs. Widget functions inside a `custom` node, for what the builder has no node
for (a canvas, a gutter, a widget of your own). See [Building screens](/guide/building-screens) and
[Custom widgets](/guide/custom-widgets).

## Dock layouts

### Built in code

A dock layout (`w.DockLayout`) is plain data: a tree of splits and tab stacks, panels named by their index in your
list. Build the first one with calls:

```zig
var lay: w.DockLayout = .init(&.{ 0, 1 });     // one stack: panels 0 and 1 as tabs
try lay.dock(2, lay.root, .right);             // panel 2 in a new stack right of everything
try lay.dock(3, lay.stackOf(2).?, .bottom);    // panel 3 below panel 2's stack
try lay.dock(4, lay.stackOf(2).?, .center);    // panel 4 a tab beside panel 2
```

`dock(panel, target, side)` takes a node index: `lay.root`, or the stack `stackOf(panel)` finds. `.center` puts the
panel into that stack; a side puts it in a new stack beside the node, joining a split that runs that way or making
one. `close(panel)` takes one out and remembers where; `reopen(panel)` puts it back there. Dragging tabs does the same
at run time.

### Saved as text

To keep the layout between runs, write it and read it back:

```zig
try lay.write(app.panels, writer);                     // text such as (row 1 (stack 0 files) 1 (stack 1 a.zig))
var again = try w.DockLayout.parse(text, app.panels);  // ids you no longer have are dropped
```

`writeWindows` and `parseWindows` keep panels dragged out into windows of their own too.

**Which to use.** Code for the layout a new user starts with; the text for what they made of it. The text is a
save format, not a way to design a layout. The plain dock (`w.Dock`: panels on the left, right and bottom around a
center, as an editor's sidebars) is simpler when panels never need to be split freely. See
[Widgets › Dock layouts](/how-it-works/widgets#dock-layouts).

## Styles and themes

### In code

A `zui.Style` is a Zig value: laid over the theme for one widget, or pushed for a region.

```zig
ui.button("Delete").set(.style, .{ .colors = .{ .accent = red } })   // one widget, in a chain
try f.pushStyle(.{ .padding = 12, .control_height = 36 });            // a region, until f.pop()
```

### In a file

Named styles (and a theme) in a ZON file read at run time, named from widgets and screens:

```zig
var look = try zui.Styles.load(gpa, bytes, &problem);
ui.styles = &look;
ui.button("Save").set(.style_name, "primary")   // or f.style("primary") for a widget function
```

`zui.LiveStyles` follows the file as it's saved, in a Debug build.

**Which to use.** Code for a look that is part of the app's logic (red for a destructive button). A file for a look
someone else designs or that changes without a rebuild. See [Styling](/how-it-works/reference/styling) and
[Styles as data](/guide/styles-as-data).

## Text

- **A label's role.** `.title`, `.heading`, `.body`, `.caption` give size, weight and colour from the theme's type
  scale, like HTML's h1, h2, p and small: `w.label(f, rect, "Account", .{ .role = .heading })`. A title and a heading
  are headings to screen readers (levels 1 and 2; `.level` sets another).
- **A label's own size, weight or colour.** For text that only looks different (a big number): `.size`, `.weight`,
  `.color`, its role left `.body`.
- **Spans.** Bold, italic, a colour or a link inside one piece of text: `w.richLabel` with `Span`s, like `<strong>`,
  `<em>` and `<a>`. `.heading = 2` makes the whole a heading (a Markdown heading).
- **Text areas.** Spans with backgrounds and underlines over text the user edits or reads (code), and folds.

See [Themes › Type scale](/guide/themes#type-scale), [Fonts](/guide/fonts) and
[Screen readers › Headings](/how-it-works/screen-readers#headings).

## Pictures and documents

- **By name.** `ui.assets.addFile(name, path)`, `addBytes`, `addCopy`, then `f.asset(name)` or the builder's
  `ui.picture(name)`: decoded off the frame thread, kept within a budget, a file loaded again when it changes.
- **Built in.** `assetSet` in `build.zig` turns a folder into a module checked at build time;
  `ui.assets.addEmbedded(@import("assets"))` registers it.
- **From bytes, yourself.** `zui.media.load(gpa, bytes, .{})` decodes at once on your thread and gives you the `Media`
  to keep and free.

**Which to use.** Built in for the app's own art, by name for the user's files, `media.load` for a tool that processes
files rather than shows them. See [Images, files and assets](/guide/images-files-and-assets).

## Untrusted ZON

- `zui.builder.load` for a screen file, `zui.Styles.load` for a styles file: each checks its file whole and says where
  it's wrong.
- `zui.builder.shallow(bytes, limit)` for ZON of your own (a project file): the same token check those run, before you
  hand the bytes to `std.zon.parse`.

See [Building screens › An app's own untrusted ZON](/guide/building-screens#an-apps-own-untrusted-zon).

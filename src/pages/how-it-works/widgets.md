---
title: "Widgets"
description: "zui's widgets: plain functions that draw into a rectangle, what there is so far, and how they fit together."
group: "Layers"
order: 6
---

# Widgets

A widget is a function. It takes the frame, the rectangle it goes in, what it shows and its options, then draws,
handles its input and returns what happened (a click, a changed value). Values stay in the app.

```zig
fn build(app: *App, f: *zui.Ui.Frame) !void {
    const w = zui.widgets;
    if (try w.button(f, @src(), .{ .x = 8, .y = 8, .w = 80, .h = 28 }, "Open", .{ .kind = .primary })) app.open();
    _ = try w.checkbox(f, @src(), .{ .x = 8, .y = 44, .w = 160, .h = 24 }, "Word wrap", &app.wrap, .{});
}
```

## What there is

- **Basics:** label (one line or wrapped), icon, image, separator.
- **Controls:** button, icon button, checkbox, switch, radio, slider, progress bar.
- **Text field:** a single line, with selection, word moves, clipboard and input methods.
- **Popups:** placed next to an anchor and flipped to fit; Escape or a click outside closes them.
- **Workbench:** split panes with a draggable divider, tabs, panels, a status bar.
- **Lists and trees:** any number of rows, only those in view built; a row of a tree is indented, with an arrow that
  opens and closes it.

```zig
var l = try w.beginList(f, @src(), rect, files.len, &app.selected, .{ .label = "Files" });
while (try l.next()) |row| try w.label(f, row.rect, files[row.index], .{});
if ((try l.end()).activated) |i| app.open(files[i]);
```

A list of a million rows costs what the dozen in view cost. Click a row to select it; focused, the arrows, Page Up/Down
and Home/End move the selection and scroll it into view, Enter activates it. In a tree, Right and Left ask to open and
close the selected row: the app owns the tree and shows the rows of its open folders.

- **Command palette:** a field over a list in a popup. Typing filters the items by fuzzy match, best first, the
  matched letters highlighted.

```zig
if (try w.palette(f, @src(), &app.palette_open, gpa, &app.query, items, .{})) |i| app.run(items[i]);
```

Up and Down move through the matches while typing; Enter or a click chooses; Escape closes. Opening it focuses the
field, closing it gives the focus back. The matcher, `zui.fuzzy`, works alone too: "sf" scores `save_file` above
`asfx` (word starts and runs of letters count for more).

- **The window's frame:** a title bar with minimize, maximize and close buttons, and borders that resize the window.
  zui draws them itself when the desktop leaves that to the app (GNOME) and asks the desktop to when it offers (KDE,
  Sway). Drag the bar to move the window, double-click it to maximize, right-click it for the window menu. A button
  the desktop doesn't support is hidden; borders go when the window is maximized or tiled.

An app that wants its own title bar, with tabs or menus in it as editors have, says so and places zui's pieces:

```zig
ui.decorations = .app; // the whole window is content; zui keeps the resize borders
// in build:
const controls = try w.windowControls(f, @src(), bar, .{}); // minimize, maximize, close at the right
try w.dragArea(f, @src(), .{ .x = bar.x, .y = bar.y, .w = bar.w - controls, .h = bar.h }, .{});
try myTabs(f, bar); // built after the drag area, so it takes the clicks
```

## Highlights

- **Keyboard first.** Tab and Shift+Tab move focus; Space and Enter activate; arrows move sliders and tabs. A focus
  ring shows where you are.
- **Themed and readable.** Colours come from the theme, and text and edges meet WCAG contrast in dark and light.
- **Described.** Every widget adds itself to the semantic tree with a role, label, value and state, so tests and
  agents can find it.
- **HiDPI.** Sizes are logical pixels, scaled per window.

## Limits

- The text field has no undo, password masking or caret blink, and lays out left to right.
- The resize borders sit inside the window's edge, a few pixels wide, with no shadow around the window.
- No menus, dropdowns, tooltips or modal dialogs yet ([#60](https://github.com/forinda/z-ui/issues/60)).
- List rows are all the same height, and one row is selected at a time (no multi-select, type-ahead or drag).
- Sliders are horizontal only. Tabs are clipped, not scrolled.

API: [zui reference](https://forinda.github.io/z-ui/).

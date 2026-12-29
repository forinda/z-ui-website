---
title: "Widgets"
description: "zui's widgets: plain functions that draw into a rectangle, what there is so far, and how they fit together."
group: "Layers"
order: 10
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

- **Basics:** label (one line or wrapped), icon, image (still, or an animation played by the frame clock), separator.
- **Viewers:** an image view (zoom, pan, a pixel grid) and a PDF view (pages read as they scroll into view, zoom,
  find): see [Image and PDF views](#image-and-pdf-views).
- **Controls:** button, icon button, checkbox, switch, radio, slider, segmented control, toggle button and toggle
  group, badge, toolbar, color picker and color button ([color pickers](#color-pickers)), calendar, date field
  and time field ([date and time pickers](#date-and-time-pickers)), time label ([time labels](#time-labels)).
- **Progress:** a progress bar (filled to a fraction, or indeterminate), a progress ring and a spinner.
- **Expander and accordion:** a header that shows or hides the content under it; several stacked, optionally one open
  at a time.
- **Preferences and about:** a settings page's rows in groups, as libadwaita draws them, and an about dialog (see
  [Preferences and the about dialog](#preferences-and-the-about-dialog)).
- **Text field:** a single line, with selection, word moves, clipboard, input methods, undo, a password mode and a
  blinking caret.
- **Text area:** several lines, wrapped at its width, for messages and notes; styled spans, a gutter of line numbers and markers beside it, a find bar above it, folded line ranges and several carets.
- **Popups:** placed next to an anchor and flipped to fit; fitting on neither side, shrunk to the roomier side, never
  over the anchor. Escape or a click outside closes them.
- **Combobox and multi-select:** a field that filters a list of options as you type; picks as chips (see
  [Comboboxes](#comboboxes)).
- **Workbench:** split panes with a draggable divider (two, or any number: see [Splits](#splits)), tabs (scrolling, closable and reorderable: see [Tabs](#tabs)),
  panels, a status bar.
- **Lists and trees:** any number of rows, only those in view built; a row of a tree is indented, with an arrow that
  opens and closes it.

```zig
var l = try w.beginList(f, @src(), rect, files.len, &app.selected, .{ .label = "Files" });
while (try l.next()) |row| try w.label(f, row.rect, files[row.index], .{});
if ((try l.end()).activated) |i| app.open(files[i]);
```

A list of a million rows costs what the dozen in view cost. Click a row to select it; focused, the arrows, Page Up/Down
and Home/End move the selection and scroll it into view, Enter activates it. In a tree, Right and Left ask to open and
close the selected row: the app owns the tree and shows the rows of its open folders. Given an anchor, Shift+click and
Shift with the keys select a range of rows (from zui 0.3.0).

- **Tables:** a header of columns over a list's rows. A column is fixed, as wide as its title, or shares what is left,
  each within a least and most width. Drag a column's edge to resize it; click a title to sort by it, again for the
  other way. The table says which column and direction, and the app sorts its rows. Tables come in zui 0.3.0, like
  ranges.

```zig
const columns = [_]w.Column{
    .{ .label = "Name", .width = .{ .grow = 1 } },
    .{ .label = "Size", .width = .{ .fixed = 80 } },
};
var t = try w.beginTable(f, @src(), rect, &columns, files.len, &app.selection, &app.sort, .{ .label = "Files" });
while (try t.next()) |row| {
    try w.label(f, try row.cell(0), files[row.index].name, .{});
    try w.label(f, try row.cell(1), files[row.index].size, .{});
}
if ((try t.end()).sorted) app.sortBy(app.sort.?);
```

Rows select as a list's, a range with Shift. Columns wider than the table scroll sideways, the header with them.
The semantic tree describes it as a grid of rows, column headers (with the sort direction) and cells; screen readers
on Linux see it as a table ([AT-SPI](/how-it-works/screen-readers)), on Windows and macOS in zui v1.0.

- **Command palette:** a field over a list in a popup. Typing filters the items by fuzzy match, best first, the
  matched letters highlighted.

```zig
if (try w.palette(f, @src(), &app.palette_open, gpa, &app.query, items, .{})) |i| app.run(items[i]);
```

Up and Down move through the matches while typing; Enter or a click chooses; Escape closes. Opening it focuses the
field, closing it gives the focus back. The matcher, `zui.text.fuzzy`, works alone too: "sf" scores `save_file` above
`asfx` (word starts and runs of letters count for more).

The palette and the combobox rank again only when what's typed or an item changes, so a palette over a project's
files doesn't rerank while it sits open (a frame then only checks the labels against the kept ranking: 0.23 ms for
12,000). Items the query can't match are passed over before they're scored: ranking 12,000 synthetic paths takes
6.4 ms a keystroke (median; up to about 16 ms on a one-letter query, which nearly every path matches) on a Ryzen 5
5600G, in zui's own benchmarks (`zig build bench -- --filter rank_paths` in the z-ui repository). `Frame.rank`
keeps a ranking the same way for a widget of your own.

- **Number field:** a text field holding a number. Typing sets it, kept within its minimum and maximum; Up and Down,
  and the wheel while it has the focus, step it. Text that isn't a number stays as typed, marked invalid by a 2 px
  edge in the theme's `invalid` color and the alert icon (not by colour alone), and the value waits until it's fixed. Off the keyboard the text shows the value with its decimals.
  The number field and toasts come in zui 0.3.0, like tables.

```zig
if (try w.numberField(f, @src(), rect, &app.font_size, .{ .label = "Font size", .min = 6, .max = 72, .step = 1 })) app.relayout();
```

- **Info bars:** a message above content with a severity, action buttons and a close, sliding in and out (see
  [Info bars](#info-bars)).
- **Form fields:** a label, hint and error around any control, for screen readers too (see
  [Form fields](#form-fields)). [Forms](/guide/forms) (`zui.Form`) build them from a struct of values, and
  `w.formErrors` lists a form's problems in an alert, each a link to its field.
- **Toasts:** short messages over the window's bottom right corner, newest lowest. Each goes after its time, on Escape
  (the newest first), or when its action button is pressed. Four are up at most: a fifth pushes out the oldest, its
  time left or not. The app keeps them in a `Toasts` and draws them last in the frame. The semantic tree describes
  each as a status message; screen readers hear them in zui v1.0.

```zig
_ = app.toasts.show("File deleted", .{ .action = "Undo" }); // anywhere: from a key, a background task's result
if (try w.toasts(f, @src(), &app.toasts)) |id| app.undo(id); // last in the frame
```

- **Text area:** the text field's editing over wrapped lines. Up and Down keep the column the caret had, Page Up and
  Page Down move by what fits, and the area scrolls to keep the caret in view. Enter starts a new line and Ctrl+Enter
  submits. Give it a `TextHistory` and Ctrl+Z undoes, with typed words undone one at a time. It can be read-only, have
  a maximum length and show a placeholder (one too long for the area ends in an ellipsis,
  [#1001](https://github.com/forinda/z-ui/issues/1001)).

```zig
const r = try w.textArea(f, @src(), rect, gpa, &app.note, .{ .placeholder = "Write a note", .history = &app.history });
if (r.submitted) app.send(); // Ctrl+Enter
```

The app keeps the text and its history, as with the text field; after changing the text itself, it calls
`history.clear()`.

- **Menus:** a list of items in a popup, each with an optional shortcut shown at the right, a check mark, or a line
  between groups. An item with `items` opens a submenu beside it, one level deep. Four ways to open one: a right click (`contextMenu`), a control showing one choice of several
  (`dropdown`), a row of titles (`menuBar`), and the app itself (`popupMenu`: below an anchor while the app's `open`
  is set, from a key or a command, its first item highlighted, the keys back to the owner as it closes).

```zig
if (try w.menuBar(f, @src(), bar, &.{
    .{ .label = "File", .items = &.{ .{ .label = "Save", .shortcut = "Ctrl+S" }, .{ .label = "Quit" } } },
    .{ .label = "View", .items = &.{
        .{ .label = "Wrap lines", .checked = app.wrap },
        .{ .label = "Zoom", .items = &.{ .{ .label = "In" }, .{ .label = "Out" } } },
    } },
}, .{})) |choice| app.run(choice.menu, choice.item, choice.sub); // sub: the submenu's item, or null
_ = try w.dropdown(f, @src(), rect, &.{ "Small", "Medium", "Large" }, &app.size, .{ .label = "Size" });
```

A menu takes the keyboard while open (Up, Down, Home, End, Enter) and gives it back when it closes. A submenu opens
when its item is pointed at, leaving the keyboard with its menu, or with Right or Enter, which move the keyboard into
it; Left or Escape closes just the submenu. In a menu bar, pointing
at another title or pressing Left and Right moves to the next menu. `contextMenu` returns a pick: `.item`, and
`.sub` for a choice in a submenu.

A menu taller than the room beside its anchor scrolls, as GTK 4's `GtkPopoverMenu` does (its items in a scrolled
window, so a scrollbar rather than GTK 3's scroll arrows): the wheel scrolls it, a thin overlay scrollbar shows how far
along it is, and the highlighted item is kept in view when the menu opens (a dropdown opens on its choice) and as
Up, Down, Home and End move it. Every menu does this, being one piece: context menus, dropdowns, the menu bar's
menus, submenus and a toolbar's more menu. The combobox's list and the palette already scroll (they are lists).

In [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#679](https://github.com/forinda/z-ui/issues/679)): two more ways to open one. A menu
button (GTK's `GtkMenuButton`, WinUI's `DropDownButton`) is a button with a chevron that opens its menu below it, on a
click or Space, Enter or Down; text, an icon (`.icon`) or both, an icon-only one named by `.label`. A split button
(`AdwSplitButton`) is two: its main part acts as a button, its arrow opens more choices. Each part is a Tab stop, and
Alt+Down on the main part opens the menu too. Both are buttons for screen readers, the opener marked as having a popup
and expanded while it shows; the focus comes back to the part that opened it.

```zig
if (try w.menuButton(f, @src(), rect, "Sort", &.{ .{ .label = "Name" }, .{ .label = "Date" } }, .{})) |p| app.sortBy(p.item);
const r = try w.splitButton(f, @src(), rect, "Save", &.{ .{ .label = "Save As…" }, .{ .label = "Save All" } }, .{});
if (r.pressed) app.save();
if (r.pick) |p| app.saveOther(p.item);
```

From the keyboard, F10, or Alt pressed and released alone, puts the keyboard on the menu bar's first title; Left and
Right move along, Down or Enter opens the menu, Escape goes back. A `&` in a title marks its letter: `"&File"` shows
as File, F underlined while Alt is held, and Alt+F opens it. The Menu key or Shift+F10 opens a context menu below the
focused widget. An app that binds those keys itself turns this off with `.keys = false`; one that only wants F10 sets `.f10 = false`,
and Alt alone and Alt+letter still reach the bar. With a modal dialog up, none
of them reach what's beneath it.

A menu bar can be hidden, as an app's "Menu Bar" switch in its View menu does
([#1043](https://github.com/forinda/z-ui/issues/1043)). With `.hidden = true` it isn't drawn and takes no room: in
the builder its node is 0 high. F10, Alt alone or Alt+letter still reach it. The bar then shows over what's below it,
at its place, with the keyboard on its first title or the menu named open. It hides again once the keyboard leaves
it: after a choice, after Escape on its titles, or after a press outside that closes its menu. Escape inside an open
menu still goes back to its title first. Screen readers find the bar only while it shows. The widgets example's
View › Menu Bar toggles it.

```zig
if (try w.menuBar(f, @src(), bar, &.{ .{ .label = "&File", .items = &file }, .{ .label = "&Edit", .items = &edit } }, .{})) |c| app.run(c);
```

- **Dialogs:** a panel in the middle of the window, which dims behind it and takes no clicks until the dialog closes.
  Its first control has the focus, Tab stays inside it, Escape closes it.

```zig
if (try w.beginDialog(f, @src(), &app.renaming, 320, 160, .{ .title = "Rename" })) |dlg| {
    // the dialog's content, in `dlg.rect`
    try dlg.end();
}
```

- **Tooltips:** a short text below a widget once the pointer has rested on it, or Tab has focused it, for half a
  second. A press, moving on, or a popup opened over the widget hides it. Shown by the pointer, it is hoverable: the
  pointer may leave the widget for the tooltip, across the gap between them, and it stays (someone reading a long one
  under a screen magnifier). There its box takes the hover and clicks from what lies beneath; a press or the wheel on it
  hides it. Shown by the focus alone, it takes nothing and goes with the focus. Escape alone (not with Shift, Ctrl, Alt or Super) hides it too, shown by the pointer
  or the focus, without moving either ([WCAG 2.2's Content on Hover or Focus, 1.4.13](https://www.w3.org/TR/WCAG22/#content-on-hover-or-focus)): it stays hidden until
  whatever showed it ends: the pointer leaving the widget (and the tooltip) and, if the focus showed it too, the focus moving, and Tab back to the widget shows it again. A tooltip takes the key
  only when its own widget has the focus (a dialog it's in stays open; the next Escape closes it); shown by the
  pointer over another widget, it hides and the key goes on to the focused one (a field, a popup, a dialog), as GTK
  and Qt pass a key on. With no tooltip showing, Escape goes to the focused widget as always. The text also
  describes the widget in the semantic tree, so a screen reader reads it with the widget, shown or not. An idle
  window stays idle while it waits: zui asks for one frame when the wait is over. A tooltip finds its widget as the
  one built just before with its rect; `.widget` names it by id instead, and `.widget = .none` says there is none
  (a picture), so the tooltip never binds to another widget that happens to share the rect. Long text wraps:
  past `.max_width` (360 logical pixels, or the window's width when that's narrower; `null` keeps one line) it
  breaks onto more lines, as GTK and Qt wrap
  theirs, newlines always start a line, and the box grows down, or shows above the widget when there's no room
  below. A language server's hover fits, a paragraph or more. Text the app can only look up once the pointer rests
  (that hover, a link preview) is built empty with `.due = &flag`: zui sets it the one frame the delay is over,
  with the pointer on the widget and nothing over it (the focus alone never makes it due: there's nothing to show
  yet), and the text given in a later frame shows at once; leaving, a press or a key starts the wait over. Both planned for
  [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11).

- **The window's frame:** a title bar with minimize, maximize and close buttons, and borders that resize the window.
  zui draws them itself when the desktop leaves that to the app (GNOME) and asks the desktop to when it offers (KDE,
  Sway). Drag the bar to move the window, double-click it to maximize, right-click it for the window menu. A button
  the desktop doesn't support is hidden; borders go when the window is maximized or tiled.

An app that wants its own title bar, with tabs or menus in it as editors have, says so and places zui's pieces:

```zig
ui.title_bar = .app; // the whole window is content; zui keeps the resize borders
// in build:
const left = try w.windowControlsStart(f, @src(), bar, .{}); // the desktop's buttons for the left, if any
const right = try w.windowControls(f, @src(), bar, .{}); // and for the right
try w.dragArea(f, @src(), .{ .x = bar.x + left, .y = bar.y, .w = bar.w - left - right, .h = bar.h }, .{});
try myTabs(f, bar); // built after the drag area, so it takes the clicks
```

The buttons go where the desktop puts its own, in its order: GNOME's `button-layout` setting, read through the
Settings portal (`f.system.button_layout`), such as `close,minimize,maximize:` for all three on the left. Each call
draws its side's buttons and returns the width they took, 0 when there are none. Without the setting (KDE, or no
portal) all three are at the right, minimize, maximize, close.

An app with unsaved work can ask before the window closes. By default a close (Alt+F4, the desktop's title bar, zui's
close button) ends `ui.run` after one last frame, so an app that doesn't ask can't keep its window open by mistake.
With `ui.confirm_close = true` the frame hears `f.close_requested` instead, and the window stays open until the app
calls `f.closeWindow()`, in that frame or a later one:

```zig
ui.confirm_close = true;
// in build:
if (f.close_requested) {
    if (app.unsaved) app.asking = true else f.closeWindow();
}
if (try w.beginDialog(f, @src(), &app.asking, 320, 160, .{ .title = "Save changes?" })) |dlg| {
    // Save, Discard (both end with f.closeWindow()), Cancel (app.asking = false)
    try dlg.end();
}
```

A close asked again while the dialog shows arrives the same way. `f.closeWindow()` also works without
`confirm_close`, for a Quit command of the app's own. Every close goes through one path in the frame loop: the
compositor's `xdg_toplevel.close` and zui's close button both queue a `close` event. When the window is hidden (no
frame callback comes), the app still hears the close at once in a frame that isn't shown; its dialog shows when the
window can draw again. A headless window's close at the end of the time it was given is not asked: the run ends.

## Buttons

`w.button` and `w.iconButton` take a `kind` (`.normal`, or `.primary`: the accent) and, planned for [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11)
([#699](https://github.com/forinda/z-ui/issues/699)), a `variant`: `.filled` (the default), `.outline` (no fill, a
1 px edge and the label in the kind's color) or `.flat` (no fill or edge until hovered, as libadwaita's `.flat`, for
toolbars and dialog footers). Hovered, outline and flat buttons fill with `control`, fading in. A destructive
outline, like a settings page's red "Reload", is a primary outline button with a red accent (a style):

```zig
const red: zui.Color = if (f.theme.scheme == .dark) .hex(0xff7b63) else .hex(0xc01c28);
if (try w.button(f, @src(), rect, "Reload", .{ .kind = .primary, .variant = .outline, .style = .{ .colors = .{ .accent = red } } })) reload();
if (try w.button(f, @src(), help_rect, "Help", .{ .variant = .flat })) app.help_open = true;
```

The colors are pairs the theme audit already checks (text and the accent on the background, surface and `control`;
the border at 3:1), so high contrast raises them with the rest. Menu buttons and split buttons take the same
`variant`. A screen reader hears a button either way.

## Search fields

In [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#680](https://github.com/forinda/z-ui/issues/680)). A search field filters as one types,
as GTK's `GtkSearchEntry`: a search icon at the start, a clear button at the end while it holds text.

```zig
const r = try w.searchField(f, @src(), rect, gpa, &app.query, .{});
if (r.changed) app.filter(app.query.items);
```

- **Its change comes a moment after the typing stops** (`.delay_ms`, 150 ms as GTK's), so a long list isn't filtered
  again at every key; at once on Enter (`r.submitted` too) and when it's emptied: the clear button, Escape, the last
  character deleted.
- **Escape** clears it. A second Escape, with it empty, is left to the app (closing a search bar).
- **Screen readers** hear a search box (WAI-ARIA's searchbox; AT-SPI's entry, as GTK's search entry), named Search
  unless `.label` says otherwise. The clear button takes a click, not a Tab stop.
- **Sending the focus to it** (Ctrl+F, typing elsewhere in a list) is the app's: `f.focus(r.id)`, `f.focusAfter`.

## Text fields

The text field gained what people expect of one ([#421](https://github.com/forinda/z-ui/issues/421)):

```zig
// Undo: the app keeps the history beside the text, as with the text area.
const r = try w.textInput(f, @src(), rect, gpa, &app.name, .{ .history = &app.name_history });
// A password: bullets on screen and for screen readers.
_ = try w.textInput(f, @src(), pw_rect, gpa, &app.password, .{ .password = true, .label = "Password" });
```

- **Undo and redo.** With a `TextHistory`, Ctrl+Z undoes and Ctrl+Shift+Z or Ctrl+Y redoes, as in the text area:
  typed letters are one edit up to a space, a caret move ends one, and a paste is an edit of its own. After changing
  the text itself, the app calls `history.clear()`.
- **Clicks.** A double click selects the word under the pointer (or the run of spaces and punctuation there), a
  triple click the whole line, and a fourth starts over. Two presses count as one double click when they come within
  the desktop's double-click time (`ui.system.double_click_ms`, else 400 ms) and 3 logical pixels of each other.
  Shift+click moves the caret and keeps the selection's other end.
- **Caret blink.** The caret blinks at the desktop's pace (`ui.system.caret_blink` and `caret_blink_ms` from the
  Settings portal; GTK's 1200 ms when there is no desktop): on for half, off for half. Any input shows it at once and
  starts the blink over. After 10 s without input it holds still, as GTK's `gtk-cursor-blink-timeout` does, so an idle
  window asks for no frames. It holds still too when the desktop turns blinking off, the window isn't focused, or text
  is selected. The blink asks for a frame only at each change (`f.redrawIn`), never every frame. GTK 4 blinks under
  reduced motion too (it reads only `gtk-cursor-blink`), and so does zui: turning blinking off is its own setting.
  A text area's carets blink the same way, all together. An app drawing its own caret (a code view) blinks it alike
  with `w.caretBlink(f, &blink, focused, input, selected)`, a `w.CaretBlink` kept in its state: true when the caret
  shows this frame ([#642](https://github.com/forinda/z-ui/issues/642)).
- **Password mode.** `.password = true` hides the text as GTK's password entry does: a bullet (•) is drawn for each
  character; the semantic tree gets the bullets as the value and the role `password_input`, which screen readers see
  as AT-SPI's password text, so the text itself never leaves the field. Copy and cut do nothing, there is no undo
  (no history keeps the password), word moves and a double click take the whole text (they would show where the
  words are), and no input method takes its keys: they go straight to the field. The field never starts a
  drag, so the text can't be dragged out.
- **Primary selection.** As in GTK, text selected in a field or a text area (read-only too) becomes the desktop's
  primary selection once the selection is made: at the end of a drag, after a double click or a Shift+arrow, once
  per selection (`f.copyPrimary`). A middle click on a field pastes the primary selection where it lands and focuses
  the field; the clipboard is left as it is. A selection still being read from another app goes in when its `paste`
  event comes. A password field never sets the primary selection, so a password can't leave by being selected. Not in
  a read-only area or a disabled field. The caret moves to the click point first, so a middle click inside the field's
  own selection pastes beside it, not over it (GTK pastes over it).
- **The text at each event.** The field takes all of a frame's events before its caller sees them, so a caller that
  acts on the field's keys in order (a find bar's replace) asks for `Options.texts`:
  `Result.texts[0]` is the text before the frame and `texts[n + 1]` the text after event `n`, so `texts[n]` is what
  event `n` met. They are copies in the frame's arena, one shared by the events that left the text as it was. Off by
  default (empty).
- **Keys of the caller's own.** A caller that edits the text on some keys itself (a combobox's Escape, its picks)
  passes `Options.on_key`: the hook gets each key before the field acts on it, with the text as it is at that moment,
  and says whether it took the key. Its edits and the field's typing then happen in event order.
- **Shortcuts.** A focused field keeps the keys it uses from [actions](/how-it-works/widgets#actions-and-shortcuts), Ctrl+Z and Ctrl+Y
  among them, whether or not it has a history; a password field keeps the same keys, and a text area keeps Ctrl+Page Up and
  Ctrl+Page Down, which move its caret (a one-line field leaves them to the app, for switching tabs).

## Styled spans in text areas

A text area draws byte ranges of its text its own way ([#453](https://github.com/forinda/z-ui/issues/453)): an
editor's syntax colours, a find bar's hits, a checker's diagnostics. zui knows no language: the app works out the
ranges and passes them every frame.

```zig
const syn = f.theme.syntax;
const spans = [_]w.TextAreaSpan{
    .{ .start = 0, .end = 2, .color = syn.get(.keyword).color, .bold = syn.get(.keyword).bold },
    // A search hit: a background, given after the colours.
    .{ .start = hit, .end = hit + 6, .background = f.theme.colors.accent.fade(0.35) },
    // A diagnostic: a wavy underline in the theme's error colour.
    .{ .start = bad, .end = bad + 14, .underline = .{ .kind = .wavy, .color = f.theme.colors.invalid } },
};
_ = try w.textArea(f, @src(), rect, gpa, &app.code, .{ .read_only = true, .spans = &spans });
```

- **A span** has `start` and `end` bytes in the whole text, a `color`, `bold`, `italic`, an `underline` (`none`,
  `straight`, `wavy`, with a colour; null takes the text's) and a `background`.
- **Overlaps.** Spans come in any order and may overlap. The text area resolves them into stretches that don't:
  for colour, background and underline, the last span in the list that sets one wins; bold and italic hold where any
  span sets them. So syntax colours go first and search hits after.
- **Bad ranges.** A span is cut to the text and its ends moved back to a character's start; one left empty or reversed is
  dropped. Spans the app worked out before the user typed may point past the end: they are cut, never a fault. The
  frame that took the typing is built again before it is shown, so the app's next spans match the text.
- **Shaping.** Bold and italic change the glyphs, so a paragraph with them is shaped with its styles
  (`f.textRunStyled`; the font's own bold or italic face, else made up). The run cache is keyed by the styles only:
  colours, underlines and backgrounds are painted over the cached run, so recolouring every frame while the user
  types costs no shaping.
- **Painting**, per line: span backgrounds, then the selection over them (as editors draw search hits), then the
  text, selected text in the theme's text colour (syntax colours are held to 4.5:1 on the background, not on a
  selection), then underlines. A span over a wrapped line or a change of direction is drawn piece by piece, as a
  selection is (`hit.selection`). Underlines sit where the font's `post` table says (underline position and
  thickness), else a tenth of the size below the baseline; a wavy one is a path of curves a thickness up and down,
  kept inside its line. An app drawing its own text draws the same underlines: `w.underlineMetrics(f, size)` gives
  the metrics in whole pixels (`zui.text.underlineFor(faces, size)` unrounded) and `w.drawUnderline(f, kind, x0, x1,
  baseline, line_bottom, u, color)` draws one ([#625](https://github.com/forinda/z-ui/issues/625)).
- **Damage.** A span changed on one line changes only that line's draw commands, so only that line is drawn again.
- **Input methods.** While a preedit is shown at the caret, spans after it move past it.
- **Concealed.** A span with `conceal` is drawn as one bullet per grapheme cluster in its colour, as a password field
  is: secrets in a `.env` file or a config. The run is shaped as usual, then its glyphs there are swapped for bullets
  in the frame's arena (the cached run stays the text's) and laid out again, each bullet standing for its cluster, so
  carets, clicks and selections land on the bullets. The text is still what's edited, copied and put in the primary
  selection; screen readers get bullets there in the area's value. The app shows the text by leaving `conceal` off:
  on the caret's line, or when the user asks ([#734](https://github.com/forinda/z-ui/issues/734)). Bullets in a
  right-to-left run are laid out left to right.

## Gutters

A gutter numbers a text area's lines and carries the app's markers beside them
([#454](https://github.com/forinda/z-ui/issues/454)): breakpoints, bookmarks, a version control's change bars. zui
knows nothing of debuggers or diffs: the app says which line has what, and hears the clicks.

```zig
const opts: w.GutterOptions = .{ .label = "Breakpoints", .markers = &.{
    .{ .line = 2, .mark = .{ .icon = zui.icons.lucide.circle }, .color = f.theme.colors.invalid, .label = "Breakpoint on line 3" },
    .{ .line = 5, .mark = .{ .bar = .added }, .color = green },
} };
const gw = w.gutterWidth(f, line_count, opts);
const area = try w.textArea(f, @src(), text_rect, gpa, &app.code, .{ .select = app.selection });
const g = try w.gutter(f, @src(), gutter_rect, area.visible, opts);
for (g.clicks) |c| switch (c.on) {
    .number => app.selectLine(c.line), // passed back as `.select` next build
    .margin, .marker => app.toggleBreakpoint(c.line),
};
```

- **What the area reports.** `TextAreaResult.visible` lists the lines with a row in view, top to bottom. A line is a
  logical line, the text split at `\n`, however many rows it wraps into: each has its `index`, its bytes, the window
  y of its first row and its `rows`. With them come `count` (the text's lines), `current` (the caret's line), the row
  height, the baseline, the scroll and the clip. It is worked out after the frame's typing and scrolling, from the same
  layout the area draws, so a gutter built after it in the same frame matches what is on screen. Lines carry their
  index rather than being counted: [folded](#folding) lines are left out, so the numbers skip (3, then 9).
- **Numbers** sit on a line's first row, as editors number wrapped lines, right-aligned in a column as wide as the
  last line's number (`w.gutterWidth`, `w.gutterContent` for a layout). They are drawn at the text's size on the
  text's baseline, so they line up whatever face draws them: `GutterOptions.faces` for a mono face's tabular digits,
  else the theme's. The caret's line is in the text colour, the rest muted.
- **Markers**: an icon on the line's first row, in a column left of the numbers, or a change bar right of them, over
  every row of the line (`added`, `changed`); a `deleted` bar is a wedge on the line's top edge, where lines were taken
  out. Colours are the caller's, else the text colour for icons and the accent, the warning and the error colour for
  bars.
- **Clicks.** A click on a number, the margin (the icon and bar columns) or a marker comes back as a `Click` with the
  line and what was hit. They are listed in the order of the frame's events: one pointer click a frame, plus Space or
  Enter on a focused marker. A click lands on the line that was under the pointer when it was made, even if the
  same frame scrolls the area, as long as that line is still in view: one the frame scrolls out of view is dropped. What it does is the app's: the example selects the line in the area (through
  `TextAreaOptions.select`, which selects a range before the frame's input and scrolls it into view) and toggles a
  breakpoint. The pointer is a hand over what takes clicks. Click regions are cut to the gutter's rect: a gutter
  narrower than its columns, or a wrapped line's rows past its top or bottom, leave the text's clicks to the text.
- **Which event.** Each `Click` has `at`, the index in `f.events` of the event that made it: the left release for a
  pointer click, the key for Space or Enter on a marker. The gutter is built after the text area took the frame's
  events, so a frame that carries a click and then typing would see the click last. An app that moves the caret on a
  click checks `at` against the typing's events, as `f.focusAfter` does, so `Z` typed after clicking line 2 lands on
  line 2 ([#636](https://github.com/forinda/z-ui/issues/636)).
- **Screen readers.** Numbers are presentational, as in GTK's source view: the text area says which line the caret is
  on. A marker with a `label` ("Breakpoint on line 12") is a button; all of them are one Tab stop (a focus group named
  by `GutterOptions.label`), Up and Down between them. A marker without a label is decoration and takes no clicks.

## Folding

A text area can hide line ranges the app folds ([#456](https://github.com/forinda/z-ui/issues/456)). zui knows
nothing of code blocks: the app decides which ranges can fold and which are folded (swala takes them from its syntax
tree), passes the folded ones each frame, and hears back what the user asked to open or close.

```zig
var folds: std.ArrayList(w.TextAreaFold) = .empty;
for (app.blocks) |b| if (app.isFolded(b.line)) try folds.append(f.arena, b); // .{ .line = 4, .end = 9 }
const area = try w.textArea(f, @src(), text_rect, gpa, &app.code, .{ .folds = folds.items, .select = app.match });
for (area.unfold) |k| app.unfold(folds.items[k].line); // a placeholder clicked, a match inside
for (area.fold_toggles) |t| if (t.fold) app.foldAround(t.line) else app.unfoldAround(t.line); // Ctrl+Shift+[ and ]
```

- **A fold is lines**, by index, as the gutter speaks lines: the header `line` stays, with a placeholder (a small pill
  holding an ellipsis, as VS Code and GNOME Builder draw it) after its text; the lines after it up to `end` are hidden.
  Hidden lines take no height, aren't shaped (they cost nothing) and aren't in `TextAreaResult.visible`. An `end` past
  the text is cut to its last line; a fold that is empty, reversed or past the text is dropped. An outer fold hides
  the folds inside it, and one overlapping it whose header it hides is dropped.
- **The caret never stops inside**, as in VS Code: Up and Down step over a fold, Left and Right at its edges jump it,
  a word move that lands in it goes on past it, and a fold that runs to the text's end keeps the caret at its header's
  end. So nothing is ever typed into hidden lines. A selection across a fold holds the hidden text: copying copies it,
  and Ctrl+A selects everything without opening anything.
- **What opens a fold is asked, not done.** The app owns the list, so the area returns the folds to open,
  `TextAreaResult.unfold` (indices into `folds`, each once): a click on a placeholder; the caret or a selection's end
  put inside by code (`TextAreaOptions.select`: a find match, so the example's find bar opens the fold around the
  match, and the area scrolls to it in the frame the fold opens; a selection whose anchor is in a fold and caret below
  it keeps following the caret once that fold opens and moves it down) or by an undo or an edit; a Backspace or Delete that
  would reach into it, which then deletes nothing. Ctrl+Shift+[ and Ctrl+Shift+] (VS Code's) come back as
  `fold_toggles`, each the caret's line and whether to fold or unfold: which range that means is the app's.
- **Folds follow the app's model.** They are applied to the text as laid out, after the frame's edits. Typing on a
  folded header changes nothing; Enter at its end makes a new line the old fold numbers now cover, so the caret lands
  inside and the area asks for the fold open. An app recomputes its folds from its own model each frame, so they move
  with the text.
- **In the gutter**, `GutterOptions.folds` adds a column right of the numbers for `.fold` markers, one per line that
  can fold: Lucide's chevron pointing right while folded, down while open. A labelled one is a button that is
  expandable, expanded while open; its click, Space or Enter comes back as a marker click for the app to toggle.
- **Screen readers** read the whole text, hidden lines and all: the Text interface's offsets are the text's, and the
  caret's offset is where it is. The gutter's fold buttons are the accessible way to open and close folds.

## Several carets

A text area edits at several places at once ([#457](https://github.com/forinda/z-ui/issues/457)), with VS Code's
keys. Nothing to set up: every text area has them.

| Keys | What they do |
|---|---|
| Alt+click | a caret where you click (Alt+drag selects from there) |
| Ctrl+Alt+Down, Ctrl+Alt+Up | a caret on the row below the last caret, above the first, at the column it aims for |
| Ctrl+D | the word at the caret (or ending there); again, the next occurrence of the selection, wrapping round, skipping those already selected |
| Escape, a click | back to the main caret alone |

- **One caret is the main one:** the one added last. Input methods put their window at it and show the composing text
  there, the semantic node's `caret` is it (so screen readers read it: the AT-SPI Text interface's caret offset and
  selection), and the area scrolls to keep it in view. The others are drawn, each with its selection.
- **Edits act at every caret:** typed text, Enter, Backspace and Delete (Ctrl for a word), a paste, a cut. They are made
  from the text's end, so an edit never moves the byte offsets of the carets still to edit, and each caret ends after
  what it put. A Ctrl+Delete or Ctrl+Backspace that would reach past the next caret stops where that caret's edit
  starts. The arrows, Home and End, Page Up and Page Down move each caret, Up and Down each keeping its own column.
- **Carets that meet merge:** two at one place, a caret at the end of a selection, selections that overlap (Shift+End
  then Ctrl+Shift+End takes two lines' selections into one). Selections that only touch stay two.
- **One undo step.** An edit at several carets is one step in the `TextHistory`: Ctrl+Z takes it all back and puts
  every caret back where it was, selections too, the main one still the main one; redo puts them after the edit. An
  app keeping its own history can use the same calls: `TextHistory.recordStep` notes a step (all or nothing: out of
  memory notes none), `undoInto` and `redoInto` return its carets, the main one first (`Caret.main`).
- **Copy** joins the selections in text order with a newline between; a paste goes in whole at every caret.
- **Several kinds of input in one frame go in order:** a letter typed and then an Alt+click goes in at the old caret
  only; an Alt+click and then a letter goes in at both.
- **Bounded:** at most `w.text_area_max_carets` (32) carets; past it, none is added. They live in the widget's state,
  fixed size, so a text area costs no allocation for them.

## Atomic ranges and chips

A text area can hold pieces the caret treats as one: a mention or a tag a chat input completed
([#998](https://github.com/forinda/z-ui/issues/998)). The app gives their byte ranges each frame in `Options.atomic`,
each an `Atomic` (`start`, `end`, `chip`; `zui.widgets.TextAreaAtomic`), offsets into the text as passed:

```zig
const r = try w.textArea(f, @src(), rect, gpa, &app.draft, .{
    .history = &app.history,
    .atomic = &.{.{ .start = 6, .end = 13, .chip = true }}, // "@readme" in "ask a @readme"
});
// The main caret and its selection's other end after the frame's input:
app.caret = r.caret;
app.anchor = r.anchor;
```

- **No caret stops inside one**, the main caret, the others or the one screen readers read. The arrows and word moves
  step over it; a click inside lands on its nearer edge; a drag or a Shift+click goes to the edge away from the
  selection's other end. Typing and an input method's composing text go in at an edge.
- **Removed whole.** Backspace or Delete next to it, or a selection reaching into it, removes all of it, as one undo
  step. Edits the area makes in a frame move the ranges after them; one an edit reaches into is gone.
- **Chips.** `.chip = true` draws a rounded fill in the theme's `control` colour behind its text, edged in high
  contrast.
- **The caret back.** `Result.caret` and `Result.anchor` are the main caret and anchor in bytes, once the frame's
  input is in.
- **Shift+click** extends the selection, in any text area.

For a chat composer: read `Result.caret` to find the word being typed and offer completions; once one is picked, put
its text in and give its range in `Options.atomic` every frame from then on, moving it as the text changes. Ranges
that are empty, reversed or overlap one already kept are dropped. An undo or redo drops the ranges for that frame
(they were the text's before it); the next frame's take over.

## Find bars

A find bar is the strip above a text that asks what to look for, says how many there are and steps through them,
with a row to replace them ([#455](https://github.com/forinda/z-ui/issues/455)). It is modelled on GTK 4's
`GtkSearchBar` and the find bars of GNOME Text Editor and VS Code. The search is the app's: zui has no regular
expression engine. The bar gathers the query and the options and reports what the user asked for; the app finds the
matches and passes back how many there are.

```zig
// Ctrl+F: app.find.show(false); Ctrl+H: app.find.show(true) (the replace row too)
const r = try w.findBar(f, @src(), rect, gpa, &app.find, .{
    .count = .{ .current = app.hit, .total = app.hits.len }, // "3 of 12"
    .problem = if (bad_regex) "Unclosed group" else "",
});
for (r.changes) |c| switch (c) {
    .query, .options => app.search(), // app.find.query.items, .match_case, .whole_word, .regex
    .next => app.step(1),
    .previous => app.step(-1),
    .replace => |t| app.replaceOne(t.query, t.replacement),
    .replace_all => |t| app.replaceAll(t.query, t.replacement),
    .select_all => |t| app.selectAll(t.query),
    .closed => {},
};
// The text below the part shown: r.height (w.findBarContent for a layout).
```

- **What it holds.** A find row: a chevron that shows the replace row (as VS Code's), the field with three toggle
  buttons at its end (match case, whole word, regular expression; Lucide's icons at Lucide's own stroke weight, thinner
  than the bar's other icons so their letters stay open at 16 px; pressed while on), the count, previous and next, and
  close. Under it, while `replacing`, a replace field with Replace and Replace All. The app keeps the texts and
  options in a `Find`; `show` opens it with the field focused and the old query selected, so typing replaces it.
  In a narrow bar what doesn't fit is left out, its keys still working: a long error is cut first, then the count
  goes (as GNOME Text Editor's), then the toggles, previous and next, the chevron and close; in the replace row
  Replace All, then Replace. The fields always stay (a focused button left out hands the focus to the find field),
  and nothing is placed outside the bar ([#627](https://github.com/forinda/z-ui/issues/627)).
- **Keys**, to anything in the bar: Enter in the field is next and Shift+Enter previous; F3 and Ctrl+G next, with
  Shift previous; Alt+C, Alt+W and Alt+R flip the options (VS Code's keys, given in the toggles' tooltips and to
  screen readers); with `opts.select_all`, Alt+Enter in the find field selects every match (`select_all`, as VS Code's;
  off by default, so the key stays the app's and the field doesn't announce it); in the replace field Enter
  replaces one, and Ctrl+Alt+Enter in either field replaces all while the replace row shows
  ([#630](https://github.com/forinda/z-ui/issues/630)); Escape closes. With `opts.ctrl_g = false`, Ctrl+G and
  Shift+Ctrl+G stay the app's (an editor's Go to Line) and `findBarTakes` leaves them; F3 and Enter still step
  ([#923](https://github.com/forinda/z-ui/issues/923)). F3 and Ctrl+G
  while the focus is elsewhere are the app's to route: `r.focused` says whether the bar had them. An app that routes
  the frame's keys to its own shortcuts before building the bar asks `w.findBarTakes(f, src, opts, &find, n)` whether
  the bar acts on the frame's event `n`: its target is the bar's and the key is one of its own there, with the replace
  row as it is at that event (a click on the chevron later in the frame doesn't count yet), the same rule the bar
  follows. `w.findBarOwns(f, src, opts, target)` says whether a widget is the bar's (the field, the replace field or a
  button), and `w.findBarField` gives the field's id before the bar's first frame
  ([#629](https://github.com/forinda/z-ui/issues/629)).
- **What happened** comes back as a list, in the order of the events: typing then Enter in one frame is `query` then
  `next`, so the app searches before it steps. A replace carries the query and the replacement exactly as they were
  at its key or click (`Texts`), even with typing in both fields before and after it in the same frame. Next,
  previous and the replaces come only when there is something to go to: a query, no error, and matches, or a query
  changed earlier in the same frame (the count passed in was for the query before it). Anything after a close in the
  same frame is dropped. Closing, by Escape, the close button or the app hiding it, gives the focus back to the widget
  that had it before (the text).
- **The count** says "3 of 12", "12 results" when the app is at none, or "No results". It is a `status` node whose name
  changes, which screen readers hear. With no match for a query, or an error from the app (`problem`: a regular
  expression that doesn't compile), the field is marked invalid and edged in the error colour, as GNOME Text Editor
  does, and the error shows in the count's place. An app searching in the background sets `count.searching`: the
  count reads "Searching" while nothing is found yet (the field not marked invalid) and "3 of at least 120" as matches
  come in ([#628](https://github.com/forinda/z-ui/issues/628)).
- **Showing and hiding.** It slides in and out as the [info bar](#info-bars) does (the same GtkRevealer slide), its
  height the part shown. While it slides nothing in it takes a click or Tab; a field focused by `show` still takes
  typing, so what's typed right after Ctrl+F lands in it: open it with `w.findBarShow(f, src, opts, &app.find,
  false, k)` at the shortcut's event `k`, even before the bar is first built; it keeps the widget focused then for
  the focus to go back to on close
  ([#631](https://github.com/forinda/z-ui/issues/631)). Under reduced motion it's there, and gone, at once.
- **Showing the matches** is the app's too: the widgets example draws them as [spans](#styled-spans-in-text-areas)
  with a background, the current one stronger, and selects the current match with `TextAreaOptions.select`, which
  scrolls it into view. Its Code tab has a plain substring search, case and whole word honoured, and refuses regular
  expressions with a message.

## Actions and shortcuts

An app's commands usually show in several places: a menu, a context menu, the command palette, a shortcut. An
`Action` is one command as plain data the app builds each frame: a name, a label, a shortcut, whether it is enabled
or checked right now, and an icon name. Each surface takes it as it is, and the app hears it in one place, once,
whichever way it came:

```zig
const acts = [_]zui.Action{
    .{ .name = "save", .label = "Save", .shortcut = .ctrl(.s), .enabled = app.dirty },
    .{ .name = "wrap", .label = "Wrap Lines", .checked = app.wrap },
};
// Surfaces: an item stands for its action's label, shortcut and state.
_ = try w.contextMenu(f, @src(), area, &.{ .{ .action = &acts[0] }, .{ .action = &acts[1] } }, .{});
_ = try w.palette(f, @src(), &app.palette_open, gpa, &app.query, &.{ .{ .action = &acts[0] } }, .{});
if (try w.button(f, @src(), rect, "Save", .{ .disabled = !acts[0].enabled })) try f.fire("save"); // any widget

// Once a frame, after the widgets: each trigger once, as an index into acts.
for (try zui.action.dispatch(f, &acts)) |i| try app.run(acts[i].name);
```

- **One dispatch.** Menus and the palette fire the chosen action's name into the frame (`f.fire`); `dispatch` adds
  the shortcuts pressed and the desktop's activations naming an action (a desktop file's `Actions=`, through
  [single instance](/how-it-works/dbus#single-instance)), leaves out disabled actions and unknown names, and gives each trigger once.
  Calling it again in the same frame gives only what fired since.
- **Shortcuts** fire when their key goes down with exactly their modifiers (Shift, Ctrl, Alt, Super; Caps Lock and
  Num Lock don't count), not while the key repeats. The key is the one the layout puts the letter on, so shortcuts
  follow the keyboard layout.
- **Text fields keep their keys.** A key sent to a focused text field, text area or number field that the field uses
  doesn't fire a shortcut: anything typed (a key without Ctrl, Alt or Super, other than Escape and F1–F24) and the
  fields' own Ctrl keys (select all, cut, copy, paste, undo, redo, word moves and deletes, Ctrl+Enter). Ctrl+S in a
  field still saves; Ctrl+C there copies.
- **Shown as menus show them.** "Ctrl+S", "Ctrl+Shift+Z", "F3", "Alt+Enter": at the right of a menu item, as the
  palette row's detail. A disabled action's menu item is greyed out and can't be chosen; the palette leaves it out. A
  checked action shows a check mark.
- **Read out.** A menu item's node carries its shortcut (`shortcut` in the semantic tree, aria-keyshortcuts), and
  screen readers get it as the item's key binding over AT-SPI (see [Screen readers](/how-it-works/screen-readers)).
  A palette row's shortcut is read as part of the row.

In [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#681](https://github.com/forinda/z-ui/issues/681)): `w.shortcutLabel` draws shortcuts as key
caps, as GTK's `GtkShortcutLabel` does in help and settings pages: a cap per key (Ctrl, Shift, S, with the names menus
show), a `+` between keys, "or" between shortcuts. A screen reader reads it as one label with the modifiers spelled out
("Control+Shift+S or F3"). `w.shortcutLabelContent` gives its size for a layout.

```zig
try w.shortcutLabel(f, rect, &.{ save.shortcut.?, .{ .key = .f3 } }, .{});
```

`.chord = true` draws the shortcuts as one chord's strokes, pressed one after another, with ", " between them and read
"Control+K, Control+S".

In zui v0.20.0 ([#1044](https://github.com/forinda/z-ui/issues/1044)): `w.shortcutField` records a shortcut as it's pressed, for an app's keyboard
settings, as GNOME Settings' and KDE's editors do. It shows its shortcut as key caps, or "None". A click, Enter or
Space starts recording, and it says "Press keys…", the modifiers held shown as they're held ("Ctrl+Shift+…"). Each key
pressed with its modifiers is a stroke; a modifier alone isn't one. A chord's strokes come one after another, up to
`max_strokes` (1 by default, at most 4).

```zig
// app.save_keys: w.ShortcutChord = .of(.ctrl(.s))
switch (try w.shortcutField(f, @src(), rect, &app.save_keys, .{ .label = "Save", .max_strokes = 2 })) {
    .kept => app.rebind(), // app.save_keys.strokes() holds what was pressed
    .started, .cancelled, .none => {},
}
```

- **Ending.** Enter keeps what was recorded (`.kept`), Escape puts back what was there (`.cancelled`). With `.literal =
  true` both are recorded like any key, and a second click ends it. Leaving the field cancels.
- **Keys while it records.** Every key is the field's: the app's shortcuts don't fire (Ctrl+S records rather than
  saves), the menu bar's F10 and Alt+letter are strokes and Alt alone opens nothing (a modifier alone is no
  stroke), and Tab is a stroke rather than a move. A widget of your
  own can do the same with `f.keepKeys(id)`, asked each frame it holds.
- **Screen readers.** A read-only text field named by `label`, its value the shortcut spoken ("Control+K, Control+S"),
  changed as each stroke comes, and a description saying what to do ("Press Enter to record a shortcut", then
  "Recording: press keys, Enter to keep, Escape to cancel").
- **From code.** In zui v0.17.1 ([#1049](https://github.com/forinda/z-ui/issues/1049)): `.start = true`, set for one frame, starts it recording
  and focused, as a click would (a "Change Keys…" button); keys sent to it in that frame are its first strokes. It does
  nothing while disabled or already recording. `.pending = &chord` is filled each frame with the strokes so far while it
  records, and is empty otherwise, so the app can warn as they come:

  ```zig
  var so_far: w.ShortcutChord = .{};
  _ = try w.shortcutField(f, @src(), rect, &app.save_keys, .{ .label = "Save", .max_strokes = 2, .start = app.change_asked, .pending = &so_far });
  app.change_asked = false;
  if (so_far.len > 0) if (app.takenBy(so_far.strokes())) |name| try w.label(f, below, name, .{ .role = .caption });
  ```
- **Limits.** Actions match one stroke, so a chord is the app's to match. The Menu key and Shift+F10 still open a
  context menu while it records. It doesn't check whether a shortcut is already taken: `pending` is there for the app
  to.

The widgets example's Settings › Count shortcut rebinds its Count action this way.

In [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#682](https://github.com/forinda/z-ui/issues/682)): the app's keys in one place.
`w.shortcutsDialog` is libadwaita's `AdwShortcutsDialog` made from the actions the app already has: a modal dialog
listing, by the app's sections, every enabled action with a shortcut, its title and its keys as caps. A search field
at the top filters them by title (fuzzy, as the palette), the matches then in one list, best first. Escape clears the
search, then closes it. Ctrl+? is the usual key to open it; binding it is the app's.

```zig
try w.shortcutsDialog(f, @src(), &app.keys_open, gpa, &app.keys_query, &.{
    .{ .title = "Files", .actions = &app.file_actions },
    .{ .title = "Editing", .actions = &app.edit_actions },
}, .{});
```

## Focus groups

Radios, a toolbar's buttons or a segmented control's segments are one stop for Tab, with the arrow keys moving inside:
the [roving tabindex](https://www.w3.org/WAI/ARIA/apg/practices/keyboard-interface/#kbd_roving_tabindex) of the
WAI-ARIA Authoring Practices. Every focusable widget built between `beginFocusGroup` and `endFocusGroup` is a member:

```zig
try f.beginFocusGroup(f.id(@src(), 0), .{ .role = .radio_group, .label = "Size" });
_ = try zui.widgets.radio(f, @src(), small_rect, "Small", &app.size, .small, .{});
_ = try zui.widgets.radio(f, @src(), large_rect, "Large", &app.size, .large, .{});
f.endFocusGroup();
```

- **Where Tab lands.** On the checked radio (a member says it is current with `f.focusGroupCurrent`), else the member
  focused last, else the first. Tab again leaves the group.
- **Arrows.** Right and Down go to the next member, Left and Up to the previous; `.orientation = .horizontal` (a
  toolbar) leaves Up and Down to the app, `.vertical` Left and Right. Home and End go to the first and last.
- **Wrapping.** From the last member the next arrow goes to the first, as the
  [radio group pattern](https://www.w3.org/WAI/ARIA/apg/patterns/radio/) asks; the
  [toolbar pattern](https://www.w3.org/WAI/ARIA/apg/patterns/toolbar/) allows either, so a toolbar can stop at its
  ends with `.wrap = false`.
- **Choosing.** Radios choose as the arrows reach them (`f.focusMovedTo`); toolbar buttons only take the focus, and
  Space or Enter presses them.
- **Read out.** The group is a node of its role, `radio_group` (a grouping over AT-SPI, as GTK maps it), `toolbar` or
  `group`, with its label, holding its members' nodes.

A disabled member takes no focus and is passed over. Tabs already work this way inside their strip.

## Focus rings

A focused control's ring shows once the keyboard is in use, not after a click, as browsers'
[`:focus-visible`](https://drafts.csswg.org/selectors/#the-focus-visible-pseudo) and GTK do: a click on a button
focuses it without a ring, Tab shows one.

- **A key press shows it**, any key but a modifier alone; **a pointer press hides it**. Each window keeps its own,
  and a new window starts without one.
- **Focus moved by the app** (a dialog opening, `f.focus`) keeps whatever was showing.
- **Text fields keep their focused edge** (text areas, search fields and comboboxes too): where the caret goes must
  show however it got there.
- **The old rings:** `ui.focus_visible = .always` draws them after clicks too.

zui's widgets draw theirs through one function (`common.focusRing`, inside zui); a widget of the app's own asks
`f.focusVisible()` before it draws a ring.

## Segmented controls, toggle groups and badges

A segmented control chooses one of a few values on one bar, the chosen segment filled with the accent:

```zig
const spans = [_][]const u8{ "Day", "Week", "Month" };
if (try w.segmented(f, @src(), rect, &spans, &app.span, .{ .label = "Span" })) app.reload();
```

It is a radio group drawn differently: a [focus group](#focus-groups) with one Tab stop on the chosen segment, the
arrow keys moving and choosing at once, Home and End to the ends; a click or Space chooses. When an arrow and a
click or Space come in one frame, the arrow's choice wins, so focus and the choice never part. Screen readers meet a
`radio_group` of `radio`s, as with libadwaita's `AdwToggleGroup` (its toggles are radios, checked, in a radio group).
Tabs are for switching pages, as `AdwInlineViewSwitcher` makes its toggles tabs; `w.tabs` does that.

A toggle group is a toolbar of toggle buttons on the same track, each on or off by itself:

```zig
if (try w.toggleGroup(f, @src(), rect, &.{ "Bold", "Italic", "Underline" }, &app.style, .{ .label = "Text style" }))
    app.restyle(app.style); // true when any turned this frame: read them all
```

Tab lands on the button focused last; the arrows move the focus without changing anything, and Space, Enter or a
click turns the focused one on or off (the [toolbar](https://www.w3.org/WAI/ARIA/apg/patterns/toolbar/) and
[toggle button](https://www.w3.org/WAI/ARIA/apg/patterns/button/) patterns). Each is a `toggle_button`, pressed
while on: AT-SPI's toggle button with the pressed state, as GTK's `GtkToggleButton`. `w.toggleButton` is one on its
own, drawn like a button.

A badge is a count, a word or a dot set on another widget:

```zig
_ = try w.button(f, @src(), rect, "Inbox", .{});
_ = try w.badge(f, rect, .{ .count = app.unread }, .{ .label = "unread" });
```

It sits at the right end of the rect it is given, centred in its height: the accent with its text in `on_accent`, or
the other way round with `.on_accent` when it sits on the accent (a chosen segment, a pressed toggle, a primary
button). Counts past `.max` (99) show as "99+". Built straight after its widget, it is read with it: its text, then
`.label`, joins that widget's description ("Inbox", "3 unread"), so a screen reader hears the count with the control
and not as a stray number; with `.attach = false` it is a label of its own. A dot says nothing unless `.label` says
what it means.

Every colour these draw is a pair in `Theme.pairs`: text on the control track, `on_accent` on the accent, the accent
on the track for a chosen segment, and, new, the accent on `on_accent` for a badge over the accent. The contrast audit
checks them all, at AAA in high contrast. On a track a segment is inset, so its focus ring, drawn around the segment,
has the track between it and an accent fill.

## Color pickers

A color picker edits a `zui.Color` in place, inline or in a popup under a button that shows the colour:

```zig
if ((try w.colorPicker(f, @src(), rect, &app.ink, .{ .alpha = true })).changed) app.redraw();
_ = try w.colorButton(f, @src(), rect, &app.accent, .{ .label = "Accent", .swatches = &palette });
```

From the top: an area picking saturation (left to right) and brightness (top to bottom) for the hue the strip below
it picks, as GTK's and Qt's pickers do; with `.alpha`, an opacity strip over a checkerboard; a preview beside a hex
field; and, with `.swatches`, the app's colours one click each. `w.colorPickerContent` sizes it for a
[layout](/how-it-works/text-and-frames#layout): 240 logical pixels wide, an area 150 high and its rows.

Every part works from the keyboard. Tab goes area, hue, opacity, field, swatches. For screen readers the area is two
[sliders](https://www.w3.org/WAI/ARIA/apg/patterns/slider/), Saturation and Brightness, over the same place with one
Tab stop, as React Aria's `ColorArea` does: Left and Right move saturation and put the focus on it, Up, Down and Page
Up/Down move brightness and put the focus there, Home and End go to saturation's ends. Both read "saturation 40%,
brightness 80%", each with its own range. The hue strip is a slider from 0 to 359 degrees whose arrows wrap around;
the opacity strip one in percent. A screen reader setting a value sets that part. The field takes `#rgb`, `#rgba`,
`#rrggbb`, `#rrggbbaa`, `rgb(r, g, b)` and `rgba(r, g, b, a)` (spaces and case aside) on Enter or when left; text that
is no colour stays, marked invalid by a 2 px edge and the alert icon (not by colour alone), and the colour doesn't
change, until the area, a strip or a swatch sets it. `w.parseColor` and `w.formatColor` are the same parser and
formatter. The swatches are a [focus group](#focus-groups): a radio group, one Tab stop, the arrows choose. Each is a
`w.ColorSwatch`, named by its `name` ("Red"), else its hex; the chosen one is ringed in the text and surface colours,
so the mark shows on white and on black. The picker is named by `.label`, "Color" when there is none.

Where the desktop can pick colors from the screen (the Screenshot portal's `PickColor`:
[Picking a color from the screen](/how-it-works/dbus#picking-a-color-from-the-screen)), an eyedropper button
(Lucide's pipette, named and tooltipped "Pick Color From Screen") follows the field. It asks the desktop's own
picker; the colour picked comes in a later frame and is set before that frame's edits, opacity kept. Cancelled or
failed, nothing changes; a disabled picker drops it. The button's description is the colour, so a screen reader on
it hears the colour picked, and it is busy while a pick is on its way. In a color button the desktop's picker
usually closes the popup; the pick then opens it again as it was, the focus on the eyedropper, and Escape still
puts back the colour it first opened with.

A color button is a button with `has_popup`; its colour is its description ("#3584e4"). A click, Space or Enter
opens the picker in a popup under it with saturation focused. The popup is a dialog: Tab and Shift+Tab stay inside it
and wrap. Escape closes it and puts back the colour it opened with; a press outside closes it and keeps the changes.
The focus goes back to the button, unless that press landed on another control, which keeps it.

The picker keeps hue, saturation and value in widget state and takes them anew from the colour only when the app
changed it. A gray has no hue, so without that, dragging to the area's left edge, or its bottom, would lose the hue
the strip shows; and a gray the app sets keeps the hue last shown. Edits in one frame go in the order their events
came: Enter in the field and then a click in the area leave the area's colour, at the field's hue.

The strips are [gradients](/how-it-works/renderer#what-it-draws). The area isn't: gradients mix in sRGB but the renderer blends
layers in linear light, so a white-to-hue gradient darkened by a black one comes out several levels off near black.
It is a 64 × 64 image of exact samples, worked out each frame in the frame's arena (16 KiB) and scaled up, within 3
levels of the exact colour; the thumb, the preview and the value are exact. Thumbs are a ring in the text colour with
one in the surface colour inside, so they show on any colour.

## Date and time pickers

A calendar picks a [`zui.time.PlainDate`](/guide/dates-and-times) (a day of the calendar with no time zone; the
picker keeps to years 1 to 9999), inline or in a popup from a date field; a time field edits a `zui.time.PlainTime`,
hours and minutes (its seconds kept):

```zig
_ = try w.calendar(f, @src(), rect, &app.day, .{ .min = app.opens });
_ = try w.dateField(f, @src(), rect, &app.due, .{ .label = "Due" });
_ = try w.timeField(f, @src(), rect, &app.at, .{ .label = "Time", .hour12 = true });
```

The calendar shows one month: a header with Previous Year, Previous Month, the month's name, Next Month and Next Year,
then the weekdays and six weeks; days of the months around it are empty cells. `w.calendarContent` sizes it for a
[layout](/how-it-works/text-and-frames#layout): seven columns at least 36 logical pixels wide and rows at least 32
high, growing with the text size, the header as wide as the widest month's name. Weeks start on Monday, as ISO 8601
says; `.first_weekday` starts them on another day. Each header button's tooltip names its key ("Next Month (Page
Down)").

It follows WAI-ARIA's [date picker dialog](https://www.w3.org/WAI/ARIA/apg/patterns/dialog-modal/examples/datepicker-dialog/):
the days are a [grid](https://www.w3.org/WAI/ARIA/apg/patterns/grid/) with one Tab stop, the day the keyboard is on.

| Key | Moves to |
|---|---|
| Right, Left | the next or previous day |
| Down, Up | the same day next or last week |
| Home, End | the first or last day of the week |
| Page Down, Page Up | the same day next or last month, cut to the month's length (31 January → 28 February) |
| Shift+Page Down, Shift+Page Up | the same day next or last year |
| Enter, Space | picks the day |
| Alt+Down (in the date field) | opens the calendar |

The month shown follows the keyboard's day. A header button that disables itself by its own press (the end of the
range) hands the focus to the day, and a day focused from outside (a screen reader's GrabFocus) becomes the keyboard's.

The month's name is a button too (with a chevron, tooltip "Choose Year"): it swaps the days for a grid of 20 years,
4 columns by 5 rows, the shown year in it, filled, this year ringed and years outside `.min`/`.max` disabled; a birth
year sixty years back is three Page Ups away.

| Key, in the year grid | Moves to |
|---|---|
| Right, Left | the next or previous year |
| Down, Up | four years on or back (a row) |
| Home, End | the row's first or last year |
| Page Down, Page Up | 20 years on or back (Shift: 100) |
| Enter, Space, a click | picks the year: back to the days, on that year's same month (the day cut to it and kept in range) |
| Escape | back to the days, nothing changed (a popup stays open) |

In the year grid the header's buttons page by 20 and 100 years. The value changes only when a day is picked. Moving picks nothing; only Enter, Space or a click does, so a calendar
in a popup can be left with Escape and nothing changed. Keys and clicks of one frame go in the order they came: Right
then Enter picks the next day.

`.min` and `.max` bound what can be picked: days outside are dimmed and disabled, the keyboard stops at the ends, and
the header's buttons are disabled when all of their month lies outside. Today's day gets a ring in the text and
surface colours (seen on the chosen day's accent fill too) and the description "Today", and a calendar with no value
opens on its month. It is the frame's (`f.today()`: the system's clock in the zone `ui.run` read, else
UTC; [Now and today](/guide/dates-and-times#now-and-today)), and a shown calendar asks a frame at the next local
midnight on the wall clock (`f.redrawAt`), so the ring moves overnight, after a suspend, and when the clock or the zone
is changed; `.today` gives the app's own instead.

For screen readers the calendar is a grid named by its month ("December 2026"): a row of column headers ("Monday",
drawn "Mo"), then rows of cells named in full ("Wednesday 9 December 2026"), the picked one selected, those out of
range disabled. Over AT-SPI a day's action is a click, which picks it; cells without an id (a table's, the empty
days) have none. The month's name is also a status node, a new one for each month, so a month changed by a header
button is announced; the title button is expandable, expanded while the years show, and the year grid is a grid
("Years 2020–2039") of cells named by their year.

A date field reads what is typed with `zui.time.natural` ([Typing dates](/guide/dates-and-times#typing-dates)):
"tomorrow", "next fri", "12 dec", "13/02/2027", ISO 8601. What it reads as is said in words, as Drupal's Freeform
Date does: "Friday 18 December 2026" is the field's description and, built in a field given as `.field`, the field's
message line (when the field has one: give it `w.date_field_hint`, GOV.UK's "For example, 27 March 2027, tomorrow or
next Friday"). While typing, the description changes only when the text reads as a new date: a half-typed `13/02/20`
(the year 2020, before the first day allowed) is neither said nor an error, so a screen reader hears the date once,
not a phrase per key. Enter, or leaving the field, takes it: a date in range becomes the value (shown back as
`YYYY-MM-DD`), an empty field no date; anything else stays, marked invalid by a 2 px edge and the alert icon, the
value unchanged, and the description and the field's error say why: "Not a date: try 27 March 2027 or tomorrow",
"Must be on or after 3 December 2026". A numeric date that reads two ways is read day first, the description says
both ("Monday 1 February 2027, or Saturday 2 January 2027"), and the other reading is a button drawn as a link after
the date shown short on the message line ("1 Feb 2027 Did you mean 2 Jan 2027?"), named as drawn and described in
full; a Tab stop after the calendar button. A click, Enter or Space takes it and puts the focus back on the text,
which shows the date. It stays offered after the date is taken, until the focus leaves the field; a disabled field
offers none. `w.dateFieldContent` sizes the field for a layout.

The button at the field's end, named "Choose Date" (tooltip "Choose Date (Alt+Down)"), says the date in words as its
description ("No date" when empty). A click, Space or Enter on it, or Alt+Down in the field, opens the calendar in a popup dialog named by `.label` ("Date" when there is none),
on the field's date, that day focused. Tab and Shift+Tab stay inside it and wrap. Picking a day closes it and puts
the date in the field at once; Escape or a press outside closes it with nothing changed. The focus goes back to the
button, unless the press landed on another control.

A time field is a group of two [number fields](#what-there-is), Hours (0 to 23) and Minutes (0 to 59), two digits
each ("09:30"), with a colon between: typed numbers are clamped, Up and Down step. With `.hour12` the hours go from
1 to 12 and an AM/PM part follows the minutes (Tab: hours, minutes, AM/PM): Up, Down, Space or a click flips it, A
and P set it. The value stays 24-hour: 12 AM is 0, 12 PM is 12. The group's description reads the time ("09:30",
"9:30 AM"); `w.timeFieldContent` sizes it, AM/PM included. Without `.hour12` it follows the desktop's clock.

## Time labels

`w.timeLabel` says when something happened, relative to now: "5 minutes ago" for a feed (`.kind = .ago`) or
"Yesterday at 14:05" for a file list (`.kind = .calendar`), from [`zui.time.relative`](/guide/dates-and-times#relative-time)
at the frame's wall clock and zone:

```zig
try w.timeLabel(f, @src(), rect, file.modified, .{ .kind = .calendar, .key = i });
```

The text is the node's name, as drawn: a name that differs from what is shown breaks find, braille and WCAG's Label
in Name. The absolute date and time in words ("Wednesday 9 December 2026 at 14:05") is its description and a tooltip,
so the actual timestamp is always within reach; AT-SPI has no `<time>` element. The node is a plain label, never a
status or an alert: a time moving on isn't news. The words are always long ("5 minutes ago"): speech reads "5 min."
and "3 hr." badly.

A label isn't a Tab stop, so the tooltip shows on hover only. Where the time stands alone ("Last synced 5 minutes
ago"), `.focusable = true` makes it one: focused by the keyboard it shows the tooltip and a screen
reader reads the absolute time with it. In a list, where every label a Tab stop would be noise, put the absolute time
in the focused row's own description. Escape hides the tooltip, shown by hover or focus. The label's tooltip names
the label as its widget, so a row beneath with the same rect isn't described by the time. A tooltip with no
widget under it (a label, a picture) shows only where its rect is visible and no popup or dialog lies over the
pointer, the label in a dialog too.

Every change of a label's text is an AT-SPI event, so the text changes only where `relative` says it does, and a
frame is asked for (`f.redrawAt`, on the wall clock: it comes after a suspend, and at once when the clock is set) only
at the earliest change among all the labels a frame builds: a list of 1,000 asks one frame; a label scrolled or
clipped out of view asks none (scrolled back, it is built again). `w.timeLabelContent` sizes one for layout by its text now, so a `fit`
column follows the text ("9 minutes ago" to "10 minutes ago"); give a column of them a fixed or growing width.

## Toolbars

A toolbar is a row of [actions](/how-it-works/widgets#actions-and-shortcuts), with separators between groups and spacers pushing what
follows to the right:

```zig
const acts = [_]zui.Action{
    .{ .name = "open", .label = "Open", .shortcut = .ctrl(.o) },
    .{ .name = "save", .label = "Save", .enabled = app.dirty },
    .{ .name = "wrap", .label = "Wrap", .checked = app.wrap },
};
try w.toolbar(f, @src(), rect, &.{ .{ .action = &acts[0] }, .{ .action = &acts[1] }, .separator, .{ .action = &acts[2] } }, .{ .label = "Editor" });
for (try zui.action.dispatch(f, &acts)) |i| app.run(acts[i].name);
```

Each button takes everything from its action: the label, whether it is enabled (a disabled one is muted and takes
nothing), whether it is checked (a checkable action is a toggle button, filled with the accent while on) and what runs.
A click, or Space or Enter while focused, fires the action's name; the app hears it from `action.dispatch` with its
shortcut and the menus that run it too, and flips a toggle's state when it does. The toolbar is one Tab stop, a
[focus group](#focus-groups) with the `toolbar` role: the arrows move the focus without running anything, Home and End
go to the ends ([the toolbar pattern](https://www.w3.org/WAI/ARIA/apg/patterns/toolbar/)).

What fits is measured each frame. The items are laid out in order: a button as wide as its label, a separator a short
line, a spacer nothing (it takes what is left over). Once the next item and the "…" more button would pass the width,
that item and the rest go into the more button's menu, as menu items of the same actions, so their labels, shortcuts,
checks and enabled state are the same there; separators between them stay, the ones at the cut go. The more button
opens its menu with a click, Space, Enter or Down ([the menu button
pattern](https://www.w3.org/WAI/ARIA/apg/patterns/menu-button/)), its first item highlighted, and the focus comes
back to it when the menu closes.

Screen readers meet a `toolbar` holding only the buttons shown and the more button, which has a popup and says whether
it is open; the hidden actions are in its menu. Until icons come ([#418](https://github.com/forinda/z-ui/issues/418))
the buttons show text: an action without a label shows its icon's name, in the menu too.

## Expanders and accordions

An expander is a header row, a chevron and a title, over content it shows or hides
([#423](https://github.com/forinda/z-ui/issues/423)):

```zig
const e = try w.beginExpander(f, @src(), header, "Advanced", &app.advanced, .{ .content_height = 80 });
if (e.content) |r| try buildAdvanced(f, r); // only while open
try e.end();
// What follows goes e.height below the header's top: it moves as the content opens.
```

A click on the header, or Space or Enter while it has focus, flips `app.advanced`. The content's height is the app's
(`content_height`, logical pixels); `e.content` is where to build it, at its full height, and is null while closed. An
accordion stacks expanders, its headers a control high:

```zig
var a = try w.beginAccordion(f, @src(), rect, &app.sections, .{ .single = true });
if (try a.section("General", 120)) |r| try general(f, r);
if (try a.section("Fonts", 60)) |r| try fonts(f, r);
const height = try a.end();
```

`app.sections` is a `[]bool`, one per section. With `single`, opening a section closes the others, and at most one stays open even when
the app's flags say more: the first.

How it works ([the accordion pattern](https://www.w3.org/WAI/ARIA/apg/patterns/accordion/)):

- **Closed content isn't built.** It takes no input and has no nodes in the semantic tree: nothing to tab into, nothing
  for a screen reader to find. Content still sliding open is passed over by Tab until it shows. An accordion takes every header's click and keys before it builds any section, so with
  `single` the section being closed is never built open for a frame.
- **For screen readers** the header is a `button`, `expandable`, `expanded` while open, that `controls` its content: a
  `group` labelled by the header, holding the widgets built in it.
- **Opening reveals.** The content is built at its full height and clipped to a height growing over the kit's
  [transition](#transitions) (200 ms ease-out-quad); the part not yet shown is covered by a region that takes no input,
  since input isn't clipped with drawing. `e.height` grows with it, so what follows slides down. The chevron turns a
  quarter, both ways. An expander open from its first frame shows at once; under reduced motion everything snaps.
- **Keys.** Tab goes through the headers and any open content in order. In an accordion, Down and Up move to the next
  and previous header (wrapping), Home and End to the first and last: the pattern's optional keys.
- **One chevron.** A list's tree rows draw the same chevron, pointing right or down (theirs doesn't turn yet).

## View stacks

In [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#677](https://github.com/forinda/z-ui/issues/677)). A view stack shows one page of several in
the same place, as GTK's `GtkStack` and libadwaita's `AdwViewStack` do: settings pages, a wizard's screens, a sidebar's
sections. A switcher above it, as `AdwViewSwitcher`, picks the page:

```zig
const pages = [_]w.ViewStackPage{ .{ .name = "general", .title = "General" }, .{ .name = "fonts", .title = "Fonts" } };
const stack = f.id(@src(), 0);
_ = try w.viewSwitcher(f, @src(), bar, &pages, &app.page, .{ .stack = stack });
var vs = try w.beginViewStack(f, stack, rect, &pages, app.page, .{ .transition = .crossfade });
while (try vs.next()) |p| {
    if (std.mem.eql(u8, p.name, "general")) try general(f, p.rect);
    if (std.mem.eql(u8, p.name, "fonts")) try fonts(f, p.rect);
}
try vs.end();
```

The app keeps the shown page's name (`app.page`, a `[]const u8`) and builds the pages `next` gives, each in its rect.

- **Only what shows is built.** Settled, `next` gives the shown page alone. While the stack changes page it gives the
  page going away first (`p.leaving`), then the new one over it.
- **Transitions.** `crossfade` (the default) fades the old page out as the new one fades in; `slide_left` brings the
  new page in from the right, pushing the old one out, and `slide_right` the other way, clipped to the stack; `none`
  switches at once. They run on the kit's [transition](#transitions); under reduced motion the new page shows at once.
- **The page going away takes nothing.** It is drawn, but a region over it takes its clicks, its controls are no Tab
  stops, and its nodes are left out of the semantic tree: a screen reader sees the shown page only.
- **For screen readers** the shown page is a `tab_panel` named by its title; the switcher's tab for it controls it
  (`w.viewStackPageId(stack, name)` is its id).
- **Focus.** When the focus was on the page going away (a shortcut switched pages while a field there had it), the new
  page's first focusable widget takes it. Focus elsewhere, on the switcher, stays.
- **The switcher** is the pages' titles as [tabs](#tabs) (`kind = .tabs`, the default: arrows and Home/End switch) or a
  [segmented control](#segmented-controls-toggle-groups-and-badges) (`kind = .segmented`, a radio group). It sets the
  shown name and returns whether it changed.

## Navigation views

In [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#678](https://github.com/forinda/z-ui/issues/678)). A navigation view goes deeper and comes
back, as libadwaita's `AdwNavigationView`: a list item's details, a settings subpage, a file's properties. The app keeps
the stack, plain data:

```zig
// app.nav: w.Navigation = .root("list", "Files")
var nv = try w.beginNavigationView(f, @src(), rect, &app.nav, .{});
while (try nv.next()) |p| {
    if (std.mem.eql(u8, p.name, "list")) {
        if (try w.button(f, @src(), row, "report.pdf", .{})) try app.nav.push(f, "details", "Details");
    }
    if (std.mem.eql(u8, p.name, "details")) try details(f, p.rect);
}
try nv.end();
```

- **The stack.** `push(f, name, title)` puts a page on top, `pop()` takes it off; the root stays. Names and titles are
  copied (at most 64 and 128 bytes, 16 pages deep: `error.TooLong`, `error.TooDeep`); keep names unique on the stack.
- **The header** holds the top page's title and, below the root, a back button. Back is that button, Alt+Left, the
  mouse's back button over the view, and Escape while the focus is in the view and nothing in the page (a popup, a
  dialog) took it.
- **Slides.** A pushed page comes in from the right, a popped one goes out to the right, on the kit's
  [transition](#transitions); `animate = false`, or reduced motion, changes page at once. It is a
  [view stack](#view-stacks) underneath: the page going away is drawn but takes nothing.
- **Focus.** Pushed by a widget that had the focus, the new page's first focusable widget takes it, or the back button
  when it has none; popped, the focus goes back on the widget that pushed it.

The [about dialog](#preferences-and-the-about-dialog)'s pages are built on it.

## Dock areas

In [zui v0.9.0](https://github.com/forinda/z-ui/milestone/13) ([#749](https://github.com/forinda/z-ui/issues/749)). Panels docked
along the window's edges, around what the app is about (an editor), as VS Code's panel and side bars: a terminal and
problems at the bottom, an outline at the side. The panels and the areas are the app's plain values, saved and restored
as it likes; zui writes no files.

```zig
// app.panels: [_]w.DockPanel{ .{ .id = "terminal", .title = "Terminal" }, .{ .id = "problems", .title = "Problems" } }
// app.dock: w.Dock = .{ .panels = &app.panels }
var v = try w.beginDock(f, @src(), rect, &app.dock, .{});
try editor(f, v.center);
while (try v.next()) |p| {
    const id = app.dock.panels[p.panel].id;
    if (std.mem.eql(u8, id, "terminal")) try terminal(f, p.rect);
    if (std.mem.eql(u8, id, "problems")) try problems(f, p.rect);
}
try v.end();
```

- **Panels.** Each has an id, a title, an icon and a badge (a count after the title), the edge it is docked on (left,
  right, bottom) and whether it is closed. `dock.show(i)` opens one and shows its area. `edges` keeps a panel to some
  edges: Move to the others is disabled, and one on another edge (a saved state) goes to its first allowed one.
  `closable = false` keeps it open: no close button, middle click or Ctrl+W, in a dock layout too
  ([#947](https://github.com/forinda/z-ui/issues/947)).
- **Strip actions.** `Options.strip_actions` builds the shown panel's own controls in its strip, after the tabs and
  before the menu, `Panel.actions_width` wide (an Output panel's Clear). They are left out when the area is too narrow
  for them and the chosen tab; their ids are scoped by the panel's id, so they keep their state when it moves. Tab
  goes tabs, actions, menu, panel.
- **Areas.** One per edge with panels: a tab strip of its panels (closable; dragged or Ctrl+Shift+Page Up/Down, the panel
  moves) and a menu: the panels, Move to another edge, Maximize Panel Size (the whole dock) and back, Hide Panel. An
  area shows one panel at a time (`Area.active`).
- **Resizing.** An area keeps its size as a share of the window (`Area.size`; `Area.px` is its size as last laid out),
  at least `min` (100 px) and at most `cap` of the room (half: the center keeps the rest), so a window resized keeps
  the share. Its divider is dragged; below half the minimum the area hides, and out again in the same drag it's back.
  Enter or a double click on the divider hides it or brings it back at its size; arrows, Home and End resize it.
- **Keyboard.** Ctrl+Page Up/Down in an area shows the panel before or after. F6 and Shift+F6 go round the center and
  the areas shown, to each one's first control (in an area, its panel's before its tabs). `dock.focus = .bottom` puts
  the focus in that area's panel, showing it, or back where it came from when it is already there; an area hidden
  with the focus in it gives the focus back. `dock.holding` says which area holds the focus (its panel, strip, or a
  popup such as its menu), null in the center, for routing the app's own keys:
  `if (app.dock.holding != null)` leaves Ctrl+Page Up/Down to the dock.
- **Screen readers.** Each area is a `region` landmark (AT-SPI's landmark) named after the panel it shows, its tabs
  `tab`s controlling it; each divider is a `separator` with its size as a percent of the window.

Dock areas move panels by their menu.

In the builder, `ui.dock(.bind, make_panel)` and `ui.dockLayout(.bind, panels, make_panel)` build both, each panel
the node a function of the app's makes ([Docks](/guide/building-screens#docks), [#935](https://github.com/forinda/z-ui/issues/935)).

### Dock layouts

In [zui v0.9.0](https://github.com/forinda/z-ui/milestone/13) ([#231](https://github.com/forinda/z-ui/issues/231)). Panels arranged
in a tree of splits and tab stacks and rearranged by dragging their tabs, as VS Code's editor groups. The tree is a
plain value of fixed arrays (`w.DockLayout`), panels named by their index in the app's list:

```zig
// app.layout: w.DockLayout = .init(&.{ 0, 1 }), then try app.layout.dock(2, app.layout.root, .right)
var v = try w.beginDockLayout(f, @src(), rect, &app.layout, &app.panels, .{});
while (try v.next()) |b| try panel(f, app.panels[b.panel].id, b.rect);
try v.end();
```

A layout to start from is built in code, without text or `parse`: `dock(panel, target, side)` takes a node index,
`layout.root` or the stack `stackOf(panel)` finds.

```zig
var lay: w.DockLayout = .init(&.{ 0, 1 });     // one stack: panels 0 and 1 as tabs
try lay.dock(2, lay.root, .right);             // panel 2 in a new stack right of everything
try lay.dock(3, lay.stackOf(2).?, .bottom);    // panel 3 below panel 2's stack
try lay.dock(4, lay.stackOf(2).?, .center);    // panel 4 a tab beside panel 2
```

`write` and `parse` (below) are for saving what the user made of it ([Several ways to do one
thing](/guide/several-ways#dock-layouts)).

- **Dragging.** A tab dragged out of its strip shows where it would land, a translucent preview over the window: over
  another stack's tabs or its middle, a tab in that stack; over a stack's outer quarter, a new stack beside it; near
  the layout's own edges (24 px, not over tabs), a split across all of it. Escape cancels; pinned panels
  (`Panel.pinned`) stay where they are.
- **The tree.** `dock(panel, target, side)` does the same from code; a new stack beside a node joins the split it is in
  when that split runs the same way (halving the node's share), or makes a split in its place. A stack emptied goes,
  and a split left with one pane gives that pane its place. Dividers resize (the sizes are written back), tabs close
  (not pinned ones) and reorder. At most 32 nodes, 8 panes a split, 32 tabs a stack: past them a dock is
  `error.Full`.
- **Keyboard.** `layout.command = .{ .focus = .right }` moves the focus to the stack on that side; `.split` moves the
  panel shown into a new stack on a side, `.join` into the stack beside; the focus follows (its panel's first control,
  else its tabs). Bind them to the app's shortcuts.
- **Saving.** `write` gives text, `(row 1 (stack 0 files) 3 (stack 1 a.zig b.zig))`, and `DockLayout.parse` reads it
  back: ids the app no longer has are dropped and their stacks go; text that isn't a layout is `error.Malformed`.
- **Screen readers.** Each stack is a `tab_list` of `tab`s over a `tab_panel` named after the panel shown; each divider
  a `separator` with its place as a percent.
- **Windows of their own.** A tab let go outside the window, or `.detach`, takes its panel out of the layout:
  `layout.detached` names it for the app to open a window (`f.openWindow`) holding a layout of its own. The layout keeps
  where it came from, and `dockBack(panel)` puts it there again: into the stack of a panel it was with, beside the
  pane it was beside, else at the right. Let go outside the detached window, it can go back the same way; closing a
  detached window, the app docks its panels back or closes them. `w.writeDockWindows` saves the main layout with each
  detached window's layout and size, `(stack 0 a) (window 640 480 (stack 0 b))`; `w.parseDockWindows` reads them back.

- **Across windows.** While the app has other windows, a tab dragged out of one is handed to the system as a drag of the
  app's own: over another window's layout it previews and docks there, into a stack, beside a pane or along an edge.
  That layout sets `received` to the panel; the app takes it out of the first with `release(panel)` (its home there is
  kept, so `dockBack` still knows the way). Let go anywhere else, the drag ends cancelled and the panel detaches as
  before.

Not yet: on Wayland the new window isn't moved with the pointer while the button is held, as browsers do with tabs.

## Preferences and the about dialog

A settings page is rows of a title and a control, grouped in rounded boxes: libadwaita's
[preferences group](https://gnome.pages.gitlab.gnome.org/libadwaita/doc/main/class.PreferencesGroup.html) and its
rows ([#429](https://github.com/forinda/z-ui/issues/429)):

```zig
var g = try w.beginPreferencesGroup(f, @src(), rect, "Appearance", "How the editor looks", .{});
_ = try g.switchRow(@src(), "Dark mode", &app.dark, .{ .subtitle = "Follow the desktop's style" });
_ = try g.comboRow(@src(), "Font size", &.{ "Small", "Medium", "Large" }, &app.size, .{});
_ = try g.entryRow(@src(), "Name", gpa, &app.name, .{});
_ = try g.spinRow(@src(), "Tab width", &app.tab_width, .{ .min = 1, .max = 16 }, .{});
const advanced = try g.beginExpanderRow(@src(), "Advanced", &app.advanced, 1, .{});
if (advanced.open) {
    _ = try g.switchRow(@src(), "Show hidden files", &app.hidden, .{});
}
try advanced.end();
if (try g.actionRow(@src(), "Fonts", .{ .end_icon = zui.icons.lucide.chevron_right })) app.page = .fonts;
if (try g.buttonRow(@src(), "Reset", .{})) app.reset();
const height = try g.end(); // what follows goes this far below
```

Each row returns what its control does: a switch or combo row whether it changed the value, an entry row the text
field's result, action and button rows whether they were activated. The group's title and description sit above one
rounded box of rows, a line between each; rows are 50 logical pixels high, as libadwaita's, each laid out with
[`zui.layout`](/how-it-works/text-and-frames): an optional icon, the title over a muted subtitle, the control at the
end. `w.preferencesGroupContent` gives a group's height ahead, for a layout.

How it works:

- **The row or the control, as libadwaita.** Action, switch, combo, expander and button rows are activatable: the
  whole row takes a click, Space or Enter, and the focus, and fills under the pointer. A switch row's switch is only
  drawn (`AdwSwitchRow` makes its slider unfocusable): the row is the switch for screen readers, `checked` or not; a
  combo row is the combobox, its value and `expanded` while its menu is open, the menu under the row. Entry and spin
  rows give the focus to their field instead, and a press on the title focuses it, as a `<label for>` does.
- **For screen readers** the title labels the control (`labelled_by`, as `adw_action_row_set_activatable_widget`
  relates them) and the subtitle describes it (`described_by` and its description). The group is a `group` named by
  its title and described by its description. A combo row's node tells the value chosen and the menu closed in the
  frame the choice is made.
- **Expander rows** reveal their sub-rows as an [expander](#expanders-and-accordions) reveals its content: built only
  while open, slid open over the kit's transition, the part not shown yet taking no input and no Tab. The row says
  `expandable`, `expanded`, and `controls` the sub-rows' group.
- **Disabled rows** are drawn muted and take no click, keys or Tab.
- **A button at the end.** `.suffix = .{ .icon = zui.icons.lucide.rotate_ccw, .label = "Reset" }` puts an icon button
  before the control of an action, switch, combo, entry or spin row (libadwaita's suffix widgets); `g.suffixPressed()`
  after the row says it was pressed. It is its own Tab stop after the control, Space and Enter press it, and a click on
  it never acts on the row. It is a `button` named by its label (inside the row's node where the row is the control),
  its tooltip (`.tooltip`, else the label) its description ([#638](https://github.com/forinda/z-ui/issues/638)).

A whole settings window is libadwaita's
[`AdwPreferencesDialog`](https://gnome.pages.gitlab.gnome.org/libadwaita/doc/main/class.PreferencesDialog.html)
([#698](https://github.com/forinda/z-ui/issues/698)). Planned for [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11):

```zig
// app.prefs: w.Preferences = .{} (deinit it with the search's allocator)
const pages = [_]w.PreferencesPage{
    .{ .name = "general", .title = "General", .icon = zui.icons.lucide.settings, .rows = &.{
        .{ .title = "Reset sub-tasks", .subtitle = "When a task is done again" },
        .{ .title = "Keep logs" }, // on the Advanced sub-page
    } },
    .{ .name = "appearance", .title = "Appearance", .icon = zui.icons.lucide.palette, .rows = &.{.{ .title = "Dark theme" }} },
};
if (try w.beginPreferencesDialog(f, @src(), &app.prefs_open, gpa, &app.prefs, &pages, .{})) |dialog| {
    var d = dialog;
    while (try d.next()) |p| {
        if (eql(u8, p.name, "general")) try general(f, p.rect, app); // a row: try app.prefs.push(f, "advanced", "Advanced")
        if (eql(u8, p.name, "advanced")) try advanced(f, p.rect, app);
        if (eql(u8, p.name, "appearance")) try appearance(f, p.rect, app);
    }
    try d.end();
}
```

The app builds each page `next` gives, by name, from preference groups. Around them:

- **A sidebar.** A search field over a list of the pages ("Pages", each its icon and title), the page shown
  selected; a click or the arrows show another. The search field has the focus as the dialog opens.
- **Sub-pages.** The page sits on a [navigation view](#navigation-views): `app.prefs.push` puts a sub-page over it,
  with a back button; Alt+Left and Escape go back too. The page is a `tab_panel` named by its title.
- **Search across every row.** A page not shown isn't built, so each `PreferencesPage` lists the rows it holds
  (`rows`: title and subtitle). Typed, the search ranks them all, fuzzily, as a list "Results" in the sidebar, each
  with its page ("General › Reset sub-tasks"). A click, Enter on the list, or Enter in the field (the first result)
  opens the row's page and focuses the row: the control whose node its title names, not a label or group of the
  same name. A row on a sub-page says which (`sub: .{ .name, .title }`) and the sub-page is pushed over its page; a
  row hidden in a closed expander is the page's to open while `d.seeking()` names it. Nothing found is a `status`,
  "No Results Found".
- **Escape** goes back from a sub-page, then clears the search, then closes the dialog, wherever the focus is in it
  (a search field with text clears its own first); closed, the focus goes back where it was.
- **Narrow.** Below 520 logical pixels inside, the sidebar and the page fold into one navigation, as
  libadwaita's does: the search and the pages list first, a page pushed over it when picked, Back to the list.
  Widened again, the page shown stays beside the sidebar.

The widgets example opens one from File › Preferences or Ctrl+,.

The about dialog is libadwaita's [`AdwAboutDialog`](https://gnome.pages.gitlab.gnome.org/libadwaita/doc/main/class.AboutDialog.html):

```zig
const r = try w.aboutDialog(f, @src(), &app.about_open, .{
    .name = "Notes",
    .icon = zui.icons.lucide.notebook,
    .version = "1.2.0",
    .developer = "Ada Lovelace",
    .website = "https://example.org",
    .copyright = "© 2026 Ada Lovelace",
    .license = "MPL-2.0",
    .license_text = mpl_text,
    .developers = &.{ "Ada Lovelace", "Charles Babbage" },
    .release_notes = "Faster start-up.",
}, .{});
if (r.website) _ = f.openUri("https://example.org") catch {};
```

Its main page shows the app's icon, name, developer and version, then rows: the website, What's New, Credits and
Legal, those with nothing behind them left out. The website row is returned for the app to open, as a rich label's
followed links are. The other rows lead to pages: the release notes; a group per kind of credit (developers,
designers, artists, translators); and the legal page, with the app's copyright and license, then zui's own
third-party notices: the Unicode data, Lucide's icons, X11's keysyms and the bundled fonts' licenses. Those are the
files the package's named path `licenses` gives an app to install, embedded in zui (`w.notices`), so they reach users
of an app that shows them. A page replaces the main one, with a back button that gets the focus; going back puts the
focus on the row that led there. A page taller than the dialog scrolls with the wheel and its bar; what's scrolled out
takes no pointer input, and a control the focus comes to (by Tab, Shift+Tab or Back) is scrolled into view. Escape or
the close button closes the dialog, and opened again it starts on its main page. In [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11): the pages
on a [navigation view](#navigation-views), sliding in, with Alt+Left, the mouse's back button and Escape going back
(Escape on a page goes back before it closes the dialog).

## Rich labels

A rich label is wrapped text whose byte ranges, spans, have their own style, colour or link
([#422](https://github.com/forinda/z-ui/issues/422)): help text, an about box, a message with a link in it.

```zig
const text = "Read the manual, or ask us.";
const spans = [_]w.RichSpan{
    .{ .start = 9, .end = 15, .link = "https://example.org/manual" },
    .{ .start = 24, .end = 26, .style = .{ .bold = true }, .link = "mailto:help@example.org" },
};
const r = try w.richLabel(f, @src(), rect, text, &spans, .{ .selectable = true });
for (r.activated) |k| _ = f.openUri(spans[k].link.?) catch {}; // the app opens what was followed
```

`w.richLabelContent` sizes it for [layout](/how-it-works/text-and-frames#layout): its widest line, its longest word, and its
height at a width, wrapped with the spans' styles.

How it works:

- **Wrapped with its styles.** The text is shaped with its spans' bold and italic (made up where the font has no such
  face) and wrapped between words to the rect's width ([UAX #14](https://www.unicode.org/reports/tr14/)), each line in
  its paragraph's direction; lines go from the top, and what doesn't fit is clipped.
- **Links are the app's to follow.** zui doesn't open them. A click (a press and release on the link that didn't move
  past the drag threshold) or Enter on a focused link puts its span's index in `activated`; two followed in one frame
  are both there, in order. A link's target is often not a URI (a page of the app's own, a "more…" that expands), and
  a widget that opened things behind the app's back couldn't be stopped or tested. GTK's `activate-link` signal makes
  the same choice, with a default. `f.openUri` opens only `http`, `https`, `mailto` and `file` links, so a hostile
  target goes nowhere.
- **Each link is a stop.** Links are drawn in the accent and underlined (a pair the contrast audit already holds), and
  each is its own Tab stop; Enter follows it (Space doesn't, as in browsers and GTK), and the pointer over it is a
  hand. A link wrapped over two lines is one link in two parts: both take clicks, and both are outlined when it has
  focus. A part clipped out of the rect takes no clicks, and a link with nothing showing is no Tab stop. Ctrl+C on a
  focused link with nothing selected copies its target, as GTK's.
- **Selectable text** selects as a text field's: a drag, a double click for a word, a triple click for all,
  Shift+click to extend; focused, Ctrl+A, Shift+arrows and Ctrl+C. A drag that starts on a link selects and doesn't
  follow it; a press on a link collapses the selection first, so a click there follows the link. Selected text, links
  and their underlines included, is drawn in the text colour on the selection. A selection made becomes the primary
  selection, and a selectable label is a Tab stop before its links, outlined when the keyboard brings focus to it.
- **For screen readers**, as GTK 4's `GtkLabel`: the label is a `label` node with its text, its selection in its caret
  (AT-SPI Text gives the text and the selection), and each link a `link` node under it, named by its text, with the
  "click" action. A link's node has its first part's bounds, so a screen reader's click lands on it.

## Info bars

An info bar is a message across the top of what it is about, with buttons for what to do about it
([#425](https://github.com/forinda/z-ui/issues/425)): "The file changed on disk. Reload?" It sits inline, above the
content, and stays until it's answered or closed, where a [toast](#what-there-is) goes by itself. It is modelled on
GTK 4's `GtkInfoBar` and libadwaita's `AdwBanner`.

```zig
const acts = [_]zui.Action{ .{ .name = "reload", .label = "Reload" }, .{ .name = "keep", .label = "Keep" } };
const msg = "The file changed on disk.";
const opts: w.InfoBarOptions = .{ .severity = .warning, .actions = &acts };
// In a column, above the content: the same `src` for both, so the
// layout's height follows the bar as it slides.
const here = @src();
const top = try l.node(column, .{ .width = .grow, .content = try w.infoBarContent(f, here, msg, app.changed, opts) });
const body = try l.node(column, .{ .width = .grow, .height = .grow });
l.solve(area);
const r = try w.infoBar(f, here, l.rect(top), msg, &app.changed, opts);
for (r.pressed) |k| app.run(acts[k].name); // or zui.action.dispatch: each press fires its action
```

Placed by hand instead, `r.height` is how far down what follows goes.

How it works:

- **Severity** is GTK's message types: `info`, `warning`, `error`, `question`. It picks the icon (Lucide's info,
  triangle alert, circle x and circle question mark) and the colour of the icon and the bar's edge on the surface:
  the accent for info and questions, the theme's `warning` for warnings, `invalid` for errors. `warning` is a new theme
  colour, held to 3:1 on the background and the surface by the [contrast audit](/guide/themes) (1.4.11: an icon and an
  edge, not text) and raised with the rest in high contrast. The colour isn't the only sign: the icons differ in
  shape, and the icon's node is named by the severity ("Warning").
- **Buttons are actions**, as the [toolbar's](#toolbars): each fires its action's name for `action.dispatch`, and
  `pressed` lists the ones pressed this frame as indexes, in the bar's order, so two pressed in one frame (Enter on one,
  a click on another) both come. A disabled action is a muted button that takes nothing. Pressing a button doesn't
  close the bar: the app decides, as with GTK's `response` and AdwBanner's `button-clicked`.
- **Closing.** The close button, or Escape while a button or link in the bar has focus (GtkInfoBar's binding), sets
  `revealed` false and `closed`. `closable = false` leaves both out, for a bar that must be answered.
- **The message** is a [rich label](#rich-labels): bold, colour and links through `spans`; links followed come back in
  `links`.
- **Showing and hiding.** `revealed` slides the bar in and out as GtkRevealer's slide-down does, over 250 ms of
  ease-out-cubic: its bottom shows first, and its height (`r.height`, `infoBarContent`'s) is the part shown, so the
  content below moves with it. A bar built revealed for the first time slides in. While it slides it takes no clicks
  and no Tab: only a bar wholly shown does, so nothing half hidden, or on its way out, can be pressed or focused.
  Under reduced motion it's there, and gone, at once. A bar showing nothing has no nodes.
- **For screen readers** the bar is an `alert` for errors and warnings and a `status` for info and questions, as
  [WAI-ARIA](https://www.w3.org/TR/wai-aria-1.2/#alert) puts them (an alert is important and usually
  time-sensitive; a status advisory), named by its message, with its icon, message, buttons and close under it. One
  that appears is announced as toasts are: its node comes, and the [AT-SPI bridge](/how-it-works/screen-readers) sends
  `ChildrenChanged` `add` for it, which Orca presents for alerts. GtkInfoBar does the same (GTK sends no announcement
  for it either).

## Splits

`w.split` shares a rect between two panes at a fraction the app keeps. `w.splitN` holds any number, each a
`w.Pane` the app keeps across frames and saves with its settings: plain numbers.

```zig
// app.panes: [3]w.Pane = .{ .{ .size = 0.2, .min = 160, .collapsible = true }, .{ .size = 0.6, .min = 200 }, .{ .size = 0.2, .collapsible = true } }
const r = try w.splitN(f, @src(), rect, .row, &app.panes, .{ .label = "Workbench" });
// r[0] the sidebar, r[1] the editor, r[2] the outline; a folded pane's rect is empty
```

- **Sizes.** A pane's `size` is its share of the room against the other open panes' sizes. Moving a divider writes
  every open pane's size back as fractions of the room, summing to 1, so a window resized later keeps the
  proportions. A pane under its `min` is raised to it and the others share what's left by size. When the minimums
  don't fit together, they shrink together.
- **Dividers** are window splitters, as in WAI-ARIA, one between each two panes. Each moves only its two
  neighbours: dragged, 16 px per arrow key, to a neighbour's minimum with Home and End. Each is a `separator` whose
  value is its place in percent, with a `range` from one neighbour's minimum to the other's.
- **Folding.** Enter or a double click on a divider folds the `collapsible` pane beside it away (the first one if
  both are). Doing it again opens it at the size it had: a folded pane keeps its `size`. A folded pane dragged open
  is open again. The last open pane doesn't fold
  ([#434](https://github.com/forinda/z-ui/issues/434)).

## Tabs

`w.tabs` is a strip of tabs, one chosen: a click, or Left, Right, Home and End while it has the keys. `w.tabBar` is
the same strip saying what was closed and moved, for documents an app opens and closes
([#432](https://github.com/forinda/z-ui/issues/432)):

```zig
const r = try w.tabBar(f, @src(), strip, app.names(), &app.doc, .{ .label = "Documents", .closable = true, .reorder = true });
if (r.moved) |m| app.move(m.from, m.to); // `app.doc` already follows the moved tab
// r.closed: the tabs asked closed, in order. Remove them highest first, so the indexes left still hold:
for (app.highestFirst(r.closed)) |k| {
    app.doc = w.tabAfterClose(app.doc, k, app.count());
    app.remove(k);
}
```

- **Overflow.** Tabs wider than the strip scroll, as libadwaita's `AdwTabBar` does, rather than GtkNotebook's arrow
  buttons: nothing takes room from the tabs, and the close buttons follow `AdwTabBar` too. The wheel scrolls the
  strip (up and down as well as sideways), and the chosen tab glides into view when it changes, its underline going
  along. Tabs scrolled out of view stay in the semantic tree, marked clipped.
- **Closing.** With `closable`, each tab has a close button (Lucide's x), drawn on the chosen tab and on the one under
  the pointer. A click on it, a middle click on the tab, or Ctrl+W while the strip has the keys asks to close.
  The strip closes nothing itself: `closed` lists the tabs asked, each once, in the order asked, and the app removes
  them, perhaps after asking to save. `tabAfterClose` gives the tab to choose next: the one after the closed one,
  sliding into its place, or the one before when it was the last, as `AdwTabView` does.
- **Unsaved.** `modified` (one bool per tab) puts a dot where the close button goes, as VS Code and Zed do: the
  pointer over the tab turns it back into the close button. Screen readers hear the tab described "Modified", so the
  app's label stays the file's name.
- **Icons.** `icons` (one optional `Icon` per tab, shorter than the tabs for none) draws an icon before the label at
  16 px, tinted as the label where the icon says `currentColor`, its own colors kept: an editor's file icons. The tab
  is that much wider. The icon is presentational: the tab is read by its label.
- **Moving.** With `reorder`, a tab dragged along the strip moves there, a line in the accent marking where it lands
  (the drag logic is the list's). Ctrl+Shift+Page Up and Page Down move the chosen tab, as GTK's notebook does.
  `moved` is `{from, to}`, as a list's rows; `selected` follows, so the same tab stays chosen.
- **In one frame.** A click and a close in the same frame both come back, in the order they came: a click on a tab
  then Ctrl+W closes the tab just clicked. A frame has moves or closes, not both: the first kind wins. Out of memory
  leaves `selected` as it was.
- **For screen readers** the strip is a tab list of tabs, as before; each close button is a "Close README.md"
  button inside its tab, there whether drawn or not, and the tabs' order is the app's, so it follows a move.

The `widgets` example's Preview has a strip of document tabs that close and move.

## Comboboxes

A combobox is a text field over a list of options that filters as you type
([#427](https://github.com/forinda/z-ui/issues/427)): a country out of two hundred, a tag out of many. It follows
WAI-ARIA's [editable combobox with list autocomplete](https://www.w3.org/WAI/ARIA/apg/patterns/combobox/examples/combobox-autocomplete-list/)
and GTK 4's `GtkDropDown` with search. The `dropdown` stays for a short list picked without typing.

```zig
const countries = [_][]const u8{ "Ghana", "Kenya", "Rwanda", "Tanzania", "Uganda" };
// One choice: the value is the field's text.
const r = try w.combobox(f, @src(), rect, gpa, &app.country, &countries, .{ .label = "Country" });
// Many: what's picked is a list of texts, shown as chips; the query is what's typed.
const c = try w.multiSelectContent(f, app.visiting.items); // its height at a width, for layout
const m = try w.multiSelect(f, @src(), rect2, gpa, &app.visiting, &app.query, &countries, .{ .label = "Visiting" });
for (m.changes) |ch| app.log(ch.kind, ch.text); // .picked or .removed, the option's index or null
```

How it works:

- **Filtering.** What's typed is matched against every option by `zui.text.fuzzy` (the palette's matcher, shared:
  `fuzzy.rank`), best first, the matched letters in the accent. Typing opens the list; so does a press in the
  closed field or on its chevron, or Alt+Down. With nothing matching, the list says "No matches".
- **The focus stays in the field.** Down and Up move the active option (highlighted; none until you move), Page Up
  and Page Down by a list's worth; Home, End, Left and Right stay in the text. Enter picks the active option, else an
  option the text names (any case), else, with `allow_custom`, the text itself. Escape closes the list and keeps the
  text; a second Escape clears it. Alt+Up closes; Tab picks nothing and moves on. A click on an option picks it.
- **One choice.** A pick sets the text to the option's and closes the list. Without `allow_custom`, text that names
  no option is cleared when the field is left, so the value is always an option or empty.
- **Many.** `multiSelect` shows the picks as chips inside the field, wrapping onto more lines (the layout's flex wrap;
  `multiSelectContent` gives the height for a width). Each chip's x removes it, and Backspace in the empty field
  removes the last. The list stays open after a pick, its picked options checked; picking one again removes it.
  Chips aren't focus stops: there is no chip pattern in WAI-ARIA or GTK to follow, and the keyboard reaches every
  pick through the list and Backspace.
- **What comes back.** `changes` lists every pick and removal of the frame, in the order they happened: a chip
  removed by Backspace then an option picked by Enter come as both, in that order. Removals by Backspace and by a
  chip's x are taken in event order too: a Backspace removes a chip only if the query was empty at that very key,
  so of two Backspaces in one frame, the first emptying the query, the second takes a chip. Escape's clear and a
  pick happen in key order with typing too: Escape then Backspace removes a chip, and text typed after a pick or an
  Escape stays.
- **For screen readers** the field is a combo box with a caret, so [AT-SPI](/how-it-works/screen-readers) gives it
  editable text, and it has a popup, is expanded while the list shows and controls the list. It is the widget's first
  node (a multi-select's chip buttons come after it), so a [form field](#form-fields) labels and marks the field, not a
  chip's button. Each option is a list item named by its text (checkable and checked in a multi-select). AT-SPI has
  no active descendant, so the active option is selected and takes the focus from the field, as Firefox and Chromium
  report `aria-activedescendant`: the bridge sends it a focus event, and when the list hides (or nothing is active)
  the field gets it back. Each chip's x is a "Remove Kenya" button a screen reader can press.
- **In forms.** The values fit [zui.Form](/guide/forms) fields: a combobox edits text, a multi-select a list of texts
  (`std.ArrayList(std.ArrayList(u8))`). The `form` example's Country is a combobox.

## Form fields

A form field puts a label, a hint and an error message around a control
([#428](https://github.com/forinda/z-ui/issues/428)), and ties them together for screen readers, as HTML's
`<label for>` and `aria-describedby` do. The control is any widget: the app builds it between `beginField` and
the field's `end`, in the rect the field gives.

```zig
const fld = try w.beginField(f, @src(), rect, "Email", .{
    .required = true,
    .hint = "We never share it.",
    .@"error" = try zui.validate.messageOf(f, zui.validate.check(app.email.items, &email_rules)), // text or null
    .show = .when_touched,
    .submitted = app.submitted,
});
_ = try w.textInput(f, @src(), fld.control, gpa, &app.email, .{ .placeholder = "you@example.org" });
try fld.end();
```

In a layout, `w.fieldContent(f, "Email", w.fixedContent(f, 0, w.controlHeight(f)), opts)` is the field's size: the
control's, with the label's line above and the message's line below. To put the label beside the control, in a grid's
label column, size that column with `w.fieldLabelContent` and give the field the cell as `label_rect`; the `form`
example does.

How it works:

- **Begin and end, not a callback.** The control is an ordinary widget call, with its own arguments and results
  (`textInput`'s `changed`), as in an expander's content. `end` finds it in what was built in between: the first
  node after the label at its level is the control, the first focusable region is where the label sends focus. No
  widget needs to know it is in a field, and everything is drawn by `end`, once the control's state (disabled,
  invalid) is known.
- **The label** names the control and labels it (`labelled_by`), over a placeholder. A required field draws an
  asterisk after it and gives the control's node `required`, which the [AT-SPI bridge](/how-it-works/screen-readers)
  sends as REQUIRED. A press on the label focuses the control: the label is a second region with the control's id
  that only takes focus, so the press is routed in order with the frame's other events, and typing after it lands in
  the control (two labels pressed in one frame each get their own typing). It is no Tab stop, and it isn't a click on
  the control: a text field's caret isn't moved by it. A disabled control has no focusable region, so its label
  focuses nothing and is drawn muted.
- **The message line** under the control shows the hint in muted text or, in its place, the error, as Material's
  helper text does: so a field with a hint doesn't move when an error comes. The error is drawn in the theme's
  `invalid` (held to 4.5:1 by the [contrast audit](/guide/themes)) after Lucide's circle alert. The message is the
  control's `described_by` and description.
- **Invalid has one source:** the control's node. An error shown sets its `invalid` (aria-invalid, AT-SPI
  INVALID_ENTRY) and outlines it in `invalid`; the field never clears it, so a number field's own invalid text stays
  marked, with its own outline and not a second one.
- **Errors are announced.** The error's node is an `alert`: one that appears is sent as `ChildrenChanged` `add`, as an
  [info bar's](#info-bars) is, and the control's `invalid-entry` state changes with it.
- **Checking is separate.** The app passes what's wrong as a string: from [`zui.validate`](/guide/validation)'s
  rules or any check of its own. zui decides when it shows: `.always`, or `.when_touched`, as the GNOME HIG
  and Material advise, not while someone types a first time but once the field was left or the form sent
  (`submitted`, the app's flag). After that the error follows what the app passes, so it goes as the value is fixed;
  `Ui.run` builds a frame that took input again before showing it, so the frame that shows the typing already shows
  the error gone. `Field.state` has the field's `touched` (left at least once) and `dirty` (its value changed),
  kept across frames.
- **A field with nothing built in it** (a control the app hides) draws nothing and has no nodes.

## Image and PDF views

`imageView` shows an image to look at closely, as GNOME's image viewer does. It starts fitted to its rectangle, never
enlarged past its own pixels. The wheel zooms about the pointer, so what's under it stays there; a drag pans; focused,
+ and - zoom, 0 fits again, 1 shows it at 100 % and the arrows pan. The image never leaves the view. From 8× (its
`grid_from`) the pixels are drawn as squares with a line between each. An animated image plays as `animation` does.

```zig
const r = try w.imageView(f, @src(), rect, .{ .still = photo }, .{ .label = "photo.png" });
// r.zoom: screen pixels per image pixel; r.fitted: following the rectangle as it resizes.
```

An app's own zoom commands (a menu, a toolbar, its own keys) go in `Options.request`: `zoom_in`, `zoom_out`, `fit` or
`actual_size`, done once in that frame as the keys are, about the view's centre
([#1013](https://github.com/forinda/z-ui/issues/1013)). `r.bounds` is where the image was drawn, cut to the view. The
image is drawn by the time it's returned, so a checkerboard showing a transparent image's holes goes under it in the
next frame: keep the last frame's `r.bounds` and draw the checkerboard there before calling `imageView`.

```zig
const r = try w.imageView(f, @src(), rect, .{ .still = photo }, .{ .request = if (zoom_in_pressed) .zoom_in else null });
```

`pdfView` shows a document's pages one under another, as a document viewer does. The `PdfView` is the app's: it
borrows the `zui.media.pdf.Document`, keeps the pages it read, and holds the zoom (0 fits the widest page to the
width) for the app's own buttons to set.

```zig
var view: w.PdfView = .init(gpa, &doc);
defer view.deinit();
// In a frame:
const r = try w.pdfView(f, @src(), rect, &view, .{ .label = "report.pdf", .find = app.query });
// r.page: the page at the middle; r.matches: places the query shows on the pages in view.
```

Only the pages in view are read and drawn; the least recently drawn past `max_kept` (16) are freed, never one the
frame draws. The wheel and the scrollbars scroll; Ctrl+= and Ctrl+- zoom about the middle, Ctrl+0 fits again; Page
Up and Down go a page, Home and End to either end, Up and Down a little. A `find` text is marked wherever it shows on
the pages in view, case aside. Screen readers get a document holding a group per page in view, "Page 2 of 9", its
text as the value.

## Progress and spinners

Work of known length fills a bar or a ring; work of unknown length gets an indeterminate bar or a spinner
([#414](https://github.com/forinda/z-ui/issues/414)):

```zig
try w.progress(f, bar, done / total, .{ .label = "Indexing" }); // 0 to 1
try w.progressRing(f, ring, done / total, .{ .label = "Upload" });
// Unknown length: the results panel is busy while they load.
try w.progress(f, bar, null, .{ .label = "Searching", .busy = results_id });
try w.spinner(f, square, .{ .label = "Loading", .busy = results_id });
// How far it has got, in words, for screen readers.
try w.progress(f, bar, null, .{ .label = "Downloading", .value_text = "3.2 MB received" });
```

How it works:

- **The spinner is libadwaita's.** An arc grows, shrinks and turns over a faint track (15% of the text colour), one
  turn every 1.2 s, its ends eased as `AdwSpinner` eases them
  ([`adw-spinner-paintable.c`](https://gitlab.gnome.org/GNOME/libadwaita/-/blob/main/src/adw-spinner-paintable.c)).
  The line is an eighth of its size wide; it is as big as fits in its rectangle, at most 64 logical pixels. The ring is
  drawn the same way, its arc in the accent over a track in the control colour.
- **The bar of unknown length** moves a block a fifth of its width back and forth, one pass a second, eased at the
  ends, like GTK's progress bar in activity mode.
- **Frames only while they show.** A spinner asks for a frame on a 33 ms grid (about 30 a second): a few-dozen-pixel
  arc moves at most a few pixels a step, smooth to the eye at half the frames of 60 Hz, and every spinner on the grid
  wakes the window once. The bar's block travels its whole width each second, so it asks for every screen frame. Off
  the window, or clipped away (scrolled out of a list), neither asks for anything, and once they aren't built the
  window idles.
- **Reduced motion.** The bar's block stays still in the middle. The spinner becomes a still hourglass, as GTK 4's
  `GtkSpinner` does
  ([gtk!10003](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10003)). libadwaita's `AdwSpinner` keeps spinning
  whatever the setting (its animation ignores `gtk-enable-animations`); zui follows GTK so reduced motion shows a
  still state.
- **For screen readers** ([progressbar](https://www.w3.org/TR/wai-aria-1.2/#progressbar)): the bar and the ring are a
  `progressbar` with a range of 0 to 100 and a value ("42%"); an indeterminate bar is a `progressbar` with no value,
  and a spinner a `progressbar` with no value that is busy, as GTK's and libadwaita's spinners are. `value_text` says
  the value in words ([aria-valuetext](https://www.w3.org/TR/wai-aria-1.2/#aria-valuetext), GTK's
  `GTK_ACCESSIBLE_PROPERTY_VALUE_TEXT`; [#621](https://github.com/forinda/z-ui/issues/621)): "3.2 MB of 10 MB" read
  in place of the percent, the range kept; on a bar of unknown length or a spinner it is the value, with still no
  range. It is not drawn (an amount on screen is a label laid out beside the bar) and never the label, which names
  the work. Each change sends a value event, so round it to change rarely; Orca speaks a moving bar's percent, and
  the words when the bar is read. With `busy`, the
  region the work is for (its node described before: a panel holding the spinner) is marked busy
  ([aria-busy](https://www.w3.org/TR/wai-aria-1.2/#aria-busy)) while the work's length is unknown.

## Transitions

Widgets move as GNOME's do, briefly ([#413](https://github.com/forinda/z-ui/issues/413)):

| What | How | Timing |
|---|---|---|
| Buttons, dropdowns, window controls, segments, toggle and toolbar buttons | the hover and press colour fades in and out | 200 ms ease-out-quad |
| Checkbox | the fill and tick fade in over the outline, and back | 200 ms ease-out-quad |
| Radio | the dot fades in, the ring takes the accent | 200 ms ease-out-quad |
| Switch | the knob slides, the track fades to the accent | 200 ms ease-out-quad |
| Tabs | the underline slides to the new tab | 200 ms ease-out-quad |
| Segmented control | the accent fill slides to the new segment | 200 ms ease-out-quad |
| Expander, accordion | the content reveals, clipped to a growing height; the chevron turns | 200 ms ease-out-quad |
| Popups, menus, dropdown lists, the palette, tooltips | fade in, shadow and all | 200 ms ease-out-quad |
| Toasts | each fades in as it comes | 300 ms ease-out-cubic |
| Info bar | slides down in and up out, what's below moving with it | 250 ms ease-out-cubic |

The timing is libadwaita's: its stylesheet gives buttons, checks and switches `$button_transition: background 200ms
$ease-out-quad` ([`_common.scss`](https://gitlab.gnome.org/GNOME/libadwaita/-/blob/main/src/stylesheet/_common.scss)),
and its toasts show over 300 ms of ease-out-cubic (`SHOW_DURATION` in
[`adw-toast-overlay.c`](https://gitlab.gnome.org/GNOME/libadwaita/-/blob/main/src/adw-toast-overlay.c)). The curve
is `zui.animate.transition`, for an app that wants to match:

```zig
// The kit's own timing, for an app's widget.
const t = try f.animate(.of(id, @src(), 0), if (open) 1 else 0, zui.animate.transition);
const color = theme.colors.control.mix(theme.colors.accent, t); // in linear light
```

How it works:

- **Built on animated values.** Each transition is an [animated value](/how-it-works/text-and-frames#animated-values)
  under a key of the widget's own: 0 to 1 for a colour or a fade, a place for a slide. What has just appeared starts
  at 0 (`f.animateFrom(key, 0, 1, curve)`); anything else starts where it is.
- **Colours mix in linear light** (`Color.mix`), as the renderer blends, so a fade looks even rather than dipping dark
  half way.
- **Fades are groups.** A popup fading in is drawn into an offscreen group put back at its opacity, shadow included;
  once there it is drawn as before, with no group.
- **Places glide, not pixels.** The tab underline and the segment fill glide through the tabs' places (1.4 is 40% of
  the way from the second to the third), so a strip that moves or resizes takes them along at once.
- **Input never waits.** A transition changes only what is drawn. A menu still fading in takes the click on its item;
  a popup blocks what is beneath from its first frame.
- **Idle stays idle.** Frames are asked for only while something moves; settled, a widget draws exactly as it did
  before transitions, and the window asks for nothing.
- **Reduced motion.** Under the desktop's reduced motion (or the app's `ui.reduced_motion`) everything is there at
  once.

## Highlights

- **Keyboard first.** Tab and Shift+Tab move focus; Space and Enter activate; arrows move sliders and tabs and move
  within focus groups (radios, toolbars). A focus
  ring shows where you are.
- **Themed and readable.** Colours come from the theme, and text and edges meet WCAG contrast in dark and light.
- **Described.** Every widget adds itself to the semantic tree with a role, label, value and state, so tests and
  agents can find it.
- **HiDPI.** Sizes are logical pixels, scaled per window (planned: times the app's zoom, `ui.zoom`, [#639](https://github.com/forinda/z-ui/issues/639)).

## Limits

- The text field lays out left to right. A drag after a double or triple click doesn't grow the selection by words. A
  password field takes no input method (keys go straight to it, so none types CJK into it), has no "show text" button,
  and the caret's blink timeout is GTK's 10 s, not the desktop's. The text area lays out every
  paragraph every frame, each shaped and wrapped once and then cached: fine for notes and pages of text, slow for a
  large file. Its arrow keys move through
  right-to-left text in memory order, not on screen.
- Text area spans are visual only: screen readers don't get them as text attributes. Underlines take the primary
  font's metrics, and a wave starts at its piece's left edge, so it shifts as a span grows. A disabled area draws
  span colours as given.
- The wheel over a gutter doesn't scroll its text area. A click on a gutter line that the same frame scrolls out of
  view is dropped. One icon and one bar per line take clicks; more of a kind on a line are drawn only.
- Folding: hidden lines aren't marked for screen readers (no collapsed attribute) and the placeholder isn't a node of
  its own; it sits after the header's last row on the right, even for a right-to-left header. Fold line numbers apply
  to the text after the frame's edits, so an edit above or in a fold shifts it until the app recomputes its folds; a
  caret put at the text's end inside a fold that runs to the end (Ctrl+A, or code) doesn't ask it open.
- Several carets: at most 32. Typing at several carets undoes a character at a time (one caret's typing undoes a word
  at a time). A paste goes in whole at every caret (VS Code splits a paste of as many lines as there are carets, one
  each); the input method's composing text shows at the main caret only, and goes in at all of them once committed.
  Ctrl+D is case sensitive and matches inside words too.
- Atomic ranges: a click's nearer edge is measured in bytes, not pixels. A chip takes no room in the layout: its pill
  reaches 2 px past the text, over a neighbouring glyph with no space between. Screen readers read a chip as plain
  text.
- Find bars: the bar is a group, not ARIA's search landmark (zui has no such role yet); Escape on a toggle whose
  tooltip shows closes the bar rather than only the tooltip; no history of past queries (VS Code's Up and Down in the
  field).
- Tooltips: the gap to a tooltip is bridged by its rows, not a grace time, so a pointer leaving the widget sideways
  before heading down hides it; the wheel on a tooltip hides it, its first notch spent there; a press on a tooltip
  reaching past a popup it's in closes the popup; a tooltip found by its rect (no `.widget`) on a disabled widget shows by the pointer's place and describes
  nothing.
- The resize borders sit inside the window's edge, a few pixels wide, with no shadow around the window.
- Submenus go one level deep: a submenu's items don't open submenus of their own. Mnemonics work in menu bar titles
  only, ASCII letters and digits; items in an open menu have none.
- Image view: the wheel always zooms (it can't tell Ctrl+wheel apart), so inside a scrolled page it takes the
  page's wheel over it.
- PDF view: pages are read on the frame's thread as they come into view, so a big page holds a frame up; text can't
  be selected; find marks only the pages in view, places a match by its share of its line's text, misses matches
  across lines, and doesn't step through them ([#741](https://github.com/forinda/z-ui/issues/741)).
- List rows are all the same height. A selection is one range of rows (no Ctrl+click to add rows or type-ahead).
- A table's keys move through rows, not cells, and its titles are clicked, not focused: no sorting from the keyboard.
- Resizing a column fixes the widths of the growing columns before it, so its edge stays under the pointer; they no
  longer grow with the window.
- Sliders and progress bars are horizontal only.
- Color pickers: the eyedropper only in the main window, and only on Linux with the Screenshot portal; no OKLCH or
  HSL fields, no undo inside an open popup but Escape, and the swatches are the app's: the user can't add or keep any. The area is
  sampled 64 × 64, so between samples it is within 3 levels of the exact colour. Swatches sit in one row; those past
  its width aren't shown.
- Date and time pickers: English names, ISO text and weeks from Monday until locales
  ([E31](https://github.com/forinda/z-ui/issues/439)); the arrows aren't swapped for right-to-left text
  ([#440](https://github.com/forinda/z-ui/issues/440)). 12 or 24 hours is the app's choice, else the desktop's
  (GNOME's `clock-format`, [#577](https://github.com/forinda/z-ui/issues/577); KDE's locale with
  [#440](https://github.com/forinda/z-ui/issues/440)). No seconds, time zones, ranges of days, week numbers or
  per-day rules; hours and minutes clamp rather than wrap. Today is the system's on Linux, UTC elsewhere until
  [#584](https://github.com/forinda/z-ui/issues/584) and [#585](https://github.com/forinda/z-ui/issues/585).
- Tabs: a drag doesn't scroll the strip near its ends, so a tab lands only where the strip shows (scroll with the
  wheel while dragging); no list of every tab for a crowded strip (AdwTabBar has none either; AdwTabOverview is a
  separate view); a close and a move landing in one frame keep only the first kind.
- A menu's scrollbar overlays its items' right ends, as GTK's overlay scrollbars do, and can't be clicked on its track
  to jump.
- Spinners and indeterminate bars run off the frame clock, not from when they appeared: one may come in mid-turn, and
  every spinner turns together. A region marked busy must be described before the spinner or bar.
- Actions: a shortcut is one key with modifiers, no sequences (Ctrl+K Ctrl+S); a held key fires once; shortcuts still
  fire while a modal dialog is open (the app knows it is); action icons are a name only, not drawn yet, though
  [vector icons](/guide/icons) exist. Two actions with one shortcut both fire.
- Things fade in, never out: a popup, menu, tooltip or toast is gone the frame it closes (GTK's popovers close at
  once too). A list's disclosure chevron and the highlight in menus don't move.
- Segmented controls and toggle groups share their width equally and show text, not icons. A badge attaches to the
  node described just before it: tabs, segments and list rows have no badge of their own yet, and a tooltip built
  after the badge replaces the description it added.
- Expanders and accordions: the app gives the content's height (nothing measures what it holds yet); closing snaps
  the content away rather than sliding it shut, as popups close at once; the header is a button, not inside a heading
  as the APG suggests; an accordion's headers are a control high.
- Toolbars are one row, left to right, with text buttons: no vertical toolbars, no icons yet, and the
  overflow is all or nothing past the cut (no item kept in view by priority). A frame that runs an item from the more
  menu still says the button is expanded; `Ui.run` shows the frame built after, closed.
- Focus groups: Left and Right don't swap in right-to-left layouts (zui has no layout direction yet); groups don't
  nest (a radio group inside a toolbar); an arrow and a Tab in the same frame move focus as if the Tab came first.
- Rich labels: no context menu on links (Open, Copy link), no visited state, and a link's target isn't given to
  screen readers (no AT-SPI Hyperlink interface; its node and action are there). Up/Down don't move a selection and
  Shift+Home/End go to the text's ends, not the line's; selection changes send no AT-SPI event (a reader asking finds
  them). A drag after a double or triple click keeps the selection, as in the text field.
- Info bars: the buttons stay on the message's line, the message wrapping into what they leave (GTK moves them below
  on a narrow bar). No announcement API (GTK 4.14's `gtk_accessible_announce`): a bar is heard by its node appearing,
  so a message changed in place isn't announced again.
- Comboboxes: options are text only (no icons or details beside them); chips aren't focus stops (a removal by the
  keyboard goes through the list or Backspace); which options are picked is found by comparing texts each frame,
  fine for hundreds.
- Preference rows are one height: the title and subtitle are a line each, cut with an ellipsis. An entry row's title
  sits beside its field, not inside it as libadwaita's floating title. An expander row is told how many sub-rows it
  has, and holds one level of them. A combo row's menu opens under the whole row, not at its value.
- The about dialog: a page replaces the main one at once (no slide), credits are names (no links or e-mail
  addresses), the app's icon is a vector icon (no icon theme names yet), and the license and notices are laid out
  whole each frame.
- Form fields: the hint and the error are one line each, cut with an ellipsis, and a hint isn't read while an error
  replaces it (a node has one `described_by`). Hovering a label hovers its control (a text field shows its I-beam
  there). A field without a hint grows by a line when an error comes.
- An app asked to confirm a close that never answers keeps its window: zui has no timeout or forced close (the
  desktop's "not responding" is the way out).

API: [zui reference](https://forinda.github.io/z-ui/).

---
title: "Widgets"
description: "How zui's widgets work: plain functions drawing into a rect, input and focus, keys sent to the widget focused when they came, the text field, layers and popups, the workbench pieces."
group: "Layers"
order: 6
---

# How it works: widgets

A widget is a function. It takes the frame, the rectangle it goes in, what it shows and its options. It draws into the
frame's draw list, routes its input, describes itself in the semantic tree, and returns what happened (a click, a
changed value). There are no widget objects and no tree to keep in sync. The code is in `src/ui/widgets/`, exported
as `zui.widgets`. Read it next to [Text and frames](/how-it-works/text-and-frames), which covers the frame, input
routing and layout these build on.

```zig
fn build(app: *App, f: *zui.Ui.Frame) !void {
    const w = zui.widgets;
    const sides = try w.split(f, @src(), .{ .x = 0, .y = 0, .w = f.width, .h = f.height - 24 }, .row, &app.sidebar, .{ .min_a = 120 });
    const files = try w.panel(f, sides[0], .{ .title = "Files" });
    if (try w.button(f, @src(), .{ .x = files.x, .y = files.y, .w = 80, .h = 28 }, "Open", .{ .kind = .primary })) app.open();
    _ = try w.textInput(f, @src(), .{ .x = sides[1].x + 8, .y = 8, .w = 240, .h = 30 }, app.gpa, &app.query, .{ .placeholder = "Search" });
    try w.statusBar(f, .{ .x = 0, .y = f.height - 24, .w = f.width, .h = 24 }, &.{"main"}, &.{"Ln 1, Col 1"});
}
```

## The pattern

- **The caller gives the rect, in pixels.** It comes from [layout](/how-it-works/text-and-frames) (`l.rect(node)` after
  `solve`) or is worked out by hand. Widgets that know their size offer it to layout: `labelContent` and
  `buttonContent` return a `layout.Content` (widths, and a height for a given width for wrapping text). Layout is
  solved before drawing, so a frame doesn't depend on the one before it. There is no layout pass a frame late, as
  some immediate-mode toolkits have.
- **Options are a struct with defaults.** Sizes are logical pixels, which the frame's scale turns into pixels. Colours
  and sizes left `null` come from the [theme](/design): `control`, `control_hover` and `on_accent` for controls,
  `border` for edges, `selection` and `caret` for text. Each is tested against the background for WCAG contrast (4.5:1
  for text, 3:1 for edges and marks).
- **Values belong to the caller.** A checkbox flips a `*bool`, a slider moves a `*f32`, a radio sets a pointer to an
  enum, a text field edits an `std.ArrayList(u8)`. The widget returns true in the frame it changed one.
- **IDs come from `@src()` and a key.** A widget's ID is the place in the code that built it, its `key` option, and
  the scope (`pushId`). Widgets built by one call in a loop need a different `key` each. The ID finds the widget's
  state across frames (`Frame.state`: a text field's caret, a popup's last position) and its input.
- **Fonts are the frame's.** Text is drawn with `Ui.faces`. Without fonts a widget draws no text but still describes
  itself.
- **Every widget describes itself.** It adds a node to the semantic tree, with a role (`button`, `checkbox`, `switch`,
  `radio`, `slider`, `progressbar`, `text_input`, `tab_list`, `tab`, `separator`, `status`…), a label, a value and a
  state (`checked`, `disabled`, plus hover, press and focus from input routing). Tests and the
  [debug server](/how-it-works/debug-server) read it. Decorative icons and images (no label) stay out of it.

## Input, focus and keys

A widget registers its rectangle with `Frame.interact(id, rect, sense)`. That region takes the next frame's events, and
the call returns how the widget is being used this frame: hovered, pressed (and where), held, clicked, focused. A
click is a press and a release over the same widget, even within one frame.

Focus comes from a click or from Tab and Shift+Tab. Each key, text, preedit or paste event goes to the widget that was
focused **when the event came** (`Frame.targets`), not the one focused at the end of the frame. So if the frame holds
"one", Tab, "two", the first field gets "one" and the second gets "two". Widgets read events through
`common.sentTo(f, n, id, i)`.

The keys follow the [WAI-ARIA Authoring Practices](https://www.w3.org/WAI/ARIA/apg/patterns/):

| Widget | Keys |
|---|---|
| Button | Space or Enter, once per press: holding the key doesn't repeat it. |
| Checkbox, switch, radio | Space flips or chooses. Enter doesn't, since it submits forms. |
| Slider | Arrows move a step, Page Up/Down ten steps, Home/End go to the ends. These repeat while held. |
| Tabs | The strip is one Tab stop. Left/Right choose the previous or next tab (wrapping around), Home/End the ends. |
| Split divider | Arrows move it 16 logical px. Home/End send it to the panes' minimums. |
| Text field | Below. |

Disabled widgets register no region, so they take no input or focus, and they say `disabled` in the tree.

## Controls

- **Label.** One line, cut with "…" when it is too wide, or wrapped between words (UAX #14). Each line is shaped in its
  paragraph's direction (UAX #9, P2/P3), and `start`/`end` alignment follows that direction. `content` gives widths in
  whole pixels, rounded up: layout rounds rects to whole pixels, and text a fraction wider than its rect would be cut.
- **Icon, image, separator, spacer.** An icon is one glyph from any font. An image is drawn `contain`, `cover`
  (clipped) or `fill`. A separator is a whole-pixel line, and a spacer is a layout node that takes the room left.
- **Button and icon button.** Normal, or `primary` in the accent. Its label is drawn with `label.draw`, so the
  button's node in the tree carries the text and the label isn't a node of its own.
- **Checkbox, switch, radio.** A mark and its text; the whole rectangle takes the click.
- **Slider.** A press jumps the thumb and a drag follows the pointer. With a `step`, values snap to it. They are worked
  out in f64 and rounded to the step's decimals, so nine steps of 0.1 are 0.9, not 0.90000004. NaN values and NaN or
  infinite bounds don't panic and never write NaN back to the caller.
- **Progress bar.** A clamped fraction, given as a percentage in the tree.

## The text field

`textInput` edits text the caller owns. The caret, the selection's other end, the horizontal scroll and the input
method's preedit are widget state. They are pulled back inside the text, onto a character boundary, when the caller
changes it.

- **Typing** goes in at the caret, replacing the selection. Control characters are dropped; newlines and tabs become
  spaces. `max_len` cuts input on a character boundary.
- **Moving.** The caret moves by grapheme cluster (UAX #29), so an emoji with a skin tone is one step. With Ctrl it
  moves by word, Home/End go to the ends, and Shift selects. Backspace and Delete remove a cluster, a word with Ctrl,
  or the selection.
- **Clipboard.** Ctrl+A, C, X and V. Text from another app is read in the background: a paste that has to wait goes
  in when its `paste` event comes. Cut deletes only what reached the clipboard.
- **The pointer.** A click places the caret at the nearest cluster edge, and a drag selects. Pointer events are handled
  in order with keys and text, so a click and then typing in one slow frame types where the click put the caret.
- **Input methods.** While the field is focused, the caret's rectangle goes to `Frame.text_area`, so the input method
  shows its candidates there. The preedit (text being composed) is drawn underlined at the caret until it is
  committed. A commit that comes with the next composition (Korean: one syllable done, the next begun) keeps that
  composition.
- **Enter** sets `submitted`.

## Layers and popups

A menu built inside a toolbar has to draw over the editor that is built after it, and take clicks before it.
`Frame.pushLayer(z)` and `popLayer` handle that:

- **While a layer is built,** `Frame.list` is the layer's own draw list, and the input regions registered in it are
  kept apart.
- **`Frame.end`** puts the layers over the base, ordered by `z` (`popup`, then `tooltip`) and then in the order they
  were pushed, so a submenu goes over its menu. It does the same for their input regions, so they take events first.
  `Ui.run` ends every frame it builds; a frame built by hand calls `end` itself.
- **A layer starts unclipped.** Clips in the base have ended before its commands run.

`place` puts a popup on the side of its anchor you ask for. It flips to the opposite side when that side has more
room, then slides and shrinks to stay in the window. `beginPopup` and `endPopup` draw a popup there:

- It takes an `open: *bool`.
- It blocks presses, scrolls and focus from reaching what is beneath it.
- It closes on Escape, or on a press outside it and its anchor. A press on the anchor belongs to the anchor's widget,
  which can toggle the popup.
- A popup opened inside another one (a submenu) tells its menus where it is. A press in the submenu is then inside the
  menus too, and Escape closes the innermost popup first.

## The workbench pieces

- **`split`.** Two panes, side by side or stacked, with a whole-pixel divider. The divider is a focusable window
  splitter: drag it (the pointer becomes a resize cursor) or use the keys. The fraction is written back only when the
  divider moves, so a window too small for the panes' minimums doesn't lose it.
- **`tabs`.** A strip of labels with the chosen one underlined in the accent. Tabs wider than the strip are clipped.
- **`panel`.** The surface colour with a border and an optional title. It returns the content rect inside its padding.
- **`statusBar`.** Items at the start and at the end, in small muted text.

## Testing

Each behaviour has a test that fails first. The tests build frames with a test `Ui` that holds the bundled Inter font,
inject events (`click`, `key`, `typeText`), and check the draw list, the semantic tree and the values. Copy and paste
go through a fake clipboard that can also play "still reading".

Golden images (`render/testdata/golden/widgets_*.png`) show each group in the dark and light themes: the basic widgets,
the controls with a focused button, text fields, a popup over text built after it, and a small workbench.

## Limits

These are the `ponytail:` comments in the code:

- **Text field.** Arrows move in logical order, and the field lays out left to right; right-to-left editing comes with
  [#272](https://github.com/forinda/z-ui/issues/272). There is no undo, double-click word selection, Shift+click, caret
  blink or password masking.
- **Radios** don't move focus between each other with the arrow keys; each is a Tab stop.
- **Sliders** are horizontal only, and there is no indeterminate progress bar (it needs an animation clock).
- **Popups** don't move focus into themselves or back to the anchor. Menus, dropdowns, tooltips and modals come with
  [#60](https://github.com/forinda/z-ui/issues/60).
- **Tabs** are clipped, not scrolled, and have no close buttons or drag-to-reorder. A split has two panes; nest splits
  for more.
- **Icons** are glyphs; vector icons come later. There are no image decoders yet.

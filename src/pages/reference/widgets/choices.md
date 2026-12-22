---
title: "Choices"
description: "zui's controls for choosing: checkbox, switch, radio buttons, a segmented control, a toggle group and a toggle button, each bound to a value of yours."
group: "Widgets"
order: 2
---

# Choices

Controls that set a value: on or off, one of n, n of n. Each takes a pointer to your value and returns true in the
frame it changes it.

```zig
_ = try zui.widgets.checkbox(f, @src(), rect, "Wrap text", &app.wrap, .{});
```

![A checkbox and a switch; three radio buttons with Medium chosen; a segmented control on Left; a toggle group with Bold on; a toggle button Inbox with a badge of 3](/reference/widgets-choices.png)

| Widget | Value | Use it for |
|---|---|---|
| `checkbox(f, src, rect, text, *bool, opts)` | `bool` | An option that is on or off, applied later (a form). |
| `toggle(f, src, rect, text, *bool, opts)` | `bool` | A switch: a setting that takes effect at once. |
| `radio(f, src, rect, text, *T, value, opts)` | any `T` | One of a few, all shown. Build several in a focus group: one Tab stop, the arrows choose. |
| `segmented(f, src, rect, labels, *usize, opts)` | `usize` | One of a few, on one bar (a view, an alignment). |
| `toggleGroup(f, src, rect, labels, []bool, opts)` | `[]bool` | Any of a few (bold, italic, underline). |
| `toggleButton(f, src, rect, text, *bool, opts)` | `bool` | A button that stays in. |

In the builder: `ui.checkbox("Wrap text", .wrap)`, `ui.switch_("Autosave", .autosave)`,
`ui.segmented(&.{ "Left", "Center", "Right" }, .alignment)`, bound to your app's fields.

## Options

| Option | On | What it does |
|---|---|---|
| `disabled` | all | Shown, but takes no clicks, keys or focus. |
| `label` | segmented, toggle group | What it chooses ("Align", "Text style"), for screen readers. |
| `style` | all | Overrides the theme's tokens. |
| `key` | all | Tells apart controls built by the same call in a loop. |

## Keys

Space toggles a checkbox, switch or toggle button. In a segmented control or radio group the arrows move and
choose, Home and End go to the ends. In a toggle group the arrows move and Space or Enter toggles.

## Badge

`zui.widgets.badge(f, rect, .{ .count = 3 }, .{ .label = "unread" })` puts a count, a word or a dot at the right end
of a rect, read with the widget built just before it. `on_accent` draws it the other way round, over the accent.

## Limits

- No tri-state (mixed) checkbox.
- A segmented control's segments are equal widths.

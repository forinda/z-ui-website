---
title: "Text fields"
description: "zui's text entry: textInput with placeholder, password, maximum length and undo; numberField with a range and steps; searchField with a clear button and a delayed change."
group: "Widgets"
order: 3
---

# Text fields

A text field edits a `std.ArrayList(u8)` of yours: typing, the clipboard, undo, input methods, the caret blinking at
the desktop's pace.

```zig
_ = try zui.widgets.textInput(f, @src(), rect, gpa, &app.name, .{ .label = "Name" });
```

In the builder: `ui.textField("Name", .name).on(.submit, .save)`, bound to `app.name` and grown with `App.gpa`.

![A text field holding Ada Lovelace; an empty one showing its placeholder; a password as bullets; a number field at 12; a search field with its icon and a clear button](/reference/widgets-text.png)

## textInput

| Option | What it does |
|---|---|
| `label` | Its name for screen readers (the placeholder when empty). |
| `placeholder` | Shown, muted, while the text is empty. |
| `password` | A bullet per character; no copy, cut, undo or input-method preview. |
| `max_len` | Most bytes typing or pasting grows it to, cut on a character boundary. |
| `history` | A `TextHistory` you keep with the text: Ctrl+Z, Ctrl+Shift+Z. |
| `disabled` | Shown, but takes no focus or edits. |
| `trailing` | Room kept at the end for a button drawn over it. |
| `frame` | False draws only the text, for a field inside another's box. |
| `style`, `key` | As every widget's. |

It returns a `Result`: whether the text changed, whether Enter submitted it, its id. A field labelled on screen goes
in a `beginField` (a label, a hint or an error under it); see [Forms](/guide/forms).

## numberField

`numberField(f, @src(), rect, &app.count, .{ .min = 0, .max = 99 })` edits an `f64`: typed numbers clamped, Up and
Down and the wheel stepping. Text that isn't a number is kept and marked invalid.

| Option | What it does |
|---|---|
| `min`, `max` | The range; typed or stepped values are clamped to it. |
| `step` | What Up, Down and a notch of the wheel add or take away. |
| `decimals` | Digits after the point (at most 17). |
| `min_digits` | Zeros in front (2: "09"). |
| `label`, `disabled`, `style`, `key` | As above. |

## searchField

`searchField(f, @src(), rect, gpa, &app.query, .{})`: a search icon, the field, and a clear button while it holds
text. Its `changed` comes `delay_ms` (150) after the last edit, at once on Enter or when emptied. Escape clears it; a
second Escape is yours. Options: `placeholder` ("Search"), `label`, `delay_ms`, `disabled`, `key`.

## Limits

- One line: a multi-line editor is `textArea`.
- No input masks; check the text with [validation](/guide/validation) rules.

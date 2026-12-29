---
title: "Buttons"
description: "zui's buttons: button and iconButton in filled, outline and flat variants, normal or primary, disabled or busy; menu buttons and split buttons."
group: "Widgets"
order: 1
---

# Buttons

A button runs something when clicked, or pressed with Space or Enter while focused. It returns true in that frame.

```zig
if (try zui.widgets.button(f, @src(), rect, "Save", .{ .kind = .primary })) app.save();
```

In the builder: `ui.button("Save").set(.kind, .primary).on(.click, .save)`.

## Variants and kinds

![Normal, Primary and Disabled buttons, each filled, outlined and flat; then an icon button, a menu button and a split button](/reference/widgets-buttons.png)

| Option | Values | What it does |
|---|---|---|
| `variant` | `.filled` (default), `.outline`, `.flat` | A fill; a 1 px edge and no fill; nothing until hovered. Hover fills with `control`. |
| `kind` | `.normal` (default), `.primary` | Primary is the action a dialog or form is for, in the accent. |
| `disabled` | `bool` | Drawn muted; no clicks, keys or focus. |
| `busy` | `bool` | Its node is marked busy; still pressable. |
| `style` | `zui.Style` | Overrides the theme's tokens for this button. |
| `key` | `u64` | Tells apart buttons built by the same call in a loop. |
| `directional` | `bool` | An icon button's icon is mirrored in a right-to-left frame (back, forward). |

## Icon button

`zui.widgets.iconButton(f, @src(), rect, zui.icons.lucide.settings, "Settings", .{})`: the icon, and the text as its
name for screen readers. In the builder its name is shown as a tooltip too.

## Menu button and split button

`menuButton(f, @src(), rect, "Sort", items, .{})` opens a menu of `items` under it on a click, Space, Enter or Down,
and gives back the item picked. `splitButton` is a button and an arrow beside it that opens the menu: two Tab stops,
`SplitResult.pressed` for the main part and `.pick` for the menu. Both take `icon`, `label`, `variant`, `kind` and
`disabled`.

## Accessibility

Each is a `button` node named by its text. A menu button is `has_popup` and `expanded` while its menu shows. Keep
buttons at least 24 × 24: the [audit](/guide/testing) flags smaller ones.

## Limits

- No spinner inside a busy button: draw one beside it.
- No toggle state: use a [toggle button](/how-it-works/reference/widgets/choices).

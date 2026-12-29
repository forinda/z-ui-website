---
title: "Actions"
description: "zui.Action: one command with a name, a label, a shortcut and its state, shown by toolbars, menus, the palette and shortcut labels, and dispatched once a frame however it was asked for."
group: "Concepts"
order: 4
---

# Actions

An action is one thing the app can do, however the user asks for it: a toolbar button, a menu item, a command in the
palette, a shortcut, the desktop. It is plain data the app builds each frame:

```zig
const acts = [_]zui.Action{
    .{ .name = "new", .label = "New", .shortcut = .ctrl(.n) },
    .{ .name = "save", .label = "Save", .shortcut = .ctrl(.s), .enabled = app.dirty },
    .{ .name = "bold", .label = "Bold", .shortcut = .ctrl(.b), .checked = app.bold },
};
try zui.widgets.toolbar(f, @src(), area, &.{ .{ .action = &acts[0] }, .{ .action = &acts[1] }, .separator, .{ .action = &acts[2] } }, .{ .label = "Tools" });
for (try zui.action.dispatch(f, &acts)) |i| app.run(acts[i].name);
```

## Fields

| Field | What it does |
|---|---|
| `name` | What `dispatch` and `f.fire` know it by. |
| `label` | What surfaces show and screen readers read. |
| `shortcut` | A key and modifiers (`.ctrl(.s)`, `.{ .key = .s, .mods = .{ .ctrl = true, .shift = true } }`), shown as "Ctrl+Shift+S". |
| `enabled` | False: shown dimmed, never fired, its shortcut ignored. |
| `checked` | Null for a plain command; true or false for one that is on or off: a toggle button, a checked item. |
| `icon` | An icon name, where a surface shows one (the tray). |

## Where actions show

![A toolbar: New, Open, Save dimmed, a separator, and Bold pressed](/reference/actions-toolbar.png)

A **toolbar** is a row of actions; what doesn't fit goes into its "…" menu. Checkable actions are toggle buttons.

![An Edit button with its menu open: New Ctrl+N highlighted, Open Ctrl+O, Save Ctrl+S dimmed, a line, Bold Ctrl+B checked, Word wrap](/reference/actions-menu.png)

A **menu** item takes an action as `.action`: its label, shortcut and state come from it. So do the menu bar, context
menus, popup menus and the command palette's items.

![Ctrl and S as key caps; Ctrl, Shift and S, then "or", then F3](/reference/actions-shortcut-label.png)

A **shortcut label** shows shortcuts as key caps, for a shortcuts dialog or a row in preferences:
`try zui.widgets.shortcutLabel(f, rect, &.{acts[1].shortcut.?}, .{})`.

## Dispatch

`zui.action.dispatch(f, &acts)` runs once a frame, after the widgets are built, and gives the indexes of the actions
asked for, each once: shortcuts pressed, items chosen, the tray's menu, the desktop's activations, and any widget that
called `f.fire(name)`. A shortcut fires on its key going down with exactly its modifiers, never on repeats, and never
when the key went to a focused text field that uses it (typing, the field's own Ctrl keys); Ctrl+S in a field still
saves.

## How it combines

- The same array feeds every surface: change `enabled` once and the toolbar, menu and shortcut all follow.
- Screen readers hear the shortcut on each item (its node's `shortcut`).
- The shortcuts dialog (`zui.widgets.shortcutsDialog`) lists the app's actions by section.

## Limits

- One shortcut an action; no key sequences (Ctrl+K Ctrl+S).
- Shortcuts are matched by the key the layout puts there, so Ctrl+Z follows an AZERTY keyboard's Z.

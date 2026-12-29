---
title: "Tabs"
description: "zui's tab strips: tabs for pages of a view, tabBar for documents with close buttons, reordering, modified dots and icons."
group: "Widgets"
order: 5
---

# Tabs

A strip of tabs chooses which page shows. `tabs` is for the pages of one view; `tabBar` for documents, which close
and move.

```zig
_ = try zui.widgets.tabs(f, @src(), strip, &.{ "General", "Files", "Network" }, &app.page, .{ .label = "Pages" });
const r = try zui.widgets.tabBar(f, @src(), strip, names, &app.doc, .{ .closable = true, .reorder = true });
for (r.closed) |i| app.close(i);
```

In the builder: `ui.tabs(&.{ "General", "Files" }, .page).mount(.{ general, files })`, one page per label; only the
chosen one is built.

![Tabs General, Files and Network with General underlined; a tab bar of main.zig with its close button, build.zig with a modified dot, and README.md](/reference/widgets-tabs.png)

## Options

| Option | What it does |
|---|---|
| `label` | What the tabs choose between, for screen readers. |
| `panel` | The id of the panel the chosen tab shows (`beginPanel`'s): the tab controls it. |
| `closable` | A close button on the chosen and hovered tab; a middle click or Ctrl+W closes too (`Result.closed`). |
| `reorder` | Tabs dragged to new places, or moved with Ctrl+Shift+PageUp and PageDown (`Result.moved`). |
| `modified` | Per tab: a dot where the close button goes, until hovered; read "Modified". |
| `icons` | Per tab: an icon before its label. |
| `style`, `key` | As every widget's. |

Tabs wider than the strip scroll, with the wheel either way; the chosen tab glides into view. The arrows, Home and
End move between tabs.

## How it combines

A [view stack](/how-it-works/widgets) shows the chosen page, and `viewSwitcher` draws its titles as tabs. The dock
layouts use `tabBar` for each stack of panels.

A tab dragged out of its strip carries what tab it is, so the app's own drop target can take it: another strip, a
side of an editor area to split it, a panel. Give `zui.widgets.tab_drag_kind` to `f.dropTarget`, then read the drop with
`zui.widgets.tabDragOf`: its `strip` (`Result.strip`), its `tab` index and its `tag` (the tab's `tags` entry, `zui.widgets.no_tag`
without one).

```zig
if (f.dropTarget(area, &.{zui.widgets.tab_drag_kind})) |d| if (d.dropped) {
    if (zui.widgets.tabDragOf(d.payload)) |t| try app.moveTab(t.strip, t.tab, area);
};
```

## Limits

- No pinned tabs in `tabBar` itself (the dock layout has them).
- No vertical tab strip.

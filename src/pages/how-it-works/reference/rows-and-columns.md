---
title: "Rows and columns"
description: "zui's flex layout: a row or a column lines its children up, sizes them by fit, grow, fixed or percent, spaces them with gap and padding, places them with main and cross alignment, and can wrap."
group: "Concepts"
order: 1
---

# Rows and columns

A row puts its children side by side; a column puts them one above the other. Each child is sized along that line,
then placed. It is a subset of CSS's flexbox, solved by [`zui.layout`](/how-it-works/text-and-frames#layout), and
it's what [`zui.builder`](/guide/building-screens)'s `row()` and `column()` are.

```zig
ui.row().set(.gap, .sm).set(.main_align, .end).mount(.{
    ui.button("Cancel").on(.click, .cancel),
    ui.button("Save").set(.kind, .primary).on(.click, .save),
}),
```

The pictures on this page are boxes of 48 × 32 inside a container with an outline, drawn by zui itself
(`zig build docs-shots` in z-ui).

## Direction

![A row: A, B and C side by side; a column: A, B and C one above the other](/reference/flex-direction.png)

`ui.row()` or `ui.column()`. With `zui.layout` directly: `.dir = .row` (the default) or `.column`.

## Sizes

![Rows of boxes: two fixed at 48; two as wide as their text; a fixed one and one growing to fill the rest; two growing 1 to 2; one at 25 percent and one growing](/reference/flex-sizes.png)

Every node has a `width` and a `height` (`zui.layout.Size`):

| Size | What it is |
|---|---|
| `.fit` | Its content: its children and padding, or its text. The default. |
| `.grow` | Its fit size plus a share of what its parent has left along the line. |
| `.growBy(2)` | Two shares of it to a `.grow`'s one (CSS's `flex-grow`). |
| `.fixed(48)` | Exactly that many logical pixels. |
| `.percent(25)` | That percent of its parent's room less padding. |
| `.{ .kind = .grow, .min = 0, .max = 300 }` | Bounds for fit, grow and percent nodes. |

A node never shrinks below what its children need, unless its `min` says it may (CSS's `min-width: auto`). Across
the line, a growing child fills its parent.

## Alignment

![Three rows of A, B and C: at the start, centred, and at the end](/reference/flex-main-align.png)

`main_align` places the children along the line, in the room they don't fill: `.start`, `.center`, `.end`.

![Four rows of boxes of different heights: tops lined up, centres lined up, bottoms lined up, and a fit box stretched to the row's height](/reference/flex-cross-align.png)

`cross_align` places each child across the line: `.start`, `.center`, `.end`, or `.stretch`, where a child sized
`.fit` fills the line's height (a row) or width (a column), within its min and max. A fixed child keeps its size.

## Padding and gap

![A row of three boxes with no space, with 16 pixels of padding all round, and with 24 pixels between boxes](/reference/flex-padding-gap.png)

`padding` is room inside the container's edge; `gap` is room between children. In the builder both are a theme step
(`.xs`, `.sm`, `.md`, `.lg`, `.xl`, `.xxl`) or pixels (`.px(6)`); padding is `.all(.md)`, `.xy(.lg, .sm)` or per side
(`.{ .top = .px(4) }`). With `zui.layout` they are pixels: `.padding = .all(16)`, `.gap = 24`.

## Wrap

![Four boxes in a row 240 wide, and seven boxes that wrap onto a second line](/reference/flex-wrap.png)

`.wrap` (rows only) breaks the children into lines by their fit sizes. Each line is grown and aligned on its own, and
lines are a `gap` apart.

## With zui.layout

Widgets that draw their own inside (a panel, a dialog, a list row) lay it out with `zui.layout` directly:

```zig
var l: zui.layout.Layout = .init(f.arena);
const bar = try l.node(.none, .{ .width = .grow, .padding = .all(8), .gap = 8, .main_align = .end });
const cancel = try l.node(bar, .{ .width = .fixed(96), .height = .fixed(32) });
const save = try l.node(bar, .{ .width = .fixed(96), .height = .fixed(32) });
l.solve(area);
_ = try zui.widgets.button(f, @src(), l.rect(cancel), "Cancel", .{});
_ = try zui.widgets.button(f, @src(), l.rect(save), "Save", .{ .kind = .primary });
```

A node with text is sized by it: `.content = try zui.widgets.labelContent(f, "Name", .{})`, and wrapped text gets
its height at the width it was given.

## How it combines

- Rows and columns nest: a column of rows is a form, a row of columns a toolbar of groups.
- A [grid](/how-it-works/reference/grids) is a child like any other, and a grid's cell can hold a row.
- In a right-to-left frame (`Frame.direction`) a row runs from the right and `.start` is the right edge.
- `.set(.cut, true)` on a builder container leaves out children that pass its end.

## Limits

- No shrinking past content without a `min`, and no `flex-shrink` weights.
- No scrolling: a container clips nothing. Put what may overflow in a list or a `Scroll`.
- Only rows wrap; no `align-content`.

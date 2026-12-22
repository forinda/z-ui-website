---
title: "Grids"
description: "zui's grid layout: columns and rows of fit, fixed or fr tracks, children placed in cells row by row, spans across columns and rows, and each child aligned in its area."
group: "Concepts"
order: 2
---

# Grids

A grid lays children out in columns and rows, as CSS Grid does. A form is a grid: labels in a column as wide as the
longest, fields taking the rest.

```zig
ui.grid().set(.columns, &.{ .fit, .fr(1) }).set(.gap, .lg).set(.row_gap, .sm).mount(.{
    ui.label("Name"),  ui.textField("Name", .name),
    ui.label("Email"), ui.textField("Email", .email),
}),
```

## Tracks

![A grid of four columns: fixed at 80, fit to its text, one fraction and two fractions of the rest](/reference/grid-tracks.png)

`.columns` and `.rows` take a list of `zui.layout.Track`s:

| Track | What it is |
|---|---|
| `.fit` | As wide as its widest cell (tall as its tallest, for a row). |
| `.fixed(80)` | Exactly that. |
| `.fr(1)` | A share of what's left, against the other `fr` tracks. |
| `.{ .kind = .fit, .min = 60, .max = 200 }` | Bounds on any track. |

In the builder, rows not listed are added as children need them, sized `.fit`. `gap` is the room between columns, `row_gap` between
rows (the same as `gap` when not set). At most `zui.layout.max_tracks` a side.

## Placing and spanning

![A three-column grid: a cell spanning two columns, a cell spanning two rows, and single cells around them](/reference/grid-spans.png)

In the builder, children fill the cells row by row, in order, as CSS's auto-placement does, skipping cells a span
took. With `zui.layout` directly, each child names its cell (`.cell = .{ .column = 1, .row = 0 }`). A child
spans with `.column_span` and `.row_span`. Setting `.column`, `.row` or both puts it in a cell of its own choosing,
and the others go round it. Children are built, and take Tab, in the order of their cells.

## Aligning in a cell

![Four cells of 80 pixels high: a child stretched to fill its cell, one at the top left, one centred, one at the bottom right](/reference/grid-cell-align.png)

A child fills its area by default. `.cell_main_align` places it along the row (`start`, `center`, `end`,
`stretch`) and `.cell_cross_align` across it. They are named apart from a row's own `main_align`, which places that
row's children. With `zui.layout` directly they are `.cell = .{ .main_align = .center, .cross_align = .end }`.

## How it combines

- Cell text wraps at its column's width, or its span's: rows get their height once columns have their widths.
- A cell may hold a row or a column; a grid may sit in a row.
- In a right-to-left frame, columns run from the right.

## Limits

- No named areas, no `dense` packing, no auto-sized implicit columns.
- No `minmax()`, `repeat()` or `auto-fill`: list the tracks.

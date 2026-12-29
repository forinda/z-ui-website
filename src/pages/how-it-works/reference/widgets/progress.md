---
title: "Progress"
description: "zui's progress and status: a bar to a fraction or of unknown length, a ring, a spinner, and an info bar for a message above content."
group: "Widgets"
order: 4
---

# Progress

How far work has got, or that it is going on.

```zig
try zui.widgets.progress(f, rect, app.copied / app.total, .{ .label = "Copying" });
try zui.widgets.progress(f, rect, null, .{ .label = "Working" }); // length unknown
```

![A bar at 60 percent; an indeterminate bar's block; a ring at 60 percent and a spinner; an info bar reading "A newer version is ready." with a close button](/reference/widgets-progress.png)

| Widget | Shows |
|---|---|
| `progress(f, rect, ?f32, opts)` | A bar filled to a fraction from 0 to 1; null: a block going back and forth. |
| `progressRing(f, rect, f32, opts)` | A ring filled clockwise from the top. |
| `spinner(f, rect, opts)` | An arc turning; work of unknown length. |

Under reduced motion the indeterminate block stands still in the middle and the spinner is an hourglass, as above.
They ask for frames only while they are on screen.

## Options

| Option | What it does |
|---|---|
| `label` | What is in progress ("Copying"), for screen readers. |
| `value_text` | The value in words ("3.2 MB of 10 MB"), read in place of the percent. Not drawn. |
| `busy` | A region's node marked busy while the length is unknown (results loading). |

## Info bar

`infoBar(f, @src(), rect, "A newer version is ready.", &app.notice, .{ .severity = .info })` puts a message above
content. `severity` (`.info`, `.warning`, `.@"error"`, `.question`) picks its icon and colour; `actions` are
buttons (`zui.Action`s, fired and listed in `Result.pressed`); `closable` (on by default) gives a close button and
Escape. It slides in and out with `revealed`.

## Limits

- No stepped (segmented) bar, no label drawn in the bar: lay the amount out beside it.

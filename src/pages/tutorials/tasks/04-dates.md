---
title: "4. Due dates and times"
description: "The Tasks tutorial, step 4: a due date typed in words or picked from a calendar, a check across fields, and times shown as people say them."
group: "Tasks: an issue tracker"
order: 4
---

# 4. Due dates and times

Issues get a due date, and the cards say when each was last updated. Both use zui's
[time module](/guide/dates-and-times): calendar dates with no time zone for the due date, instants for the updates.

![Step 4: the drawer with a due date of 8 December 2026, refused with "Can't be before the issue was made."; the cards show "now" under the priority](/tutorials/tasks/04-dates.png)

## A date field

`dateField` reads what's typed in words ("tomorrow", "next fri", "12 dec") or ISO 8601, and opens a calendar on
Alt+Down. The form keeps the date as ISO 8601 text, so its rules and checks see a string:

<<< @/code/tutorials/tasks/steps/04-dates/src/main.zig#date-field

The `due` rule is `.date(null, null)`: when anything is there, it must be a real date. The widget takes what's
typed on Enter or when the focus leaves it, so Ctrl+S first clears the focus (`f.focus(.none)`), as clicking Save
would: a date typed and saved at once is taken, or refused.

## A check across fields

A due date can't come before the issue was made. That's not about one field, so it's a *check*: a function over the
whole form that names the field at fault:

<<< @/code/tutorials/tasks/steps/04-dates/src/main.zig#check

The day it's checked against is the local day: a new issue's is set when it's saved (a form opened before midnight
and saved after is made the next day), an edited one's from when it was made, in the same zone (`dayOf`).

## Times on the cards

Under the status pill a card shows "Due 18 Dec 2026", in red once it has passed; under the priority, a `timeLabel`
of when it was last updated: "now", "5 min ago", "yesterday", then the date. It changes only when its text would, and its tooltip gives the date and time in full. A card due later asks a frame at midnight (`f.redrawAt`), when it may turn late:

<<< @/code/tutorials/tasks/steps/04-dates/src/main.zig#cells

## Testing it

Tests set the clock: a headless window's wall clock is whatever the test says, so "today" is the same on every run.

<<< @/code/tutorials/tasks/steps/04-dates/src/main.zig#clock

<<< @/code/tutorials/tasks/steps/04-dates/src/main.zig#test-due

## The files

::: code-group
<<< @/code/tutorials/tasks/steps/04-dates/src/main.zig [main.zig]
<<< @/code/tutorials/tasks/steps/04-dates/src/store.zig [store.zig]
<<< @/code/tutorials/tasks/steps/04-dates/build.zig [build.zig]
<<< @/code/tutorials/tasks/steps/04-dates/build.zig.zon [build.zig.zon]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. For comparing only: copy the files above.

<<< @/code/tutorials/tasks/diffs/04-dates.diff

</details>

Next: [saving to a file](/tutorials/tasks/05-saving).

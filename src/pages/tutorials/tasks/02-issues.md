---
title: "2. Issues as cards"
description: "The Tasks tutorial, step 2: a store of issues, a card for each, and a title and status edited in a drawer beside them."
group: "Tasks: an issue tracker"
order: 2
---

# 2. Issues as cards

Now the app has something to track: issues, each with a number, a title and a status. Each is a card in a list,
and the one picked is edited in a drawer that slides in beside them.

![Step 2: two issues as cards, #2 Done and #1 To do with status pills, #1 edited in a drawer on the right with Delete, Save and a close button at its top](/tutorials/tasks/02-issues.png)

## The store

The issues live in `src/store.zig`, plain Zig with no zui in it: a list of `Issue`s, each one's text owned by the
store. `put` copies an issue in, replacing the one with its number:

<<< @/code/tutorials/tasks/steps/02-issues/src/store.zig#put

Keeping the data apart from the window pays off in step 5, when it's saved to a file, and in tests, which can check
it without drawing anything.

## The app's state

zui keeps widgets' state; the app keeps its own. Here, which issue is edited and what its fields hold:

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#state

## The cards

`beginList` gives back rows to fill; only the rows in view are built, so a long list costs no more than a short one.
Each row is drawn as a card: the number, the title in semibold, and the status as a pill (a tinted round box with a
dot of its color). Picking a row (a click, or the arrows and Enter) opens that issue:

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#list

## Editing

Opening an issue copies it into the app's fields; New Issue clears them:

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#edit

The drawer's width comes from `f.animateFrom`: 0 the frame it opens, sliding to 1 over zui's transition, at once
when the desktop asks for reduced motion. Its form is laid out at its full width and clipped to what has slid in.
Its actions sit in its header, clear of the window's bottom corner where toasts show.

Save copies the fields back into the store, closes the drawer and says so in a toast. It's disabled while the title
is empty:

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#save

## Testing it

The tests grow a small harness: a headless window, plus helpers to click, type and find nodes by role and label.

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#harness

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#test-save

## The files

::: code-group
<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig [main.zig]
<<< @/code/tutorials/tasks/steps/02-issues/src/store.zig [store.zig]
<<< @/code/tutorials/tasks/steps/02-issues/build.zig [build.zig]
<<< @/code/tutorials/tasks/steps/02-issues/build.zig.zon [build.zig.zon]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. For comparing only: copy the files above.

<<< @/code/tutorials/tasks/diffs/02-issues.diff

</details>

Next: [a form that checks what's typed](/tutorials/tasks/03-validation).

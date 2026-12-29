---
title: "2. Issues as cards"
description: "The Tasks tutorial, step 2: issues as cards, a title and status edited in a drawer beside them, and every change undone with zui.History."
group: "Tasks: an issue tracker"
order: 2
---

# 2. Issues as cards

Now the app has something to track: issues, each with a number, a title and a status. Each is a card in a list,
and the one picked is edited in a drawer that slides in beside them. Every save and delete can be undone.

![Step 2: issues as cards with status pills, ZUI-1 edited in a drawer on the right with Delete, Save and a close button at its top](/tutorials/tasks/02-issues.png)

## The data

An issue is a plain struct; its text is owned by the app, so it's copied in and freed out (`dupeIssue`,
`freeIssue`). For now the issues live in memory, with the next number to give:

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#data

Keeping them a plain struct pays off in step 5, when the same struct goes to a file as it is.

## The cards

`beginList` gives back rows to fill; only the rows in view are built, so a long list costs no more than a short one.
Each row is drawn as a card: the key and number, the title in semibold, and the status as a pill (a tinted round box
with a dot of its color). Picking a row (a click, or the arrows and Enter) opens that issue:

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#list

The cards' look isn't in the code: the list names a style, `f.style("issue")`, which comes from `src/styles.zon`, a
[styles file](/guide/styles-as-data) loaded at start into `ui.styles`. Its rows get rounded corners and a soft shadow
on hover. A Debug run follows the file on disk (`zui.LiveStyles`): edit it while the app runs and the window follows.

## Editing

Opening an issue copies it into the drawer's own `Draft`; New Issue clears it:

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#edit

The drawer's width comes from `f.animateFrom`: 0 the frame it opens, sliding to 1 over zui's transition, at once
when the desktop asks for reduced motion. Its form is laid out at its full width and clipped to what has slid in.
Its actions sit in its header, clear of the window's bottom corner where toasts show.

## Undoable changes

A save or a delete is a `Change`: the issue before and after (none for a new or deleted one), and the next number
with it. It knows how to `apply` itself and `revert` itself; `zui.History` keeps the steps:

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#change

`setIssue` puts one issue's copy in place or takes it out, all or nothing, as `History` asks: when it fails (no
memory), nothing changed. `record` does a change as a step; `edit` undoes or redoes one, from the delete toast's Undo
or Ctrl+Z and Ctrl+Shift+Z (`history.actions(f)` gives those actions, enabled when there's something to undo):

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#history

Save waits for a title, trims it, and records the change; Delete records the other way and offers Undo in a toast:

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#save

## Testing it

The tests grow a small harness: a headless window, plus helpers to click, type and find nodes by role and label.

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#harness

<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig#test-undo

## The files

::: code-group
<<< @/code/tutorials/tasks/steps/02-issues/src/main.zig [main.zig]
<<< @/code/tutorials/tasks/steps/02-issues/src/styles.zon [styles.zon]
<<< @/code/tutorials/tasks/steps/02-issues/build.zig [build.zig]
<<< @/code/tutorials/tasks/steps/02-issues/build.zig.zon [build.zig.zon]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. For comparing only: copy the files above.

<<< @/code/tutorials/tasks/diffs/02-issues.diff

</details>

Next: [a form that checks what's typed](/guide/tutorials/tasks/03-validation).

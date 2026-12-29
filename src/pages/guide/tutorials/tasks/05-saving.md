---
title: "5. Saving to a file"
description: "The Tasks tutorial, step 5: issues kept as JSON by zui.Persisted, saved a moment after a change and never half written, and a damaged file kept aside."
group: "Tasks: an issue tracker"
order: 5
---

# 5. Saving to a file

Issues now outlive the app: they're kept as JSON in its data folder, `~/.local/share/org.zui.Tasks/issues.json`
(`zui.paths` follows the XDG Base Directory spec), by [`zui.Persisted`](/guide/app-state#persisted).

![Step 5: a warning bar across the top of the window saying the issues file couldn't be read and was kept as issues.json.broken](/tutorials/tasks/05-saving.png)

## The file

The struct the issues already lived in becomes a file's: `zui.Persisted(Saved, .{})` reads it at start and writes it
back, `{"version": 1, "value": {...}}`, the version there for the day its shape changes (an older file is then read
as its old shape and upgraded):

<<< @/code/tutorials/tasks/steps/05-saving/src/main.zig#issues-file

`load` reads the file at startup, before it returns, and checks it: past its size (16 MiB here), not JSON, the wrong shape, nested
too deep. One that doesn't read isn't overwritten: it's renamed aside, to `issues.json.broken` (or `.broken-2` and
on, never over an earlier one), and the app starts with none. One from a newer Tasks, or one that can't be renamed
aside, stays where it is, read-only: the app starts with none and says nothing will be saved over it. Two issues of one number (a file edited by hand) can't
be told apart, so the later ones get new numbers:

<<< @/code/tutorials/tasks/steps/05-saving/src/main.zig#init

## Saving

A change says so (`changed`); the save comes a second after the first change since the last, so a burst of edits is
one write. `attach` lets the frame loop make it on time, writing the file off the frame's thread: a new file, synced,
renamed over the old one, so a crash or a full disk leaves the old file or the new one, never half of each.

<<< @/code/tutorials/tasks/steps/05-saving/src/main.zig#persist

Undo and redo go through the same `setIssue`, so they're saved too.

## Saying what went wrong

Problems with the file show in an info bar at the top of the window: a warning the user can close, never a crash.
A save that fails keeps the issues and tries again at the next change; the warning goes once one works.

<<< @/code/tutorials/tasks/steps/05-saving/src/main.zig#bar

Two copies of the app would each save over the other's issues, so `main` asks `ui.singleInstance` first: a second
launch hands off to the one running and exits.

## Testing it

The tests use a folder of their own, so they never touch your issues:

<<< @/code/tutorials/tasks/steps/05-saving/src/main.zig#test-damaged

## The files

::: code-group
<<< @/code/tutorials/tasks/steps/05-saving/src/main.zig [main.zig]
<<< @/code/tutorials/tasks/steps/05-saving/src/styles.zon [styles.zon]
<<< @/code/tutorials/tasks/steps/05-saving/build.zig [build.zig]
<<< @/code/tutorials/tasks/steps/05-saving/build.zig.zon [build.zig.zon]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. For comparing only: copy the files above.

<<< @/code/tutorials/tasks/diffs/05-saving.diff

</details>

Next: [a profile](/guide/tutorials/tasks/06-profile).

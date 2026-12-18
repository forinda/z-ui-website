---
title: "5. Saving to a file"
description: "The Tasks tutorial, step 5: issues kept as JSON in the app's data folder, written so a crash never leaves half a file, and a damaged file kept aside."
group: "Tasks: an issue tracker"
order: 5
---

# 5. Saving to a file

Issues now outlive the app: they're kept as JSON in its data folder, `~/.local/share/org.zui.Tasks/issues.json`
(`zui.paths` follows the XDG Base Directory spec).

![Step 5: a warning bar across the top of the window saying the issues file couldn't be read and was kept as issues.json.broken](/tutorials/tasks/05-saving.png)

## Writing it safely

A save writes a new file, syncs it to disk, then renames it over the old one and syncs the folder, so the new name
lasts too. A rename is atomic, so a crash or a full disk leaves the old file or the new one, never half of each.
A file bigger than `load` reads back is refused before anything is written:

<<< @/code/tutorials/tasks/steps/05-saving/src/store.zig#save

## Reading it

`load` reads the file back with `std.json`. No file yet is an empty store; two issues of one number are refused,
as their rows couldn't be told apart:

<<< @/code/tutorials/tasks/steps/05-saving/src/store.zig#load

A file that doesn't read (edited by hand, cut short) isn't overwritten by the next save: it's renamed aside first,
to `issues.json.broken`, or `.broken-2` and on when that's taken, never over an earlier one. If it can't be moved,
the app never saves over it:

<<< @/code/tutorials/tasks/steps/05-saving/src/store.zig#keep-aside

<<< @/code/tutorials/tasks/steps/05-saving/src/main.zig#init

## Saying what went wrong

Problems with the files show in an info bar at the top of the window: a warning the user can close, never a crash.

<<< @/code/tutorials/tasks/steps/05-saving/src/main.zig#bar

Each change is saved as it's made. A save the disk doesn't take is undone in memory, so the store matches the
file. The form stays open to try again, and the warning goes once a save works:

<<< @/code/tutorials/tasks/steps/05-saving/src/main.zig#persist

Two copies of the app would each save over the other's issues, so `main` asks `ui.singleInstance` first: a second
launch hands off to the one running and exits.

## Testing it

The tests use a folder of their own, so they never touch your issues:

<<< @/code/tutorials/tasks/steps/05-saving/src/main.zig#test-damaged

## The files

::: code-group
<<< @/code/tutorials/tasks/steps/05-saving/src/main.zig [main.zig]
<<< @/code/tutorials/tasks/steps/05-saving/src/store.zig [store.zig]
<<< @/code/tutorials/tasks/steps/05-saving/build.zig [build.zig]
<<< @/code/tutorials/tasks/steps/05-saving/build.zig.zon [build.zig.zon]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. For comparing only: copy the files above.

<<< @/code/tutorials/tasks/diffs/05-saving.diff

</details>

Next: [a profile](/tutorials/tasks/06-profile).

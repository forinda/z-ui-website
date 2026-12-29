---
title: "6. A profile"
description: "The Tasks tutorial, step 6: the first run asks who you are, checks it with built-in and custom rules, and keeps it in preferences.json, a zui.Persisted file."
group: "Tasks: an issue tracker"
order: 6
---

# 6. A profile

The tracker is for one person, and the first run asks who: a name, an email, and a key that numbers the issues
(ZUI-1, ZUI-2...). It's a splash, centred in the window: the app's mark, a welcome, and the form on a card. What it
gets is kept in a second `zui.Persisted` file, `preferences.json` in the config folder, and shown at the foot of the
sidebar from then on.

![Step 6: the first-run splash, the app's mark over "Welcome to Tasks" and the profile form on a card; Email refused as required and the key "zui" refused, "Use 2 to 5 capital letters, like ZUI."](/tutorials/tasks/06-profile.png)

## Its file

The same way as the issues, with a struct of its own; step 8 adds the appearance to it:

<<< @/code/tutorials/tasks/steps/06-profile/src/main.zig#prefs

## Its form

Another `zui.Form`, with a custom rule: the key must be 2 to 5 capital letters. A custom rule is a function and the
message to show when it says no:

<<< @/code/tutorials/tasks/steps/06-profile/src/main.zig#profile

The email uses the built-in `.email` rule, the same as an HTML form's `type=email`. The splash is builder nodes,
the form's fields `formField`s bound to the form by path; the card is the styles file's `card`:

<<< @/code/tutorials/tasks/steps/06-profile/src/main.zig#fields

## Keeping it

Get Started submits the form; when it passes, its values are copied into the file's and the file is told it changed:

<<< @/code/tutorials/tasks/steps/06-profile/src/main.zig#save-profile

## Testing it

<<< @/code/tutorials/tasks/steps/06-profile/src/main.zig#test-first-run

## The files

::: code-group
<<< @/code/tutorials/tasks/steps/06-profile/src/main.zig [main.zig]
<<< @/code/tutorials/tasks/steps/06-profile/src/styles.zon [styles.zon]
<<< @/code/tutorials/tasks/steps/06-profile/build.zig [build.zig]
<<< @/code/tutorials/tasks/steps/06-profile/build.zig.zon [build.zig.zon]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. For comparing only: copy the files above.

<<< @/code/tutorials/tasks/diffs/06-profile.diff

</details>

Next: [search, filter, sort](/guide/tutorials/tasks/07-finding).

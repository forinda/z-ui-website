---
title: "8. Preferences"
description: "The Tasks tutorial, step 8: a preferences dialog for the style, high contrast and reduced motion, kept with the profile and the window's size."
group: "Tasks: an issue tracker"
order: 8
---

# 8. Preferences

The last step: Ctrl+, (or Preferences in the sidebar) opens Preferences, where the style (the desktop's, light or dark), high contrast and reduced
motion are chosen, and the profile edited. They're kept in the preferences file; the window's size in a
[`zui.Settings`](/guide/settings) file beside it.

![Step 8: the Preferences dialog in the light style, its Appearance page with Style set to Light and switches for high contrast and reduced motion](/tutorials/tasks/08-preferences.png)

## The file grows

The appearance joins the profile in the preferences' struct. Each new field has a default, so a file step 6 wrote
reads as it is:

<<< @/code/tutorials/tasks/steps/08-preferences/src/main.zig#prefs

## The dialog

`preferencesDialog` is libadwaita's preferences window: pages in a sidebar, a search over every row, and rows of
switches and combos in groups:

<<< @/code/tutorials/tasks/steps/08-preferences/src/main.zig#preferences

## Applying them

The style sets `ui.theme`, following the desktop's dark or light scheme and accent when it's "Follow the desktop".
High contrast and reduced motion left unset follow the desktop's own settings:

<<< @/code/tutorials/tasks/steps/08-preferences/src/main.zig#appearance

## The window's size

`zui.WindowState` keeps the size the window comes back to and whether it was maximized:

<<< @/code/tutorials/tasks/steps/08-preferences/src/main.zig#main

## Testing it

<<< @/code/tutorials/tasks/steps/08-preferences/src/main.zig#test-style

## The files

::: code-group
<<< @/code/tutorials/tasks/steps/08-preferences/src/main.zig [main.zig]
<<< @/code/tutorials/tasks/steps/08-preferences/src/styles.zon [styles.zon]
<<< @/code/tutorials/tasks/steps/08-preferences/build.zig [build.zig]
<<< @/code/tutorials/tasks/steps/08-preferences/build.zig.zon [build.zig.zon]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. For comparing only: copy the files above.

<<< @/code/tutorials/tasks/diffs/08-preferences.diff

</details>

That's the whole app, zui's `tasks` example. From here: the [Forms](/guide/forms) and
[Validation](/guide/validation) guides, [Dates and times](/guide/dates-and-times), [Testing](/guide/testing), and the
[widgets](/guide/examples) the other examples show.

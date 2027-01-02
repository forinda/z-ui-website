---
title: "Examples"
description: "Small apps on zui, each one file in the examples folder: hello, a to-do list, a form on a layout grid, a sign-up in steps, an issue tracker, a look made of styles, a focus timer with sound, and a tour of every widget. What each shows and how to run it."
group: "Start"
order: 5
---

# Examples

Each example is one file in [`examples/`](https://github.com/forinda/z-ui/tree/main/examples), run with
`zig build <name>` (Linux, Wayland or X11). Each comes with a test that drives it headless, clicking and typing, so
they keep working as zui changes. The pictures here are drawn the same way: `zig build docs-shots` in z-ui drives each
example through its accessibility tree to the state shown and checks it with zui's accessibility audit.

## hello

```sh
zig build hello
```

![The hello example: "Hello from zui." in bold over a "Click me" button](/examples/hello.png)

A label and a button counting clicks, one under the other: the app from [Getting started](/guide/getting-started),
explained there line by line.

## todo

```sh
zig build todo
```

![The todo example: a text field with an Add button, two items with checkboxes, one checked, and "1 of 2 done" in the status bar](/examples/todo.png)

A to-do list: type into the field and press Enter or **Add**, check items off, and the status bar counts what's done.
It shows:

- the app owning its data (the list, the text being typed), which widgets read and change each frame;
- a [layout](/how-it-works/text-and-frames#laying-out-an-app): a padded column over the status bar, the field growing
  beside a fixed button, the list cut where it runs out of room;
- a text field with a placeholder, Enter to submit;
- one checkbox per item, told apart by a key;
- painting the window's background (zui draws only what you build).

## form

```sh
zig build form
```

![The form example after Send with nothing typed: a box at the top reading "3 problems to fix" with three links, "Email: This is required.", "Password: This is required." and "Confirm password: This is required."; Name, Email, Password, Confirm password, Username and Country labels in a column beside their fields, the three required ones edged in red with "This is required." under them and Email focused; an "Add a link" button, a "Send me news" checkbox, and Clear and Send buttons at the bottom right](/examples/form.png)

A form whose screen is a [builder](/guide/building-screens) grid: a column of labels as wide as the longest, a column
of fields taking the rest, and a row of buttons spanning both. Widen the window and the fields stretch while the
labels keep their width. It shows:

- a builder grid with a `fit` column and an `fr(1)` column;
- a cell spanning two columns, holding a row of buttons aligned to its end;
- labels in a column of their own (`formLabel`), each field drawn `.beside` its label;
- a [form](/guide/forms) (`zui.Form`) over one struct: rules per path (a required email, a password of 8 characters or
  more, every link's address), a check across fields (the confirmation matches the password), link rows added and
  removed, each keyed by its own id;
- errors shown once a field is left or the form sent, the error summary at the top, and Send focusing the first field
  to fix.
- a [combobox](/how-it-works/widgets#comboboxes) for Country: typing filters the countries, Down and Enter or a
  click pick one, and text naming no country goes when the field is left.


## signup

```sh
zig build signup
```

![The signup example on its Billing step after Create account: a row of steps at the top, Account and Plan done with checks, Billing marked with a red alert icon and underlined; a "Card number" field below, required and empty, marked "This is required." in red; "Email: ada@example.org" and "Plan: Paid" listed under it; Back and Create account buttons at the bottom right](/examples/signup.png)

A sign-up in three steps: Account (email, password), Plan (free or paid) and Billing (a card), shown only for the paid
plan. It shows:

- [forms in steps](/guide/forms#forms-in-steps): each step's paths, Billing skipped by a function of the values;
- Next checking only the step shown, Enter meaning Next, Back never checking;
- the step indicator at the top, a step already passed clicked to go back;
- the last step shown listing what will be sent, and Create account going to the step to fix, an empty card not
  counted on the free plan;
- a builder column, the buttons pushed to the bottom by a growing spacer, and `update(app, f, msg)` calling the
  form's `next` and `submit` with the frame.
## tasks

```sh
zig build tasks
```

![The tasks example: a sidebar with the app's mark, Issues and Preferences, and Ada Lovelace at its foot; three issues under All, Open and Done tabs, ZUI-3 "Polish the issue cards" selected with an In progress pill, High priority and a due date; its form in a card on the right with Delete, Save and close at the top, then Title, Description, Status, Priority and Due](/examples/tasks.png)

An issue tracker for one person: a first-run splash asking who you are, a sidebar beside the issues (status pills,
priority, due dates, when each was updated), filtered by tabs, searched and sorted, an issue's form in a drawer
sliding in beside them with rules and a check across fields, due dates typed in words, and preferences for the style.
The [Tasks tutorial](/guide/tutorials/tasks/01-window) builds it step by step. It shows:

- [saved app state](/guide/app-state#persisted): the issues and the preferences each a `zui.Persisted` JSON file,
  saved a second after a change off the frame's thread, a file that doesn't read kept aside and said in an info bar,
  the app's first file format read and upgraded;
- [undo and redo](/guide/app-state#undo-and-redo): every save, edit and delete a `zui.History` step, undone by the
  delete toast's Undo or Ctrl+Z, redone by Ctrl+Shift+Z;
- [State and Derived](/guide/app-state#state-and-derived): the filter, the search and the sort as `zui.State`s, the
  rows shown and the counts `zui.Derived`s worked out again only when one moves;
- [styles as data](/guide/styles-as-data): the cards and the drawer's look in `tasks_styles.zon`, followed live in a
  Debug build;
- [forms](/guide/forms) with rules, a check across fields and dates typed in words; a toast's action; one instance a
  session; the window's size kept.

## showcase

```sh
zig build showcase
```

![The showcase example: a Showcase title over two cards, Ocean and Forest, with gradient backgrounds and shadows, each holding a gradient button; a tilted button, a dimmed Unavailable button and a Day, Week, Month segmented control with Week chosen; a frosted panel over a pink-to-blue radial gradient, its wrapped text spaced out](/examples/showcase.png)

A screen of zui's own widgets whose whole look comes from a file, `showcase_styles.zon`, built into the binary and
loaded at run time. Hover a card and it lifts; press a button and it shrinks a little; Tab to one and its ring
shows. A Debug build also follows the file on disk: run it from the repository's root and edit the file while it
runs, the window follows. Other builds keep the styles they were built with until they're built again. It shows:

- [styles as data](/guide/styles-as-data): `zui.Styles.load` into `ui.styles`, `zui.LiveStyles` following the file,
  widgets naming their look with `.style_name` in a screen file (`showcase.zon`), nothing of the look in code;
- [paints and shadows](/how-it-works/reference/styling#paints-borders-shadows-and-the-ring): linear and radial gradients,
  translucent tints over the dark theme the file brings (a frosted panel's text has to read over whatever the glass
  shows, so its text and tint belong to one scheme);
- [looks per state](/how-it-works/reference/styling#looks-per-state): hover, pressed and focus looks, a disabled button's
  opacity, a segmented control's chosen segment;
- [cards](/how-it-works/reference/styling#cards), a [tilted button](/how-it-works/reference/styling#transforms) still clicked where it's drawn,
  and [frosted glass](/how-it-works/reference/styling#frosted-glass) whose text has a [line height](/how-it-works/reference/styling#line-height)
  of 1.6.

## gallery

```sh
zig build gallery
```

![The gallery example: a profile card with a wide cover picture, a round avatar in a violet-to-pink ring over its bottom-left corner, the name Ada Lovelace, a Follow button and three stats of one width; a Gallery, Listen, Watch segmented control; six picture tiles in three columns, each with its caption under it](/examples/gallery.png)

A profile card and a media gallery, built with the builder and no drawing code, whose whole look is
`gallery_styles.zon` ([#1157](https://github.com/forinda/z-ui/issues/1157)). Its pictures, a sound and a video come
from web addresses, and its sound plays through `zui.Audio` (none without a sound server: the Listen player says
"no sound output", the video plays silent); its tests point them at files (the picture above is a test's, one photo in every tile). It
reads in dark, light and high contrast. It shows:

- media by URL: `picture(.{ .src = "https://..." })` and `mediaPlayer` for the sound and video
  ([From a path or a web address](/guide/images-files-and-assets#from-a-path-or-a-web-address));
- [styles as data](/guide/styles-as-data) past the showcase: OKLCH tokens, styles composed by name
  (`"card raised"`), a default button radius for every button, a card's layered tint, a conic ring;
- [layout](/guide/building-screens#flex): the avatar as an `.overlay` over the cover, the cover's `.aspect`, stats
  in `.equal` columns, a header that stacks below 420 px (`.switch_below`), card and tiles `.clip`ping what's inside,
  a round avatar by its `.radius`;
- a caption that lights up while the pointer is anywhere on its tile, or the keyboard's focus is in it (`.group`).

## focus

```sh
zig build focus
```

A focus timer with sound: a Pomodoro (25 minutes of focus, then a 5-minute break, round again) or a yoga session (six
poses, a minute each, then it ends). Soft rain loops while it runs, pauses and stops with it, and a chime marks the
end of each part. It shows:

- `zui.Audio` playing sounds through the desktop's sound server ([Sound](/guide/sound)): a looping voice paused,
  resumed and stopped, its volume set from a slider, and a one-shot chime;
- WAV files built into the binary with `assetSet` (`examples/sounds/`, made by a script in `tools/sounds/`);
- what happens with no sound server: the session still runs, and the Sound switch and Volume slider are disabled,
  with a caption saying why;
- a test that plays the sessions headless and checks the mix itself, through the manual backend.

## widgets

```sh
zig build widgets
```

![The widgets example: a File and View menu bar over a Controls sidebar of a toolbar, buttons, a checkbox, a switch, radios, a segmented control, toggle buttons, an Inbox button, a slider and an Ink color button, beside tabs over the Preview panel with its document tabs, Insert and Working buttons and a spinner, and a status bar](/examples/widgets.png)

Every widget in one window: a menu bar (**File › About…** opens the about dialog, its credits and licenses on pages, **View** toggles the theme and wrapping), a
sidebar of controls in a tone of its own (a style on its panel) (buttons, one with a tooltip, a red **Clear** button
(a destructive one, by a style) disabled until there are presses to clear, a checkbox, a switch, radios, a slider driving a
progress bar) beside tabs over a panel, a strip of document tabs that scroll, close (their x, a middle click,
Ctrl+W) and move (drag them, or Ctrl+Shift+Page Up/Down), an **Insert…** button opening a popup menu, a **Working** button showing a
spinner and a bar of unknown length beside a ring that follows the volume, a right-click menu in the panel, and a
status bar. The
**Files** tab holds a small file tree to open and close with clicks or the arrow keys, the **Notes** tab a text
area (Ctrl+Z undoes), and the **Settings** tab preference rows: a switch row, a combo row, an expander row opening on a row of its own, and a row opening the about dialog, and the **Code** tab a read-only text area with
[styled spans](/how-it-works/widgets#styled-spans-in-text-areas): syntax colours, a search hit and a wavy underline, beside a gutter whose chevrons [fold](/how-it-works/widgets#folding) its functions (the second starts folded). Drag
the divider to resize the sidebar, press Tab to walk the focus, and turn on **Light theme** to switch theme.

It shows:

- a [builder](/guide/building-screens) screen: a menu bar, a split, the Controls panel's widgets as nodes, actions
  heard as messages; the views (text areas, find bar, gutter) in a `custom` node on widget functions;
- choosing the theme per frame;
- wrapped text and its size;
- a popup that closes on Escape or a click outside;
- a tree built on the virtualized list.

## Limits

- The examples run on Linux with Wayland, as zui does today; Windows and macOS come in zui v1.0.
- Every example's screen is built with the builder. Pieces that stay on widget functions sit in `custom` nodes:
  tasks' sidebar, issue cards and drawer form, and widgets' views and its Preferences dialog, whose sub-page the
  builder's preferences dialog doesn't build.
- The todo list doesn't scroll: what doesn't fit is cut.
- The showcase reads its styles file by a path from the repository's root: run it from there to follow it live.

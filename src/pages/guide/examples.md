---
title: "Examples"
description: "Small apps on zui, each one file in the examples folder: hello, a to-do list, a form on a layout grid, a sign-up in steps, an issue tracker, and a tour of every widget. What each shows and how to run it."
group: "Start"
order: 3
---

# Examples

Each example is one file in [`examples/`](https://github.com/forinda/z-ui/tree/main/examples), run with
`zig build <name>` (Linux, Wayland). Each comes with a test that drives it headless, clicking and typing, so they keep
working as zui changes.

## hello

```sh
zig build hello
```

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

![The form example after Send: a box at the top reading "2 problems to fix" with two links, "Confirm password: Doesn't match the password." and "Link 2: This is required."; Name, Email, Password, Confirm password and Country labels in a column beside their fields (Country a combobox showing Kenya), two Link rows with Remove buttons, the second empty and marked "This is required." in red, an "Add a link" button, a "Send me news" checkbox, and Clear and Send buttons at the bottom right](/examples/form.png)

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

An issue tracker for one person: a first-run splash asking who you are, a sidebar beside the issues as cards
(status pills, priority, due dates, when each was updated), filtered by tabs, searched and sorted, an issue's form in
a drawer sliding in beside them with rules and a check across fields, due dates typed in words, issues saved as JSON,
and preferences for the style. The [Tasks tutorial](/tutorials/tasks/01-window) builds it step by step.

![The tasks example: a sidebar with the app's mark, Issues and Preferences, and Ada Lovelace at its foot; three issue cards under All, Open and Done tabs, ZUI-3 "Polish the issue cards" selected with an In progress pill, High priority and a due date; its form in a drawer on the right with Delete, Save and close at the top, then Title, Description, Status, Priority and Due](/examples/tasks.png)

## widgets

```sh
zig build widgets
```

![The widgets example: a menu bar with the View menu open over a Controls sidebar of buttons, a checkbox, a switch, radios and a slider, beside tabs and a panel](/examples/widgets.png)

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

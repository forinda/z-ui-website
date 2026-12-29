---
title: "3. A form that checks what's typed"
description: "The Tasks tutorial, step 3: the issue's fields as a zui.Form, with rules per field, errors shown where they belong, and the first one to fix focused."
group: "Tasks: an issue tracker"
order: 3
---

# 3. A form that checks what's typed

An issue needs a real title: at least 3 characters, at most 120. Rather than check that by hand, the fields become a
[`zui.Form`](/guide/forms): a form over a plain struct, with rules per field.

![Step 3: the drawer's form with a title "ab", refused with "At least 3 characters." under it; a Description box and Status and Priority dropdowns below](/tutorials/tasks/03-validation.png)

## The form's values and rules

The form's values are a struct, `Draft`; its rules are a table naming each field by its path. A description, up to
10,000 characters (room for notes, steps and links), and a priority come along. The cards show the description's
first line and the priority:

<<< @/code/tutorials/tasks/steps/03-validation/src/main.zig#draft

Rules are plain values (`.required`, `.minLen(3)`, `.maxLen(120)`), so they could as well come from a configuration
file. Their messages are written for people ("At least 3 characters.") and can be replaced per rule with `.say`.

## A field

`form.field` and `form.endField` go around any control: the label above it, an asterisk when it's required, the
message under it, and the control named and described by them for screen readers:

<<< @/code/tutorials/tasks/steps/03-validation/src/main.zig#title-field

An error shows once the field is left or the form sent, not while the first letters are typed.

The fields sit in a view under the drawer's header, where the actions stay. In a short window they scroll (the
wheel, the scrollbar), and a field the focus comes to is scrolled into view.

## Submitting

The title is trimmed first, so the rules check what will be stored: " ab " is too short. `submit` then runs every
rule. When one fails, the first field to fix takes the focus and the save stops; when all pass, the issue is saved,
`finish` ends the submit, and the drawer closes:

<<< @/code/tutorials/tasks/steps/03-validation/src/main.zig#submit

## Testing it

<<< @/code/tutorials/tasks/steps/03-validation/src/main.zig#test-rules

## The files

::: code-group
<<< @/code/tutorials/tasks/steps/03-validation/src/main.zig [main.zig]
<<< @/code/tutorials/tasks/steps/03-validation/src/styles.zon [styles.zon]
<<< @/code/tutorials/tasks/steps/03-validation/build.zig [build.zig]
<<< @/code/tutorials/tasks/steps/03-validation/build.zig.zon [build.zig.zon]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. For comparing only: copy the files above.

<<< @/code/tutorials/tasks/diffs/03-validation.diff

</details>

Next: [due dates and times](/guide/tutorials/tasks/04-dates).

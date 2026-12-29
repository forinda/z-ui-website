---
title: "7. Search, filter, sort"
description: "The Tasks tutorial, step 7: a search field, tabs filtering by status and a sort, the rows worked out again only when one of them changes (zui.State, zui.Derived)."
group: "Tasks: an issue tracker"
order: 7
---

# 7. Search, filter, sort

With more than a handful of issues, you need to find one. The header gains a search field; under it, tabs filter
by status (All, Open, Done), their underline sliding to the one chosen, and a dropdown sorts: newest first, by
title, priority, due date or last update.

![Step 7: the Open tab chosen, only ZUI-1 shown; a search field beside New Issue and "Sort by Newest first" at the right of the tabs](/tutorials/tasks/07-finding.png)

## Values that say when they change

The rows shown depend on the issues, the filter, the search and the sort. Each of these is a
[`zui.State`](/guide/app-state#state-and-derived): a value with a version that moves at each `set`. The issues
are a `revision` moved by every change (`setIssue`); the search is a counter moved when the field says its text
changed. The rows and the counts are `zui.Derived`s over them:

<<< @/code/tutorials/tasks/steps/07-finding/src/main.zig#state

The filter tabs read and set theirs:

<<< @/code/tutorials/tasks/steps/07-finding/src/main.zig#filter-tabs

## What's shown

A `Derived` works its value out again only when one of the states it read moved since; otherwise it gives back the
last one. Here, indexes into the issues, filtered, searched and sorted:

<<< @/code/tutorials/tasks/steps/07-finding/src/main.zig#visible

`searchField` waits for a pause in typing before it says the text changed; Escape clears it. Room for every row is
made before the computation, so it can't fail halfway.

## Testing it

<<< @/code/tutorials/tasks/steps/07-finding/src/main.zig#test-finding

## The files

::: code-group
<<< @/code/tutorials/tasks/steps/07-finding/src/main.zig [main.zig]
<<< @/code/tutorials/tasks/steps/07-finding/src/styles.zon [styles.zon]
<<< @/code/tutorials/tasks/steps/07-finding/build.zig [build.zig]
<<< @/code/tutorials/tasks/steps/07-finding/build.zig.zon [build.zig.zon]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. For comparing only: copy the files above.

<<< @/code/tutorials/tasks/diffs/07-finding.diff

</details>

Next: [preferences](/guide/tutorials/tasks/08-preferences).

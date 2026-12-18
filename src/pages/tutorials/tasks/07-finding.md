---
title: "7. Search, filter, sort"
description: "The Tasks tutorial, step 7: a search field, tabs filtering by status and a sort, all over the same store."
group: "Tasks: an issue tracker"
order: 7
---

# 7. Search, filter, sort

With more than a handful of issues, you need to find one. The header gains a search field; under it, tabs filter
by status (All, Open, Done), their underline sliding to the one chosen, and a dropdown sorts: newest first, by
title, priority, due date or last update.

![Step 7: the Open tab chosen, only ZUI-1 shown; a search field beside New Issue and "Sort by Newest first" at the right of the tabs](/tutorials/tasks/07-finding.png)

## The header

<<< @/code/tutorials/tasks/steps/07-finding/src/main.zig#header

`searchField` waits for a pause in typing before it says the text changed; Escape clears it.

## What's shown

The list shows indexes into the store, worked out each frame from the search, the filter and the sort:

<<< @/code/tutorials/tasks/steps/07-finding/src/main.zig#visible

Each frame works this out again. That's fine for a few thousand issues; a bigger app would keep the result until the
store or the query changed.

## Testing it

<<< @/code/tutorials/tasks/steps/07-finding/src/main.zig#test-finding

## The files

::: code-group
<<< @/code/tutorials/tasks/steps/07-finding/src/main.zig [main.zig]
<<< @/code/tutorials/tasks/steps/07-finding/src/store.zig [store.zig]
<<< @/code/tutorials/tasks/steps/07-finding/build.zig [build.zig]
<<< @/code/tutorials/tasks/steps/07-finding/build.zig.zon [build.zig.zon]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. For comparing only: copy the files above.

<<< @/code/tutorials/tasks/diffs/07-finding.diff

</details>

Next: [preferences](/tutorials/tasks/08-preferences).

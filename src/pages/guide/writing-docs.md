---
title: "Writing docs"
description: "How to write z-ui's documentation on this site: where a page goes, frontmatter, groups and order, links, diagrams and callouts, the checks, and keeping docs in step with the code."
group: "Contributing"
order: 3
---

# Writing docs

z-ui's documentation lives here, in the [z-ui-website](https://github.com/forinda/z-ui-website) repository, not in
the z-ui repository. This page is the authoring guide: where a page goes, how it is linked, how it is checked, and how
it is written.

## Docs change with the code

A z-ui pull request that changes behaviour comes with a pull request here that documents it. The two link to each
other: the z-ui pull request names the website pull request ("Docs: forinda/z-ui-website#12"), and the website pull
request names the z-ui one ("Documents forinda/z-ui#208"). Merge them together, so the site never describes code that
isn't on `main`, and `main` never has behaviour the site doesn't describe.

A change that doesn't change behaviour (a refactor, a test, a fix that makes the code do what the docs already say)
needs no website pull request.

## Where a page goes

The site has three sections, each a folder under `src/pages/`:

| Section | Folder | Holds |
|---|---|---|
| Guide | `src/pages/guide/` | getting started and the guides; the tutorials (`guide/tutorials/`); the design, the roadmap and the features tracker (`guide/design/`); contributing, code style, this page |
| Reference | `src/pages/reference/` | one page per concept and per family of widgets |
| How it works | `src/pages/how-it-works/` | one page of highlights per layer, bottom up, plus swala and the tools |

A page's route is its path under `src/pages/` without `.md`: `src/pages/how-it-works/renderer.md` is
`/how-it-works/renderer`. An `index.md` is its folder's route: `src/pages/guide/design/index.md` is `/guide/design`. The home
page is `src/pages/index.md`; it is in no section.

A new layer gets a new page in `src/pages/how-it-works/`. A layer that grows too big for one page (the widgets, say)
can become a folder of pages with a group of its own.

## Frontmatter

Every page starts with frontmatter:

```yaml
---
title: "Renderer"
description: "One sentence: what the page covers."
group: "Layers"
order: 3
---
```

- `title`: the page's name in the sidebar and the browser tab. Keep it short ("Renderer"); the page's `#` heading can
  say more ("How the software renderer works").
- `description`: one sentence, shown in search results and link previews.
- `group`: the sidebar group the page sits in, one of its section's groups in `src/groups.ts`.
- `order`: the page's place in its group. Pages in a group are numbered 1, 2, 3… with no gaps or repeats.

The home page has only `title` and `description`. The build checks the frontmatter against `src/schemas.ts`, and
`pnpm test` checks the order and that every group belongs to the page's section.

## Groups and sections

The sections and their groups are in `src/groups.ts`, in the order the header and sidebar show them:

```ts
export const sections = {
  guide: 'Guide',
  reference: 'Reference',
  'how-it-works': 'How it works',
} as const

export const groups = {
  guide: [
    { title: 'Start', icon: 'rocket' },
    { title: 'Tasks: an issue tracker', icon: 'form' },
    { title: 'Decisions and plan', icon: 'book' },
    { title: 'Contributing', icon: 'wrench' },
  ],
  // …
}
```

- **A group:** add `{ title, icon }` to its section's list, where it should show in the sidebar. The icons are the
  theme's `GroupIcon` names (`layers`, `code`, `terminal`, `book`, `wrench`, …). Then give pages that `group`, ordered
  from 1.
- **A section:** add a key and title to `sections`, its groups to `groups`, a schema for its folder in
  `src/schemas.ts` (`'<key>/**/*.md': schema(page(groups.<key>…))`), and the folder `src/pages/<key>/`. The section's
  link in the header goes to its first page: group 1, order 1.

Keep groups few: a group with one page is fine when the page is different in kind (swala's editor core is not a zui
layer), but don't make a group for every page.

## Links

- **Between pages:** link by route, from the site's root: `[Renderer](/how-it-works/renderer)`, with a heading's
  anchor if needed: `[its limits](/how-it-works/renderer#limits)`. Don't write a base path; the build adds
  one if it's set. `pnpm test` fails on a link to a page that doesn't exist.
- **Headings are anchors.** A heading's anchor is made from its text (`## The view` is `#the-view`), so renaming a
  heading breaks links to it. Search for the old anchor before you rename.
- **To z-ui's source:** link the file on GitHub, on `main`:
  `[Ui.zig](https://github.com/forinda/z-ui/blob/main/src/ui/core/Ui.zig)`. A folder is `tree` instead of `blob`:
  `https://github.com/forinda/z-ui/tree/main/src/ui/render/`. Names in running text (a function, a field) stay in
  backticks without a link.
- **To specs:** link the spec itself, at the section you follow (an OpenType table, a Wayland protocol's XML, a
  Unicode annex, an RFC).

## Code and diagrams

Code blocks name their language: `zig`, `sh` for commands, `json`, `ts`. Every block gets a copy button.

Name zui's latest release by its placeholder, never by a number: the word `zui-version` in curly braces, in text and in
code blocks alike (`zig fetch --save git+https://github.com/forinda/z-ui#` then the placeholder). The build puts the
latest release in its place (`src/zui-version.ts`), and the site is built again every day, so a new release shows
without a change here.

Diagrams are drawn in text, in a `text` block, so they read the same in the page, in the Markdown source and in a
terminal:

````md
```text
app code
  └─ widgets        (plain functions)
      └─ ui core    (frame, IDs, state store, input routing, focus, layout, theme)
```
````

Use box-drawing characters (`─ │ └ ├ ┌ ┐ ┘ ┴ ┬`) and arrows (`→ ←`) for trees, layouts of bytes and flows. Keep a
diagram under about 100 columns so it fits the page without scrolling.

## Callouts

A callout sets a short note apart from the text:

```md
::: tip Try it
Run swala with `zig build run -Ddebug-server` (in forinda/swala) and ask for a screenshot.
:::

::: warning Not built yet
Windows and macOS are planned (zui v1.0), not built.
:::
```

The kinds are `tip`, `info`, `warning` and `danger`; the words after the kind are the callout's title. GitHub-style
alerts work too (`> [!NOTE]`, `> [!WARNING]`). Use them sparingly: one or two a page, for what a reader must not
miss.

## The Features page

[Features](/guide/design/features) (`src/pages/design/features.md`) is the tracker of what zui has and what it still
needs. Update it in the same pull request as the change it records:

- **One table per area** (Platform, Rendering, Fonts and text, Input, UI core, Widgets, Accessibility, App plumbing,
  Tooling, Packaging), one row per feature: feature, status, a short note, links.
- **Status** is one of four labels, written as a span so it shows as a coloured tag:

  ```md
  <span class="status done">Done</span>
  <span class="status partial">Partial</span>
  <span class="status planned">Planned</span>
  <span class="status not-planned">Not planned yet</span>
  ```

  Done is on `main` and usable. Partial is on `main` with a known gap: the note says which. Planned has a story in a
  milestone. Not planned yet has no story, or is a later epic that isn't scheduled. `pnpm test` fails on any other
  kind or label.
- **Be factual.** Mark Done only what `main` has. When unsure, mark Partial and say why in the note.
- **Links:** the story or epic (`[#55](https://github.com/forinda/z-ui/issues/55)`), the milestone (`zui v0.1.0`), and the
  source file or the how-it-works page where one exists.
- **Keep the top in step.** When a row changes, check the "Where we are" milestone counts (from the
  [milestones](https://github.com/forinda/z-ui/milestones)) and the "Needed for general apps" list.

## House style

Pages give the highlights: what a part of z-ui does, what it supports, what it doesn't yet, and the specs it follows.
They are for someone interested in z-ui or integrating a piece of it, not a walk through the code. The code changes
often; its explanations live with it, in `//!` file headers and `///` doc comments, and the API reference is
generated from those (`zig build docs`, published at the [zui reference](https://forinda.github.io/z-ui/)). Link to
the reference rather than restating an API.

- **Plain.** Short sentences, terms explained the first time they're used, no "simply" or "just".
- **Highlights, not internals.** No instruction tables, data-structure walkthroughs, file-by-file tours or test
  strategies. A short example is fine when it shows how a piece is used.
- **Link the spec it follows** (the Wayland protocol, an OpenType table, a Unicode annex, an RFC).
- **Say what isn't done.** Pages end with the limits a user would notice. Don't describe what isn't built as if it
  were; z-ui is pre-1.0 and much is still to come.

## Running the site

You need Node 24 and pnpm.

```sh
pnpm install
pnpm dev            # the site at http://localhost:5173, reloading as you edit
pnpm test           # page rules: frontmatter, groups, order, links
pnpm check          # templates, frontmatter and types
pnpm format         # format the site's source (pnpm format:check is what CI runs)
pnpm build          # the static site, into dist/client
```

Run `pnpm test`, `pnpm format:check`, `pnpm check` and `pnpm build` before you open a pull request; CI runs the same.

## For AI tools

The build also writes every page as markdown beside its HTML, as [llmstxt.org](https://llmstxt.org) proposes:
`/guide/design/features.md`, `/guide/getting-started.md`, `/guide/design/index.md` for a folder's index. Each starts with its
title and description, then the page as written, its links absolute. `llms.txt` links these copies, `llms-full.txt`
has every page in one file, and `pages.json` lists each page's path, title, description, group and copy. So write
pages that read well as plain markdown: a callout or a diagram stays as its source there.

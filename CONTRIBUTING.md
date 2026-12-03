# Contributing

Thank you for helping. Fixes are welcome at any size: a typo, a wrong detail, a confusing sentence. For something
bigger (a new section, a change to how the site is organised), open an issue first so we can agree on it before you
write it.

## Ground rules

- **This is where z-ui's docs live.** The design, the roadmap and the how-it-works notes are written here, not in the
  [z-ui repository](https://github.com/forinda/z-ui). Names, behaviour and limits come from z-ui's code on `main`.
  Don't describe what isn't built as if it were; z-ui is pre-alpha.
- **Docs change with the code.** A z-ui pull request that changes behaviour comes with a pull request here, and the two
  link to each other (below).
- **Plain language.** Short sentences, terms explained the first time they're used, no "simply" or "just".

## Setting up

You need Node 24 and pnpm.

```sh
pnpm install
pnpm dev     # the site at http://localhost:5173
```

## Writing docs

The full authoring guide is the site's own [Writing docs](https://forinda.github.io/z-ui-website/guide/writing-docs)
page (`src/pages/guide/writing-docs.md`). In short:

- **Where a page goes.** One Markdown file per page, in its section's folder: `src/pages/guide/`,
  `src/pages/design/` or `src/pages/how-it-works/`. Its route is its path without `.md`; an `index.md` is its
  folder's route (`src/pages/design/index.md` is `/design`).
- **Frontmatter.** Every page starts with:

  ```yaml
  ---
  title: "Renderer"            # the sidebar and tab name, short
  description: "One sentence: what the page covers."
  group: "Layers"              # one of its section's groups in src/groups.ts
  order: 3                     # its place in the group, 1..n with no gaps
  ---
  ```

- **Groups and sections** are in `src/groups.ts`, in sidebar order. A new group is a `{ title, icon }` in its
  section's list. A new section is a key in `sections`, its groups, a schema for its folder in `src/schemas.ts`, and
  the folder. A section's header link is its first page (first group, order 1).
- **Links.** Between pages by route from the root: `[Renderer](/how-it-works/renderer)`, with `#anchor` for a heading
  (headings are anchors: don't rename one without fixing its links). To z-ui's source on GitHub:
  `https://github.com/forinda/z-ui/blob/main/<path>` (`tree` for a folder). To the spec the code follows, at the
  section it follows.
- **Diagrams** are text, in a `text` code block (box-drawing characters, under about 100 columns). **Callouts** are
  `::: tip Title` … `:::` (`tip`, `info`, `warning`, `danger`), or GitHub alerts (`> [!NOTE]`).
- **The Features page** (`src/pages/design/features.md`) tracks what zui has: one table per area, a status from
  `<span class="status done">Done</span>`, `partial`/Partial, `planned`/Planned, `not-planned`/Not planned yet
  (`pnpm test` checks them). Update it with the change it records.
- **House style:** z-ui's "Explain as you go". Plain sentences, terms explained the first time, the data followed
  through the layer with a worked example, the spec linked, the files named, the deliberate limits listed.
- **Docs change with the code.** A z-ui pull request that changes behaviour comes with a pull request here. The z-ui
  one names this one ("Docs: forinda/z-ui-website#12") and this one names it ("Documents forinda/z-ui#208"); they
  merge together.

## Before you open a pull request

```sh
pnpm test           # page rules: frontmatter, groups, order, links
pnpm format:check   # formatting (pnpm format fixes it)
pnpm check          # templates, frontmatter and types
pnpm build          # the site builds
```

CI runs the same. In the pull request, say what you changed and why.

## License of contributions

By contributing, you agree that your contribution is licensed under the same terms as the part of the project it goes
into: code under the [GNU AGPL v3.0 or later](LICENSE), and written content and art under
[CC BY-SA 4.0](LICENSE-CONTENT).

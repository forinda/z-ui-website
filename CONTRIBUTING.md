# Contributing

Thank you for helping. Fixes are welcome at any size: a typo, a wrong detail, a confusing sentence. For something
bigger (a new section, a change to how the site is organised), open an issue first so we can agree on it before you
write it.

## Ground rules

- **The site follows z-ui.** Names, behaviour and limits come from the [z-ui repository](https://github.com/forinda/z-ui)
  and its docs (`docs/design.md`, `docs/roadmap.md`, `docs/how-it-works/`). Don't describe what isn't built as if it
  were; z-ui is pre-alpha.
- **Plain language.** Short sentences, terms explained the first time they're used, no "simply" or "just".

## Setting up

You need Node 24 and pnpm.

```sh
pnpm install
pnpm dev     # the site at http://localhost:5173
```

## Writing a page

Pages are Markdown in `src/pages/docs/`. Each starts with frontmatter:

```yaml
---
title: "How it works"
description: "One sentence: what the page covers."
group: "How it works"   # one of the groups in src/groups.ts
order: 1                # its place in the group, 1..n
---
```

Link to other pages by their route (`/docs/how-it-works`); the tests check every such link has a page.

## Before you open a pull request

```sh
pnpm test           # page rules
pnpm format:check   # formatting (pnpm format fixes it)
pnpm check          # templates, frontmatter and types
pnpm build          # the site builds
```

CI runs the same. In the pull request, say what you changed and why.

## License of contributions

By contributing, you agree that your contribution is licensed under the same terms as the part of the project it goes
into: code under the [GNU AGPL v3.0 or later](LICENSE), and written content and art under
[CC BY-SA 4.0](LICENSE-CONTENT).

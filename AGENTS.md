# AGENTS.md

Guidance for AI agents (and humans) working in this repo.

## What this is

The website for z-ui: docs for zui (the desktop UI kit) and swala (the editor built on it), as markdown pages under
`src/pages/`. How pages are written, checked and kept in step with the code:
[`src/pages/guide/writing-docs.md`](src/pages/guide/writing-docs.md).

## Commands

Node 24 and pnpm.

```sh
pnpm install
pnpm dev            # the site at http://localhost:5173
pnpm test           # page rules: frontmatter, groups, order, links
pnpm check          # templates, frontmatter and types
pnpm format:check   # what CI runs (pnpm format to fix)
pnpm build          # the static site, into dist/client
```

Run `pnpm test`, `pnpm format:check`, `pnpm check` and `pnpm build` before calling work done.

## Agents

Claude Code setup in `.claude/`:

- **Agent** `agents/docs-reviewer.md`: read-only; checks a change against writing-docs.md, and the pages' claims
  (the Features page above all) against zui's and swala's code.
- **Skill** `skills/docs/SKILL.md`: the website pull request that documents a z-ui or swala change.
- **Hook** `hooks/read-only-bash.sh` (in the reviewer's frontmatter): its Bash commands only read (git, `gh api`
  reads, grep, find…; no pnpm: the checks write `dist/client`).

The [Desktop UI review checklist](/design/ui-checklist) (`src/pages/design/ui-checklist.md`) is read by the UI and
accessibility reviewers in the z-ui and swala repositories: keep its source path stable.

## Commits and PRs

Conventional commits (`docs:`, `fix:`…); a page for a story is `docs: <what> (z-ui story #N)`. The PR names the
z-ui or swala PR it documents, and that one links back. No AI attribution lines in commits or PRs.

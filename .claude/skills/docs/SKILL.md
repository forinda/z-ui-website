---
name: docs
description: Write the website pull request that documents a z-ui or swala change - Features row, how-it-works or guide section, limits, checks, links both ways. Use when a z-ui or swala story changes behaviour or what is built.
---

# Documenting a change

1. Read `src/pages/guide/writing-docs.md`, and the change it documents: the z-ui or swala PR, its issue, and the
   code itself (claims come from the code, not the PR text).
2. Branch with the same name as the code branch (`<issue>-short-name`).
3. Update:
   - the [Features](/design/features) row: its status label (Done only what `main` has, or will have when the two
     PRs merge together), note and links; the "Where we are" counts if they move;
   - the how-it-works page or guide section: what it does, how to use it, the spec it follows;
   - the limits a user would notice.
4. Run `pnpm test`, `pnpm format:check`, `pnpm check` and `pnpm build`, checking each exit status.
5. Run the `docs-reviewer` agent on the branch, giving it the results of step 4; fix or answer each finding. Once
   both PRs exist (step 7), check they link each other.
6. Commit as `docs: <what> (z-ui story #N)` (or `swala story #N`). No AI attribution lines (no `Co-Authored-By`, no "Generated with").
7. The PR says "Documents forinda/z-ui#P" (a swala change: "Documents forinda/swala#P"); the code PR says
   "Docs: forinda/z-ui-website#M". Edit a body with
   `gh api -X PATCH repos/OWNER/REPO/pulls/P -F body=@file` (`gh pr edit` fails here). No AI attribution in PR bodies.

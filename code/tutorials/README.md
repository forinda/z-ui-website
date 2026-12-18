# Tutorials' code

Each tutorial's steps, each a whole Zig project pinned to a zui release: `<name>/steps/NN-slug/`. Its page
(`src/pages/tutorials/<name>/NN-slug.md`) shows parts of it by region (`// #region name` … `// #endregion name`) and
`<name>/diffs/NN-slug.diff`, what changed since the step before.

- Change a step: change it and the steps after it that carry the same code, then `zig build test` in each.
- Diffs: `node scripts/tutorial-diffs.ts` writes them; CI fails (`--check`) when one is out of date.
- A new zui release: update each step's `build.zig.zon` (`zig fetch --save <url>`), then build and test them all.

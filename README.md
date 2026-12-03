# z-ui website

<img src="public/logo-wordmark.svg" alt="z-ui" height="64">

The website and documentation for [z-ui](https://github.com/forinda/z-ui): **zui**, a lean, composable,
cross-platform desktop UI framework written from scratch in Zig 0.17, and **swala**, the code editor built on it.

**Read it at [forinda.github.io/z-ui-website](https://forinda.github.io/z-ui-website/).**

z-ui itself is pre-alpha: nothing is stable yet, and neither is this site.

## Working on the site

The site is built with [clarusjs](https://www.npmjs.com/package/clarusjs) and its docs theme. You need Node 24 and
pnpm.

```sh
pnpm install
pnpm dev            # the site, locally, at http://localhost:5173
pnpm test           # page rules (frontmatter, order, links)
pnpm check          # templates, frontmatter and types
pnpm format         # format the site's source (pnpm format:check in CI)
pnpm build          # the static site, into dist/client
pnpm preview        # serve the build
```

| Path | Holds |
|---|---|
| `src/pages/index.md` | the home page |
| `src/pages/guide/` | getting started, contributing, code style, writing docs |
| `src/pages/design/` | the design and the roadmap |
| `src/pages/how-it-works/` | one page per layer, then swala's editor core and the debug server |
| `src/groups.ts` | the sections and their sidebar groups |
| `src/nav.ts`, `src/sidebar.ts` | the header, sidebar and theme settings |
| `src/schemas.ts` | frontmatter rules the build enforces |
| `src/layouts/`, `src/parts/`, `src/styles/` | the page layout, the footer and the site's look |
| `public/` | static files: `logo.svg` (the tile: favicon, header, app icon), `logo-mark.svg` (the bare bolt in `currentColor`), `logo-wordmark.svg` (the bolt and "z-ui", for the README and social cards) |
| `tests/` | page rules the build can't check |

CI (`.github/workflows/ci.yml`) runs the tests, the format check, `pnpm check` and the build on every push and pull
request. Every push to `main` deploys to GitHub Pages (`.github/workflows/pages.yml`), built with `BASE=/z-ui-website/`.

This is where z-ui's documentation is written. See [CONTRIBUTING.md](CONTRIBUTING.md) to fix something or add a page.

## License

- **Code** (the site's own source: `src/` apart from the pages, `tests/`, the config) is under the
  [GNU Affero General Public License v3.0 or later](LICENSE).
- **Written content and art** (the pages in `src/pages/` and the images in `public/`) are under
  [Creative Commons Attribution-ShareAlike 4.0](LICENSE-CONTENT).

z-ui itself is under [MPL-2.0](https://github.com/forinda/z-ui/blob/main/LICENSE); code quoted from it on this site
keeps that license.

Copyright © 2026 Felix Orinda.

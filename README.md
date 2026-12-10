<div align="center">

<img src="public/logo.svg" alt="" width="64" height="64" />

# z-ui website

**Native desktop UI, from the window down to the glyph.**

The docs and home of [z-ui](https://github.com/forinda/z-ui): zui, a desktop UI framework written from scratch in Zig,<br />
and [swala](https://github.com/forinda/swala), the code editor built on it.

[**Open the site**](https://forinda.github.io/z-ui-website/) &nbsp;·&nbsp;
[Getting started](https://forinda.github.io/z-ui-website/guide/getting-started) &nbsp;·&nbsp;
[How it works](https://forinda.github.io/z-ui-website/how-it-works) &nbsp;·&nbsp;
[Features](https://forinda.github.io/z-ui-website/design/features) &nbsp;·&nbsp;
[API reference](https://forinda.github.io/z-ui/)

[![CI](https://github.com/forinda/z-ui-website/actions/workflows/ci.yml/badge.svg)](https://github.com/forinda/z-ui-website/actions/workflows/ci.yml)
[![Pages](https://github.com/forinda/z-ui-website/actions/workflows/pages.yml/badge.svg)](https://github.com/forinda/z-ui-website/actions/workflows/pages.yml)
![zui v0.3.0](https://img.shields.io/badge/zui-v0.3.0-fda51d?style=flat-square)
![Zig 0.17](https://img.shields.io/badge/zig-0.17-fda51d?style=flat-square)
![Built with clarusjs](https://img.shields.io/badge/built_with-clarusjs-181d24?style=flat-square)

<a href="https://forinda.github.io/z-ui-website/"><img src=".github/assets/demo.gif" alt="The home page loading: zui's widgets example drawn row by row, then a loupe panning across its text at 8x, each pixel a square" width="100%" /></a>

</div>

## What it is

z-ui's design, roadmap and how-it-works notes live here, not in the framework's repository. Every page is Markdown,
kept in step with zui's and swala's code: names, behaviour and limits come from `main`. z-ui is pre-1.0, and the docs
don't describe what isn't built as if it were.

- **[Guide](https://forinda.github.io/z-ui-website/guide/getting-started):** a first app, the examples, themes, forms
  and validation, and how to contribute to z-ui and to these docs.
- **[Design](https://forinda.github.io/z-ui-website/design):** what z-ui is for, the decisions and why, the roadmap,
  and the Features page: where each area stands.
- **[How it works](https://forinda.github.io/z-ui-website/how-it-works):** one page per layer, bottom up: Wayland,
  D-Bus, the renderer, the font engine, text and frames, widgets, then swala's editor core and the tools that drive a
  running app.

<img src=".github/assets/home.png" alt="The home page in light mode: the headline beside the widgets example and its loupe" width="100%" />

<img src=".github/assets/docs.png" alt="The Performance page in dark mode, with the sidebar, the page and On this page" width="100%" />

The look (Zig's amber on graphite, the bolt-z, JetBrains Mono and Inter, the pixel grid) is written down on the
[Brand](https://forinda.github.io/z-ui-website/guide/brand) page.

## Run it locally

Node 24 and pnpm.

```sh
git clone https://github.com/forinda/z-ui-website.git
cd z-ui-website
pnpm install
pnpm dev    # http://localhost:5173
```

| Command | What it does |
|---|---|
| `pnpm dev` | The site with hot reload |
| `pnpm test` | Page rules: frontmatter, groups, order, links, status labels, the sitemap |
| `pnpm check` | Templates, frontmatter and types (strict) |
| `pnpm format:check` | Formatting, as CI runs it (`pnpm format` fixes it) |
| `pnpm build` | The static site, into `dist/client` (`BASE=/z-ui-website/` for GitHub Pages) |

## Contributing

Fixes are welcome at any size, from a typo to a wrong detail. [CONTRIBUTING.md](CONTRIBUTING.md) covers setting up,
where a page goes and the checks to run; the full authoring guide is the site's own
[Writing docs](https://forinda.github.io/z-ui-website/guide/writing-docs/) page. A z-ui pull request that changes
behaviour comes with one here, and the two link to each other.

## License

- **Code** (the site's own source: `src/` apart from the pages, `tests/`, the config) is under the
  [GNU Affero General Public License v3.0 or later](LICENSE).
- **Written content and art** (the pages in `src/pages/` and the images in `public/`) are under
  [Creative Commons Attribution-ShareAlike 4.0](LICENSE-CONTENT).

z-ui itself is under [MIT](https://github.com/forinda/z-ui/blob/main/LICENSE) (releases up to v0.5.0 under MPL-2.0);
code quoted from it on this site keeps that license.

Copyright © 2026 Felix Orinda.

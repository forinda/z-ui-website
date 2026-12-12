---
title: "Brand"
description: "How z-ui and swala look: the marks, the colours and why they're OKLCH, the two typefaces, shape and spacing, the pixel-grid motif, and where each lives in this site's code."
group: "Contributing"
order: 4
---

# Brand

z-ui is a desktop UI framework that draws every pixel itself. The brand says that plainly: Zig's amber, the fonts zui
bundles, crisp corners like a native toolkit, and the pixel grid its renderer fills. This page is the reference for
this site and for anything else that shows z-ui or swala: slides, a README, a release post.

## The marks

| File | What it is | Use it for |
|---|---|---|
| [`logo.svg`](/logo.svg) | The bolt-z on an amber tile | The default: favicons, avatars, READMEs, the site header |
| [`logo-mark.svg`](/logo-mark.svg) | The bolt-z alone, in `currentColor` | Inline, tinted to its surroundings |
| [`logo-wordmark.svg`](/logo-wordmark.svg) | The tile and "z-ui" in JetBrains Mono | Where the name has to be spelled out once |
| [`swala.svg`](/swala.svg) | swala's own mark: an impala's head with a lightning bolt for its blaze | swala, next to zui, never in its place |

The bolt-z is a Z whose diagonal breaks into a lightning step: speed, and a nod to Zig's own lightning mark. It is
drawn on a 64-unit grid with straight edges only, so it stays sharp at 16 pixels. Keep the tile's amber and graphite
as they are; on a busy background, use the tile rather than the bare mark. swala's mark comes from the
[swala repository](https://github.com/forinda/swala/blob/main/assets/logo.svg); change it there first.

The names are written in lower case: **z-ui** for the project, **zui** for the framework (the Zig package), **swala**
for the editor. Not "Z-UI", "ZUI" or "Swala", even at the start of a sentence.

## Colour

One accent, spent sparingly, on cool neutrals. The amber is Zig's; the neutrals lean blue-grey, opposite it on the
colour wheel, so the amber is the one warm thing on a page. The accent marks what you can act on or where you are:
links, the primary button, the current page. It is never decoration.

Every colour is written in [OKLCH](https://www.w3.org/TR/css-color-4/#ok-lab): lightness, chroma, hue. Lightness is
set per role, so a role keeps its contrast across hues, and dark mode is a remap of those lightnesses rather than an
inversion.

| Role | Light | Dark | What it's for |
|---|---|---|---|
| `--bg` | `oklch(0.99 0.003 255)` | `oklch(0.19 0.012 255)` | The page |
| `--surface` | `oklch(0.968 0.006 255)` | `oklch(0.225 0.014 255)` | Code, table headers, the footer |
| `--fg` | `oklch(0.23 0.016 255)` | `oklch(0.94 0.006 255)` | Text |
| `--muted` | `oklch(0.48 0.018 255)` | `oklch(0.73 0.014 255)` | Secondary text |
| `--rule` | `oklch(0.905 0.008 255)` | `oklch(0.32 0.014 255)` | Lines and borders |
| `--brand` | `oklch(0.79 0.165 70)` | the same | Zig's amber: fills and edges, never text on a light page |
| `--accent` | `oklch(0.51 0.14 48)` | `oklch(0.8 0.15 72)` | Links and accent text |
| `--ok`, `--warn`, `--info`, `--bad` | hues 150, 60, 260, 27 | the same, lighter | Status: Done, Partial, Planned, errors |

Every text colour has at least 4.5:1 contrast on the backgrounds it sits on, in both modes (WCAG 2.2 AA, 1.4.3);
`src/styles/docs.css` lists the ratios. The amber has only 1.9:1 on the light page, which is why light mode's links
use a burnt orange of the same family. Status colours have fixed hues, so their meaning survives any accent, and
always come with a word or a shape: colour is never the only signal.

## Type

Two typefaces, both bundled with zui and drawn by its own font engine:

- **JetBrains Mono** for headings, the brand name, code and numbers that line up. Headings are bold and tracked
  tighter as they grow: -0.025em at 18 px, -0.05em at the home page's 62 px.
- **Inter** for everything you read: 16 px, line height 1.7, lines under 80 characters.

A docs page uses three heading sizes (40, 24 and 18 px); the home page adds one display size. Weights stay at
regular, semibold (600) and bold (700).

## Shape and space

- **Corners:** 6 px on controls, inline code and callouts; 10 px on code blocks, tables and windows. Crisp, like a
  desktop toolkit, not pill-shaped.
- **Spacing:** steps of 4 and 8 px. A heading sits closer to what it introduces than to what comes before it.
  Home page sections are 96 px apart (64 px on narrow screens).
- **Depth:** hairline borders first. Shadows only where something floats over the page: screenshots, the loupe,
  menus.

## The pixel grid

zui's renderer fills a grid of pixels, so the site shows one: an 8 px grid behind the home page's hero and its last
section, and the hero's loupe, which magnifies the widgets screenshot until each pixel of zui's anti-aliased text is
a square. Use the grid behind at most two areas of a page, faint (5 to 6% of the text colour), and never behind text
you read at length.

## Voice

Plain sentences, terms explained the first time, numbers that can be checked. Say what is built, never what is
planned as if it were: z-ui is pre-1.0. The house style is in [Writing docs](/guide/writing-docs).

## Where it lives

- `src/styles/docs.css`: the colour roles, type and the docs pages' look, on top of `@clarusjs/theme-docs`.
- `src/styles/home.css` and `src/layouts/home.tscl`: the home page.
- `src/parts/footer.tscl`: the footer.
- `public/`: the marks, `favicon.ico`, `apple-touch-icon.png`, and `og.png`, the picture shown when a link to the
  site is shared.

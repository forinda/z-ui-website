---
title: "Font engine"
description: "zui reads TrueType and OpenType fonts itself, with no FreeType or HarfBuzz: what it supports, how fonts are found, and its limits."
group: "Layers"
order: 5
---

# Font engine

zui reads font files itself, with no FreeType or HarfBuzz. Font files are untrusted input: a malformed one is an
error, never a crash.

## What it supports

- **TrueType and OpenType:** `.ttf`, `.otf` and `.ttc` collections, with outlines from `glyf` or CFF/CFF2.
- **Glyph rasterizing:** anti-aliased at any size, positioned to a quarter pixel, and cached.
- **Kerning:** from GPOS, or the older `kern` table. It matches HarfBuzz on the fonts tested.
- **Ligatures and contextual alternates:** GSUB, including code ligatures in JetBrains Mono, Fira Code and Iosevka.
  It matches HarfBuzz glyph for glyph on 36 fonts, and can be turned off per font.
- **System fonts:** zui scans the XDG font directories, reads family and style names, and resolves a font setting
  (families in order of preference) to a list of faces.
- **Fallback:** each character uses the first font in the list that has it, so CJK, emoji and symbols show even when
  the main font lacks them.
- **Bundled fonts:** JetBrains Mono and Inter (OFL 1.1) are built in, so an app has text without any system fonts.

## Specs

- [OpenType specification](https://learn.microsoft.com/typography/opentype/spec/): `cmap`, `glyf`, `CFF`, `CFF2`,
  `GPOS`, `GSUB`, `kern`, `name`
- [The Type 2 Charstring Format](https://adobe-type-tools.github.io/font-tech-notes/pdfs/5177.Type2.pdf)

## Limits

- No hinting: outlines are scaled as they are. Light autohinting is coming next
  ([#409](https://github.com/forinda/z-ui/issues/409)); text contrast and gamma already are in the
  [renderer](/how-it-works/renderer#text-contrast-and-gamma).
- Ligatures and kerning, but not full shaping. There is no Arabic joining, Indic reordering or mark positioning.
- Variable CFF2 fonts draw their default instance only.
- Font discovery is Linux only, and rescans the directories at every start.

API: [zui reference](https://forinda.github.io/z-ui/).

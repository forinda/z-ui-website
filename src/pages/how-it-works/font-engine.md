---
title: "Font engine"
description: "zui reads TrueType and OpenType fonts itself, with no FreeType or HarfBuzz: what it supports, how fonts are found, and its limits."
group: "Layers"
order: 6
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
- **Bundled fonts:** JetBrains Mono (Regular, Bold and Italic) and Inter (OFL 1.1) are built in, so an app has text
  without any system fonts. Only the faces an app uses end up in its binary.
- **Bold and italic:** a family's own bold and italic faces, or ones made up from its regular face
  ([below](#bold-and-italic)).

## Light autohinting

At small sizes a lowercase letter's top often falls in the middle of a pixel row, which then comes out half covered
and blurry. zui takes the first step of [FreeType's light autohinter](https://freetype.org/autohinting/hinter.html):
up to `ui.glyphs.hint_max_px` (20 px by default; 0 turns it off), each outline is scaled vertically so the font's
x-height lands on a whole pixel, rounded up from 3/8 of a pixel as FreeType does; an x-height under 2 px is left as
it is, too small to snap. The baseline already is on one, so the baseline and the x-height end on pixel edges (round
letters such as "o" overshoot both a little, and those overshoots aren't snapped). The size checked against
`hint_max_px` and drawn is the glyph cache's, rounded to 1/64 px, and changing either setting repaints the window.

- **Vertical only.** Nothing moves sideways: advances, glyph positions, layout and hit testing are the same hinted or
  not.
- **Where the x-height comes from:** the font's OS/2 table
  ([`sxHeight`](https://learn.microsoft.com/typography/opentype/spec/os2#sxheight)), otherwise measured from the top
  of its 'x' when the font is added. A font with neither is drawn unhinted.

Inter's x-height, in pixels, unhinted and hinted:

| Size | Unhinted | Hinted |
|---|---|---|
| 11 px | 6.005 | 6 |
| 12 px | 6.55 | 7 |
| 13 px | 7.10 | 7 |
| 14 px | 7.64 | 8 |

The whole outline is scaled at once. There are no blue zones (cap height, ascenders and overshoots snapped on their
own) and no stem snapping, so capitals and ascenders stretch with the x-height, by up to about 7% at 12 px. The
renderer's [text contrast and gamma](/how-it-works/renderer#text-contrast-and-gamma) works alongside it, on the
coverage.

## Bold and italic

A face can name its family's bold, italic and bold italic faces (`Face.styles`). Text asks for a style by byte range:
the same spans that colour a highlighted line (`run.Colored`) carry a `style`, and a run shaped with them
(`Frame.textRunStyled`) takes each code point from the face for its style. A theme's syntax styles
(`TokenStyle.bold`, `.italic`) go straight into those spans.

```zig
const bold = try zui.Font.parse(zui.fonts.mono_bold);
const italic = try zui.Font.parse(zui.fonts.mono_italic);
const styles: zui.text.Styles = .{
    .bold = .{ .font = &bold, .id = try ui.glyphs.addFont(bold) },
    .italic = .{ .font = &italic, .id = try ui.glyphs.addFont(italic) },
};
const faces = [_]zui.text.Face{.{ .font = &mono, .id = mono_id, .styles = &styles }};

// In a frame: "fn" bold, the rest plain.
const spans = [_]zui.text.run.Colored{.{ .start = 0, .end = 2, .color = keyword, .style = .{ .bold = true } }};
const run = try f.textRunStyled(&faces, "fn main", 14, .ltr, &spans);
try zui.text.run.drawColored(&f.list, f.arena, run, x, baseline, text_color, &spans, left, right);
```

Where a family has no face for a style, zui makes one up from the nearest face it has, as FreeType's
[`FT_GlyphSlot_Embolden` and `FT_GlyphSlot_Oblique`](https://freetype.org/freetype2/docs/reference/ft2-glyph_retrieval.html)
do: bold widens each glyph's ink by an em/24 to the right, italic slants it 12°. Bold italic is the italic face made
bold, else the bold face slanted, else both made up: a real italic is kept, as its letters change shape where a slant
only leans them. The glyph cache keeps made-up glyphs apart from plain ones. A made-up bold keeps the regular advance,
so code stays on its column grid; a style change ends a ligature.

zui bundles JetBrains Mono's Bold (278 KB) and Italic (277 KB), for code. Its bold italic and Inter's bold and
italic are made up: each would add about 280 KB (Inter's 410 KB) to every app that uses it.

## Specs

- [OpenType specification](https://learn.microsoft.com/typography/opentype/spec/): `cmap`, `glyf`, `CFF`, `CFF2`,
  `GPOS`, `GSUB`, `kern`, `name`, `OS/2`
- FreeType, [the autohinter](https://freetype.org/autohinting/hinter.html) and its
  [light hinting](https://freetype.org/freetype2/docs/reference/ft2-glyph_retrieval.html#ft_load_target_light)
- [The Type 2 Charstring Format](https://adobe-type-tools.github.io/font-tech-notes/pdfs/5177.Type2.pdf)

## Limits

- Light autohinting only: no blue zones or stem snapping ([above](#light-autohinting)).
- Bold and italic only: no weights in between (semibold, light). A system family's bold and italic faces aren't
  looked up from the font setting yet; the app names them in `Face.styles`, else they are made up. A made-up bold
  widens across only (thin horizontal bars stay thin) and keeps the regular advance, so it is a little tight in
  proportional text.
- Ligatures and kerning, but not full shaping. There is no Arabic joining, Indic reordering or mark positioning.
- Variable CFF2 fonts draw their default instance only.
- Font discovery is Linux only, and rescans the directories at every start.

API: [zui reference](https://forinda.github.io/z-ui/).

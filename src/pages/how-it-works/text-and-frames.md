---
title: "Text and frames"
description: "zui's text (Unicode segmentation, line breaking, bidirectional text, shaped runs) and its frames: the immediate-mode loop, layout, theme and the semantic tree."
group: "Layers"
order: 7
---

# Text and frames

## Text

All of zui's text handling follows the Unicode standard (version 17), with tables generated from the Unicode
Character Database. Where Unicode publishes a test file, zui passes all of it.

- **UTF-8** that never fails: invalid bytes show as U+FFFD instead of stopping the text.
- **Grapheme clusters** (UAX #29): carets and deletes move over what a reader sees as one character: an accented
  letter, a flag, a family emoji.
- **Line breaking** (UAX #14), and wrapping to a width.
- **Bidirectional text** (UAX #9): Hebrew and Arabic in visual order, mirrored brackets, carets and selections that
  stay correct where the direction changes.
- **Shaped runs:** text is laid out once with kerning, ligatures and font fallback, cached across frames, and then
  measured, drawn and hit-tested from the same glyphs.
- **Case mapping and general categories** for every script.

## Frames

zui is immediate mode: the app's build function runs every frame and describes the whole UI. There is no tree of
widget objects to keep in sync with the app's data.

- **A frame** gives the build function the window's size and scale, the input events since the last frame, a
  per-frame arena (freed in one go) and the draw list.
- **The loop** builds a frame only when something changed: input, a resize, a timer, or `ui.wake()` from another
  thread. It draws only the damaged area and is paced by the compositor.
- **Widget state** (a text field's caret, a scroll offset) is kept across frames under stable IDs made from the code
  location. State a frame doesn't use is dropped.
- **Layout:** a flexbox subset of rows and columns, with padding, gap, fixed, fit and grow sizes, and alignment.
  Wrapped text sizes width first, then height.
- **Theme:** dark and light presets whose colour tokens are tested for WCAG contrast, including a style for each
  kind of code token (keyword, string, comment...) for any code view to colour with.
- **The semantic tree:** every widget says what it is (role, label, value, state, bounds). Tests, agents and, on Linux,
  [screen readers](/how-it-works/screen-readers) read it.
- **Headless:** the same app runs in a window with no screen. Frames go to memory, input is injected and time is
  stepped, which is how the tests run.

## Specs

- [UAX #29 Text Segmentation](https://www.unicode.org/reports/tr29/), [UAX #14 Line Breaking](https://www.unicode.org/reports/tr14/),
  [UAX #9 Bidirectional Algorithm](https://www.unicode.org/reports/tr9/), [Unicode Character Database](https://www.unicode.org/ucd/)

## Limits

- Kerning and ligatures, but no complex-script shaping (Arabic joining, Indic reordering).
- No dictionary-based line breaks for Thai, Lao, Khmer and Myanmar. Wrapping is greedy, without hyphenation.
- A wrapped line's text direction comes from that line, not from its whole paragraph.
- Layout has no wrapping of children onto a next line, and no percentages.

API: [zui reference](https://forinda.github.io/z-ui/).

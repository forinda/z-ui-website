---
title: "Themes"
description: "zui's themes and how to make a theme pack: the colour pairs every widget draws, the WCAG contrast each must meet, and the audit that checks them in tests, at compile time and at run time."
group: "Start"
order: 3
---

# Themes

A `zui.Theme` holds the tokens every widget draws with: colours by role (`background`, `text`, `accent`, `border`…),
spacing, radii, text sizes, and a colour, bold and italic for each kind of code token (`syntax`). zui ships two
presets, `Theme.dark` (Catppuccin Mocha) and `Theme.light` (Catppuccin Latte), a few steps adjusted for contrast.
An app picks one by setting `ui.theme`; every frame after that is built with it (`f.theme`). The fields are in the
[API reference](https://forinda.github.io/z-ui/) and in
[theme.zig](https://github.com/forinda/z-ui/blob/main/src/ui/core/theme.zig).

## Making a theme pack

A theme pack is a `Theme` value of your own: often a preset with some colours changed, or a whole palette. zui
checks it the same way it checks its presets, so a pack can't quietly make text unreadable.

### The rule

Every pair of colours zui draws, one on the other, meets the
[WCAG 2.2](https://www.w3.org/TR/WCAG22/) contrast ratio for what it is:

- **Text, 4.5:1** ([1.4.3 Contrast (Minimum)](https://www.w3.org/TR/WCAG22/#contrast-minimum)): body and muted text,
  the accent (links and matched letters are text), errors, labels on the accent, every syntax colour.
- **Non-text, 3:1** ([1.4.11 Non-text Contrast](https://www.w3.org/TR/WCAG22/#non-text-contrast)): the caret,
  control edges, scrollbar thumbs, a tree row's chevron.

A pair drawn both as text and as a mark is held to the text minimum. Disabled controls are left out: WCAG exempts
inactive components.

### The pairs

`Theme.pairs` is the table of every pair zui's widgets draw. Each row is a foreground role, the background it's drawn
on, its minimum and its criterion:

| Foreground | On | Min | WCAG | Where |
|---|---|---|---|---|
| `text` | `background`, `surface`, `selection`, `selection_unfocused`, `control`, `control_hover` | 4.5:1 | 1.4.3 | labels, fields, list and table rows (hovered and chosen), buttons, menu bars, window controls; a tooltip (background on text) |
| `text_muted` | `background`, `surface`, `control`, `selection_unfocused` | 4.5:1 | 1.4.3 | hints, placeholders, title and status bars, table headers, menu shortcuts, a hovered tab's title, a palette row's detail |
| `text_muted` | `selection` | 3:1 | 1.4.11 | a tree row's chevron on a chosen row in a focused list |
| `accent` | `background`, `surface`, `control`, `selection_unfocused` | 4.5:1 | 1.4.3 | links, a palette's matched letters, focus rings, tab underlines, a slider's fill on its track |
| `on_accent` | `accent` | 4.5:1 | 1.4.3 | a primary button's label, a lit menu row, a checked box's tick |
| `invalid` | `background`, `surface` | 4.5:1 | 1.4.3 | an error's message, an invalid field's outline |
| `caret` | `background`, `surface`, `selection`, `selection_unfocused` | 3:1 | 1.4.11 | the caret at the end of text |
| `border` | `background`, `surface` | 3:1 | 1.4.11 | fields, unchecked boxes, panels, separators |
| `scrollbar`, `scrollbar_hot` | `background`, `surface` | 3:1 | 1.4.11 | scrollbar thumbs, at rest and under the pointer |
| every `syntax` colour | `background` | 4.5:1 | 1.4.3 | code: `keyword`, `function`, `type`, `variable`, `constant`, `string`, `number`, `comment`, `operator`, `punctuation`, `property`, `tag`, `attribute`, `namespace`, `macro`, `escape`, `label`, `error`, `heading`, `emphasis`, `strong`, `link`, `literal` |

That is 28 pairs of colour roles and 23 syntax colours, 51 checks in all.

### Checking a pack

The same table is checked three ways; use whichever fits where your pack lives.

- **In tests:** `try Theme.expectReadable(&my_theme)` fails the test and prints every pair under its minimum, with
  both colours:

  ```text
  text_muted on background is 4.48:1, under 4.5:1 (WCAG 1.4.3; #777777 on #ffffff)
  ```

- **At compile time:** `comptime Theme.assertReadable(my_theme)` makes a failing theme a compile error naming the
  first pair and how many fail:

  ```text
  theme: text_muted on control is 4.45:1, under 4.5:1 (WCAG 1.4.3; 2 pairs fail)
  ```

- **At run time:** when the theme frames draw with (`ui.theme`, or its high-contrast form) changes to one that fails (a theme loaded from a file, say), zui logs a
  warning per failing pair under the `core` scope, in the same words as the test. It warns once per change, not
  every frame, and again if the app switches away and back.

`t.audit(&buf)` gives the findings themselves (the pair and its ratio) for an app that wants to show them; it
works at compile time too.

### Exemptions

A pack can keep a pair below its minimum on purpose, a decorative colour say, by listing it in `exempt`:

```zig
.exempt = &.{.{ .fg = .{ .syntax = .comment }, .bg = .background }},
```

The audit then skips that pair, and only that pair: the same colour on another background is still checked. Use it
sparingly. Every exemption is text or a mark some people can't read, and the list is in the theme so each one is
visible where it's made, for a reviewer to question.

### Translucent colours

The scrollbar thumbs are translucent: a `Color` with alpha below 255 (`.hexa(0x6c7086d9)`). The audit doesn't check
such a colour as if it were opaque; it mixes it over the background it's drawn on, in linear light as the renderer
blends, and checks the mix. A faint thumb of pure black can fail: black at alpha 0x20 on white is 1.4:1, and needs
about 0xc0 to reach 3.5:1.

### An example

A pack that keeps Mocha but makes the accent peach, checked when it's compiled and in its tests:

```zig
const zui = @import("zui");

pub const peach: zui.Theme = blk: {
    var t = zui.Theme.dark;
    t.colors.accent = .hex(0xf5a97f); // 8.5:1 on the background, 6.5:1 on controls
    t.colors.on_accent = .hex(0x11111b); // 9.7:1 on the accent
    break :blk t;
};

comptime {
    zui.Theme.assertReadable(peach);
}

test "peach reads well" {
    try zui.Theme.expectReadable(&peach);
}
```

Then `ui.theme = peach;` uses it.

### What changed in the presets

The table found pairs the earlier, one-off tests missed, and the presets failed some of them. They were fixed, not
exempted: only lightness and alpha changed, Catppuccin's hues are kept.

| Preset | Colour | Was → now | Pair that failed |
|---|---|---|---|
| Dark | `text_muted` | #9399b2 → #959bb3 | on control / chosen palette row: 4.45 → 4.56 |
| Light | `text_muted` | #5c5f77 → #53546b | on control: 4.05 → 4.78 |
| Light | `accent` | #1a5fe0 → #164fba | on control (palette's matched letters): 3.62 → 4.75 |
| Dark | `scrollbar` | alpha 0x60 → 0xd9 | on background: 1.89 → 3.01 |
| Light | `scrollbar` | alpha 0x60 → 0xf6 | on background: 1.37 → 3.21 |
| Light | `scrollbar_hot` | alpha 0xa0 → opaque | on background: 2.06 → 5.53 |

The thumbs are now nearly opaque: at Catppuccin's 38% no colour reaches 3:1 on the light background. The light text
pairs keep a margin above 4.5:1 so checkers that round differently agree.

## Following the desktop

After opening the window, an app can follow the desktop's settings:

```zig
try ui.connectDesktop(init.environ_map);
```

zui then reads `org.freedesktop.portal.Settings` over the session bus and keeps watching it. `ui.theme` follows
the desktop's dark or light style and its accent colour as they change; set `ui.follow_system = false` to keep your
own theme. The rest is in `ui.system` (and `f.system` in a frame), every field optional because a desktop may not
say: contrast, reduced motion (`reduceMotion()`: the portal's setting or GNOME's animations switch; animations
follow it, see [Reduced motion](/how-it-works/text-and-frames#reduced-motion)), caret blink and its time, and the
double-click time, which zui's title bar already uses. A value the portal doesn't define (a contrast or reduced
motion other than 0 or 1) counts as no preference, as the portal says; an accent the desktop unsets leaves the theme.

A desktop accent is any colour the user picked, so it may not read well on the theme. When any pair it takes part in
(the accent on the background, surfaces, controls and selections, and text on the accent) falls under its minimum,
zui mixes it toward white on a dark theme or black on a light one, in steps of 1/64, until all of them pass; if none
does it tries the other way, and if that fails too the theme keeps its own accent. The hue stays the same: GNOME's orange #ed5b00 becomes #f07c33 on dark and #983b00 on light.

Nothing happens without a session bus or a portal (logged at info under `portal`), and off Linux. Values from the
bus are checked before use, and changes count only from the portal that answered.

## High contrast

When the desktop asks for more contrast (GNOME's Settings → Accessibility → High Contrast, which the portal passes on
as `contrast` 1), every frame draws with `ui.theme.highContrast()` instead of the theme itself. An app can decide
for itself, as with reduced motion:

```zig
ui.high_contrast = true; // always; false: never; null (the default): as the desktop says
```

`ui.theme` stays the app's: `f.theme` is the one drawn with, made once per theme and kept. Following the desktop's
colours (`follow_system`) and its contrast are separate choices: an app with its own theme still gets its
high-contrast form when the desktop asks.

`highContrast` works on any theme, the presets or a pack, and keeps its scheme, spacing, radii and text sizes. What
it changes, after Windows' contrast themes (a handful of system colours, pure black or white behind) and GNOME's
high contrast (solid borders, no dimmed or translucent greys):

- **The neutrals are zui's:** black behind a dark theme, white behind a light one, text the opposite, muted text,
  borders and controls close to it, opaque scrollbar thumbs. Nothing is exempt.
- **The colours keep their hue:** the theme's accent (the desktop's, when following it), error colour and syntax
  colours are mixed toward white (dark) or black (light) until they read at 7:1, as `withAccent` does. GNOME's
  orange stays orange; a green string stays green.
- **The bar is higher:** the theme's `level` becomes `.aaa`, and the audit asks 7:1 for text
  ([1.4.6 Contrast (Enhanced)](https://www.w3.org/TR/WCAG22/#contrast-enhanced), WCAG's AAA) and 4.5:1 for edges,
  marks and the caret. WCAG has no enhanced level for non-text contrast; 4.5:1 is zui's own choice, the step above
  1.4.11's 3:1 as 7:1 is above 4.5:1, so a field's outline or an unchecked box is as plain as text is at AA.

Applying it twice changes nothing more. A pack can also set `level = .aaa` itself and be checked against the same bar.

![zui's controls in high contrast, dark: white text on black, a light blue accent, grey borders](/themes/controls-high-contrast-dark.png)
![zui's controls in high contrast, light: black text on white, a dark blue accent, dark grey borders](/themes/controls-high-contrast-light.png)

## Limits

- **Theme colours only.** The audit checks pairs of the theme's own colours. Per-widget styles and themes for part of
  a window ([#416](https://github.com/forinda/z-ui/issues/416)) will need checking against the background they're
  really drawn on when they arrive.
- **High contrast changes colours only.** Line widths stay: Windows draws 2 px focus rings and borders in its
  contrast themes; thicker lines come with styles ([#416](https://github.com/forinda/z-ui/issues/416)). Disabled
  controls stay dim, as WCAG exempts them, and the app's own colours drawn outside the theme are its to adjust
  (high contrast is on when `ui.high_contrast orelse (f.system.contrast == .high)`; a theme's `level` says only what the
  audit asks, as a pack can set `.aaa` itself).
- **Contrast is not everything.** The audit measures luminance contrast only; it can't tell whether colours are told
  apart by people with colour blindness, or whether a pair is pleasant to read.

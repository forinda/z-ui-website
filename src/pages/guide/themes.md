---
title: "Themes"
description: "zui's themes and how to make a theme pack: the colour pairs every widget draws, the WCAG contrast each must meet, and the audit that checks them in tests, at compile time and at run time."
group: "Start"
order: 6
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
| `warning` | `background`, `surface` | 3:1 | 1.4.11 | a warning info bar's icon and edge |
| `caret` | `background`, `surface`, `selection`, `selection_unfocused` | 3:1 | 1.4.11 | the caret at the end of text |
| `border` | `background`, `surface` | 3:1 | 1.4.11 | fields, unchecked boxes, panels, separators |
| `scrollbar`, `scrollbar_hot` | `background`, `surface` | 3:1 | 1.4.11 | scrollbar thumbs, at rest and under the pointer |
| every `syntax` colour | `background` | 4.5:1 | 1.4.3 | code: `keyword`, `function`, `type`, `variable`, `constant`, `string`, `number`, `comment`, `operator`, `punctuation`, `property`, `tag`, `attribute`, `namespace`, `macro`, `escape`, `label`, `error`, `heading`, `emphasis`, `strong`, `link`, `literal` |

That is 28 pairs of colour roles and 23 syntax colours, 51 checks in all.

`warning` is optional (`?Color`). A theme that names none, a `Colors` literal written without it, say, uses its accent
for warnings: the accent is already checked as text, so a literal that passed the audit still does. Read the colour
in use with `colors.warningColor()`.

`divider` is optional too: the resting line of a split, between two regions. It isn't audited, since a divider that
moves shows its focus in the accent. A theme that names none draws it in its border at half opacity, quieter than a
control's edge, as Zed and VS Code draw region lines; high contrast draws it in the border itself. Read it with
`colors.dividerColor()`, for an app's own region lines to match.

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

### Outside Zig

The same rules come as JSON for tools that aren't written in Zig, such as a theme builder in a web page:
[`docs/theme-pairs.json`](https://github.com/forinda/z-ui/blob/main/docs/theme-pairs.json), generated from
`Theme.pairs` by `zig build theme-pairs`. It lists every pair (`fg` a colour role or `syntax.<kind>`, `bg` a role,
`min`, the WCAG `criterion`), the two levels (`aa`, and `aaa` for high contrast), the roles and syntax kinds, the
`dark` and `light` presets' colours as `#rrggbbaa`, and a few `checks`: two colours and the ratio zui works out for
them, for testing another implementation against. `zig build test` fails while the committed file is out of step,
so it always matches the audit in that commit. Planned for [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11).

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

## Type scale

A theme says how text looks by what it is, so apps don't each invent their page titles
([#697](https://github.com/forinda/z-ui/issues/697), eight roles since
[#1151](https://github.com/forinda/z-ui/issues/1151)). `theme.textStyle(role)` gives a role's size, weight, colour,
letter spacing and case:

| Role | Size | Weight | Colour |
|---|---|---|---|
| `display` | `text_sizes.display` (36) | bold | `text` |
| `headline` | `text_sizes.headline` (28) | bold | `text` |
| `title` | `text_sizes.title` (20) | bold | `text` |
| `subtitle` | `text_sizes.subtitle` (17) | semibold | `text` |
| `heading` | `text_sizes.heading` (15) | semibold | `text` |
| `body` | `text_sizes.body` (14) | regular | `text` |
| `caption` | `text_sizes.caption` (12) | regular | `text_muted` |
| `overline` | `text_sizes.overline` (11) | semibold, uppercase, +0.08 em | `text_muted` |

An overline is drawn in capitals; its node keeps the text as written, so a screen reader reads the words, not the
letters. `Theme.tracking = .inter` spaces each size as Inter's own metrics suggest (tighter when large). A label
also takes `tracking` (in ems), `tabular` (figures of one width, for counters and tables), `features` (OpenType
features by tag) and the `medium` weight.

A label takes one as its `role`; its own `size`, `weight` or `color` still win:

```zig
try w.label(f, rect, "Settings", .{ .role = .title });
try w.label(f, hint_rect, "Shown under the field", .{ .role = .caption });
```

Weights come from the family's faces (`text.Styles`): with `zui.fonts.Sans`, Inter's real SemiBold and Bold. A family
without a semibold face draws headings in its bold; one without a bold face gets bold made up (the ink widened).
Preferences groups' titles are headings, their descriptions captions; the about dialog's name is a title. A style's
`text_size` scales `heading` with the rest.

The colours are pairs the audit already checks, so a type scale adds no pair to a theme pack.

To a screen reader a title is a heading of level 1 and a heading one of level 2 (`.level` sets another): it can walk
the window by them ([Screen readers](/how-it-works/screen-readers#headings), [#1046](https://github.com/forinda/z-ui/issues/1046)). Text that only
looks big, a counter or a price, is better a body label with its own `size`.

The theme sets sizes and weights; the faces they're drawn in are `ui.faces` ([Fonts](/guide/fonts)).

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

## Styles and scoped themes

A destructive button, a sidebar in a deeper tone, a denser table: one widget or one part of the window can differ
from the theme without a theme of its own.

A **style** (`zui.Style`) overrides some of the theme's tokens and leaves the rest. The controls take one in their
options:

```zig
// A destructive button: a primary button whose accent is red.
const red: zui.Color = if (f.theme.scheme == .dark) .hex(0xf38ba8) else .hex(0xa00c2c);
if (try w.button(f, @src(), rect, "Delete", .{ .kind = .primary, .style = .{ .colors = .{ .accent = red } } })) delete();

// A sidebar in a deeper tone: the panel's style holds for every widget built in it. Chosen by scheme, as the red
// above, so the theme's text still reads on it.
const deep: zui.Color = if (f.theme.scheme == .dark) .hex(0x11111b) else .hex(0xdce0e8);
const side = try w.beginPanel(f, rect, .{ .title = "Files", .style = .{ .colors = .{ .surface = deep } } });
// ... the sidebar's widgets, in side.rect ...
side.end();
```

A style has:

- **`colors`:** any colour role (`text`, `control`, `accent`, `border`…), each optional.
- **`radius`:** the corner radius, in logical pixels.
- **`padding`:** the space inside fields and panels and around rows.
- **`text_size`:** the size of body text.
- **`line_height`:** how far apart lines of wrapped text are, as a multiple of their size.

A style can also give a widget a look of its own: a gradient background, borders, shadows, a focus ring, a look per
state, a transform, a transition and frosted glass. Those are in [Styling](/how-it-works/reference/styling), and a whole set of
styles can come from a file ([Styles as data](/guide/styles-as-data)).

Each size sets the middle step of its scale: `radius` sets `radii.md`, `padding` sets `spacing.md` and `text_size`
sets `text_sizes.body`. The other steps keep their ratio to it, so a small radius is still half the medium one and a
title is still larger than body text.

Buttons, checkboxes, switches, radios, sliders, number and text fields, text areas, tabs, lists, segmented controls,
toggle buttons and panels take `.style`. A list's style also holds for the rows built in it. Any other widget, or a
few widgets together, can be styled with `f.pushStyle(style)` before them and `f.pop()` after.

A **scoped theme** draws part of the window with another theme. A light preview inside a dark app is an example:

```zig
try f.pushTheme(zui.Theme.light);
// ... widgets drawn with the light theme ...
f.pop();
```

Pushes nest: the innermost one wins, and `pop` puts the one before it back. A popup, menu or dialog opened
inside a scope draws with that scope, even though it is drawn in a layer over everything else. CSS and GTK cascade
styles into a popover the same way, and a menu opened from a red button should look like it belongs to that button.

### How they work

A style is a set of optional values. A widget given one pushes it at the start of its call and pops it at the end;
a panel and a list pop theirs at their `end`. Pushing makes the theme the widget draws with (`f.theme`):
the theme in effect with the style's values put over it (`Theme.styled`). Nothing is cascaded but that theme. There
are no selectors: a style's tokens name the same roles and sizes a theme does, so widgets read tokens as before,
and a style works on any widget that draws from the theme. Its look per state (hover, pressed...) is the widget's
to draw ([Styling](/how-it-works/reference/styling#looks-per-state)).

Scoped themes and styles follow the same settings as the window's theme:

- **High contrast.** A scoped theme is drawn as its `highContrast()`. A style is put over the theme *before* high
  contrast, and the result is made high contrast again. So in high contrast a style keeps its sizes and the hue of its
  accent and error colour, raised to 7:1: the red Delete button stays red. Its neutrals (backgrounds, text, borders)
  become high contrast's own, as Windows' contrast themes replace an app's colours.
- **The desktop's accent.** While the theme follows the desktop (`ui.follow_system`), a scoped theme takes the
  desktop's accent, made readable by `withAccent`. A style that names its own accent keeps it.
- **Contrast.** In debug builds, each theme a push makes is audited as a theme (`Theme.audit`), and every pair under
  its minimum is logged at `warn` under `core`:

  ```text
  style contrast: accent on control is 4.33:1, under 4.5:1 (WCAG 1.4.3; #b80d32 on #ccd0da)
  ```

  Each finding (a pair and its two colours) is warned of once, not every frame. A pair the enclosing theme draws in
  the same colours is not warned of again, as it was reported with that theme. Release builds don't check.

![Styles in dark, light and high contrast: a sidebar in a deeper tone with a red Delete button, beside a region in the other theme with a larger text field](/themes/styles.png)

## Limits

- **A style is audited as the theme it makes.** For example, its text is checked on its own `background`. A style
  that sets `background` on a widget that paints none is checked against a colour that isn't on screen: its text is
  really drawn on the enclosing theme's background. After 64 findings, no more are warned of.
- **Border widths are per widget.** A style's `border` and `outline` set widths for the widgets that draw a style's
  look ([Styling](/how-it-works/reference/styling#which-widgets-draw-it)); the others keep their own.
- **Layout sizes don't see a widget's style.** `content` functions (a button's size for layout) read the theme in
  effect. Push the style around them too if its padding or text size should count.
- **High contrast changes colours only.** Line widths stay, though Windows draws 2 px focus rings and borders in its
  contrast themes. A style's focus ring is drawn at least 2 px wide there. Disabled
  controls stay dim, as WCAG exempts them, and the app's own colours drawn outside the theme are its to adjust
  (high contrast is on when `ui.high_contrast orelse (f.system.contrast == .high)`; a theme's `level` says only what the
  audit asks, as a pack can set `.aaa` itself).
- **Contrast is not everything.** The audit measures luminance contrast only; it can't tell whether colours are told
  apart by people with colour blindness, or whether a pair is pleasant to read.

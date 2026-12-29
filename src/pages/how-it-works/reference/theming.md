---
title: "Theming"
description: "How zui's look is set: a Theme of colour roles, spacing, radii and text sizes; dark, light and high contrast presets; the desktop's accent; styles laid over one widget or region; the type scale."
group: "Concepts"
order: 3
---

# Theming

Every widget draws with the theme in effect: a `zui.Theme` of colour roles, spacing steps, radii and text sizes.
`ui.theme` sets the app's; the frame hands each widget `f.theme`. The full story (making a theme pack, the contrast
audit, following the desktop) is in [Themes](/guide/themes); this page shows what each knob does.

```zig
ui.theme = .light;            // the app's theme
ui.high_contrast = true;      // null: follow the desktop
```

The pictures below are the same controls drawn by zui (`zig build docs-shots` in z-ui).

## Presets

| `Theme.dark` (the default) | `Theme.light` |
|---|---|
| ![Buttons, a checkbox, a switch, a text field, a slider and muted text in the dark theme](/reference/theme-dark.png) | ![The same controls in the light theme](/reference/theme-light.png) |

`ui.follow_system` (on by default) switches between them as the desktop's colour scheme changes.

## High contrast

![The same controls in high contrast: a pure black background, brighter edges and text](/reference/theme-high-contrast.png)

`Theme.highContrast` raises text to 7:1 and edges and marks to 4.5:1 (WCAG's AAA), on pure black or white. Frames
draw in it when `ui.high_contrast` is true, or while it is null and the desktop asks.

## Accent

![The same controls with a green accent](/reference/theme-accent.png)

`theme.withAccent(color)` takes the desktop's accent (or yours), mixed toward white or black until every pair the
theme draws it in passes the contrast audit. While `ui.follow_system` is on, frames take the desktop's.

## Styles

![Two rows of Cancel, Save and a switch: as the theme draws them, and under a style with an orange accent and round corners](/reference/theme-style.png)

A `zui.Style` overrides some tokens of the theme in effect: colours (`colors`, any role), `radius`, `padding` and
`text_size` (and `line_height`). A style can also carry a widget's own look, paints, shadows, looks per state and
more: see [Styling](/how-it-works/reference/styling). Give one widget a style with its `.style` option, or a region with `f.pushStyle(style)` and `f.pop()`:

```zig
try f.pushStyle(.{ .colors = .{ .accent = .hex(0xffa348) }, .radius = 16 });
defer f.pop();
```

`f.pushTheme(theme)` puts a whole other theme over a region (a dark sidebar in a light window). In debug builds a
style whose colours fail the contrast audit is warned of once.

## Type scale

![Quarterly report as a title, a heading, body text and a caption](/reference/theme-text-roles.png)

A label's `.role` picks its size, weight and colour from the theme (`Theme.textStyle`):

| Role | Drawn as |
|---|---|
| `.title` | bold, `text_sizes.title` |
| `.heading` | semibold, `text_sizes.heading` |
| `.body` | regular, `text_sizes.body` (the default) |
| `.caption` | regular, `text_sizes.caption`, in `text_muted` |

`.size`, `.weight` and `.color` on the label override the role's.

## Colour roles

Widgets name colours by role, never by value: `background`, `surface`, `text`, `text_muted`, `accent`, `on_accent`,
`control`, `control_hover`, `border`, `selection`, `invalid`, `warning`, `divider`, scrollbars and caret. Each pair
a widget draws (text on a surface, a border on the background) has a minimum contrast the audit checks; see
[Themes](/guide/themes#the-pairs).

## Limits

- One accent; no per-widget palettes beyond a style's overrides.
- No animated theme switches: a new theme draws on the next frame.

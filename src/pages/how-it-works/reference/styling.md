---
title: "Styling"
description: "A widget's own look in a zui.Style: paints, borders, shadows and the focus ring; looks per state and cards; transforms; transitions; frosted glass; line height; and the audit that checks them."
group: "Concepts"
order: 5
---

# Styling

[Theming](/how-it-works/reference/theming) sets the tokens every widget reads: colours by role, radii, spacing, text sizes. A
`zui.Style` can also give one widget a look of its own, as a web page's CSS does: a gradient background, a border, shadows,
a focus ring, a look for each state (hovered, pressed, focused, disabled, checked), a transform, a transition
between looks, and frosted glass behind it. The same `Style` value carries both, so a widget takes it in its
`.style` option, and a [styles file](/guide/styles-as-data) can name it.

```zig
const card: zui.Style = .{
    .radius = 12,
    .background = .{ .linear = .{ .angle = 160, .stops = &.{
        .{ .offset = 0, .color = .hexa(0x89b4fa33) },
        .{ .offset = 1, .color = .hexa(0xcba6f726) },
    } } },
    .shadows = &.{.{ .y = 4, .blur = 12, .color = .hexa(0x00000033) }},
    .states = .{ .hover = .{
        .transform = .{ .translate = .{ 0, -3 } },
        .shadows = &.{.{ .y = 10, .blur = 24, .color = .hexa(0x0000004d) }},
    } },
};
const panel = try w.beginPanel(f, rect, .{ .id = f.id(@src(), 0), .title = "Ocean", .style = card });
// ... the card's widgets, in panel.rect ...
panel.end();
```

The [showcase example](/guide/examples#showcase) is a screen of built-in widgets whose look is all styles like this one.

## Which widgets draw it

The look fields are drawn by buttons and icon buttons, menu and split buttons, segmented controls and toggle groups
(their track), toggle buttons, text fields and comboboxes (their box), panels, popups, dialogs, toolbars
(`toolbar.Options.style`), list rows, tabs and a multi-select's chips (`combobox.Options.chip_style`). Other widgets
read only the style's tokens (colours, radius, padding, text size, line height). A disabled widget shows the theme's
fill, not its paint. In high contrast, paints and shadows are left out and the theme's own fills and edges are drawn.

Lengths are logical pixels, scaled with the window. A width, blur or spread that isn't a number or is negative counts
as 0, and one past 4096 is cut. A shadow's `x` and `y` are signed, held within ±4096 (not a number: 0). The ring's
offset has its own bounds, below, and a transform's `translate` is checked with the transform.

## Paints, borders, shadows and the ring

| Field | What it draws |
|---|---|
| `background` | A `Style.Paint`: `.solid`, `.linear` (an `angle` in degrees as CSS's `linear-gradient`: 180 top to bottom, 90 left to right) or `.radial` (a `center` in fractions of the box and a `radius`), with up to 8 stops (`Style.max_stops`). |
| `border` | `Style.Border`: a `width` on every side, or `sides` (top, right, bottom, left), in a paint. |
| `shadows` | Up to 4 `Style.Shadow`s (`max_shadows`), as CSS's `box-shadow`: `x`, `y`, `blur`, `spread`, `color`, and `inset` to draw inside the box. The first listed is on top. |
| `outline` | The focus ring, `Style.Outline`: `width`, `offset` out from the box (negative inside), `color` (null: the accent). |

The ring's offset is held within 8 px out (`max_ring_offset`; past that, clips around the widget would cut it) and a
pixel short of the box's middle in, so a ring always shows. A width under 1 is drawn 2 px wide. In high contrast
the ring is at least 2 px wide and never inside the box.

## Looks per state

`Style.states` gives a `Style.Variant` for `hover`, `pressed`, `focused`, `disabled` and `checked` (a tab shown, a
row picked, a segment or toggle on). A variant can change colours, the background, border, shadows, outline,
transform and the box's `opacity`. Widgets resolve their state each frame (`Style.resolve`) the same way:

- Variants are laid in the order checked, focused, hover, pressed, disabled. A later one replaces what an earlier
  one set: pressed wins over hover, and disabled wins over all.
- On a checked widget, a hovered or pressed background gives way to the checked one: a chosen row stays chosen
  while the pointer is over it.
- `focused` shows only when the focus came from the keyboard (`f.focusVisible()`). A click's focus doesn't show it,
  as CSS's `:focus-visible`. Text fields and comboboxes are the exception: their focused look shows however they
  were focused.
- `pressed` shows only while the button is held over the widget. Dragging off drops the look.
- No state can hide the focus ring: while focused the box is opaque, and an outline under 1 px is drawn 2 px.
- A paint with no hover or pressed variant still shows the theme's hover, fading in over it, so every control still
  answers the pointer.

## Cards

A panel with an id and a style with a `hover` variant is a card. It takes its hover look while the pointer is over
it or over any of its own controls, and while the keyboard's focus is inside it. A card takes no click and is no Tab
stop: its buttons do the work. Around any other widgets, `f.beginWithin(id, rect)` and `f.endWithin()` make a card
by hand.

## Transforms

`Style.transform` (`Style.Transform`) scales, skews, turns (`rotate`, degrees clockwise) and moves (`translate`,
logical px) the widget about an `origin` (fractions of the box, the middle by default), in that order. A transform is
paint only, as in CSS: the layout and the room the widget takes stay the same.

- **A style's own transform** moves input with what's drawn. A tilted button is clicked where it's drawn, and screen
  readers get the box it's drawn in.
- **A state's transform** is only drawn: the widget is still hit where it's laid out. A card lifted on hover can't
  slide out from under the pointer, and a screen reader's click still lands.

Any part of a frame can be drawn through a transform with `f.pushTransform(t)` and `f.popTransform()`, where
`zui.transform.matrixAt(style_transform, rect, f.scale)` makes `t`. Widgets built between are hit where they're
drawn, and their nodes' bounds are what's drawn. A transform that can't be drawn through (not finite, flat,
stretching too far) draws nothing, and its widgets take no pointer but stay Tab stops. Popups opened inside aren't
turned. PDF export keeps what's inside as vectors and text.

Widgets that work out a place from the pointer (a text caret, a slider's value, a divider, a scrollbar, a table's
column edge, a PDF's selection) read it in layout space, so they follow a transform too. An app's own widget does the
same with `f.layoutPoint(p)`: a window point (an event's, `f.pointer`) through the inverses of the transforms open
around it that move input, null under one that can't be drawn through, where nothing takes the pointer.

## Transitions

`Style.transition` (`Style.Transition`) eases the look between states and changes, along one `curve`
(`zui.animate.Curve`, GNOME's 200 ms ease-out by default). Each kind of property can be turned off: `colors`,
`paints`, `radius`, `shadows`, `transform`, `opacity`.

- **What eases:** token colours (in linear light), the radius, gradients stop by stop, a border's widths and paint,
  shadows (paired by their place in the list, a missing one transparent), the transform's parts and the opacity. A
  paint that comes or goes fades from or to transparent. A new look picked midway starts from what is drawn now.
- **What switches at once:** paints of different kinds or numbers of stops, a border that comes or goes, the focus
  outline, and every property the transition turns off.
- A transition lasts at most 10 seconds (`max_transition_ms`).
- Under reduced motion, on a widget's first build and once settled, the look is there at once and no frames are
  asked. Transitions change only what's drawn, never input.

## Frosted glass

`Style.backdrop` (`Style.Backdrop`) blurs what lies behind the box (`blur`, logical px, at most 32), and changes
its saturation and brightness (`saturate`, `brightness`; 1 leaves them as they are), as CSS's `backdrop-filter`.
Panels, dialogs, toolbars and popups drawn in the window take it.

- It shows only through a translucent `background`. An opaque paint covers it.
- A popup on a surface of its own has nothing of the window behind it, so it stays opaque.
- High contrast leaves it out.
- PDF export and printing leave it out too.

A frosted area is redrawn whole when anything behind it changes, so a large blur over moving content costs frames.

## Line height

`Style.line_height` (and `Theme.line_height`) sets how far apart lines of text are, as a multiple of the text size,
as CSS's unitless `line-height`. Null keeps the font's own line. Like other tokens, a panel's or a pushed style's
holds for everything inside it.

- Wrapped labels, rich labels and text areas follow it. One-line labels and controls' labels keep the font's line.
- The extra space is split half above and half below each line (CSS's half-leading), lines on whole pixels.
- A line is never shorter than its glyphs, so lines never overlap. Values are held to 100.
- In a text area, carets, selections, Up and Down, hit testing and the gutter's numbers follow it.

## The style audit

zui's [contrast audit](/guide/themes#making-a-theme-pack) checks theme tokens. `Theme.auditStyle(style, use, buf)`
checks a style's own look as a widget draws it, and in debug builds widgets run it and warn of each finding once:

- the widget's text on each paint at 4.5:1 (7:1 at AAA), and its marks, its border on what's beneath and its focus
  ring at 3:1 (4.5:1);
- the style's own look and every look its states make, alone and together (checked and hovered, hovered and
  focused...), except disabled, which WCAG exempts;
- a gradient by its least contrasting stop, a translucent paint over what lies beneath (`StyleUse.beneath`), and a
  state's opacity as the box drawn over what's beneath;
- with a backdrop, anything may be behind the glass: its paint is read over black and over white;
- `StyleUse.checked_mark`: a checked variant whose background is the mark (a chosen segment's fill in the accent's
  place) is read against the paint it replaces.

`zui.Styles.audit` runs the same checks on a [styles file](/guide/styles-as-data) as it loads: each style's
paints and the looks its states make, not only its colour tokens.

`zui.testing.audit` checks a drawn frame, and text in a faded group is read at the opacity it's drawn at.

## Composing styles in code

A `zui.Style` is a plain value, so styles compose the way Zig values do, with no file needed. To make one from
another, copy it and change what differs:

```zig
const card: zui.Style = .{
    .radius = 12,
    .background = .{ .solid = .hex(0x1e1e2e) },
    .border = .{ .width = 1, .paint = .{ .solid = .hex(0x313244) } },
    .shadows = &.{.{ .y = 4, .blur = 12, .color = .hexa(0x00000033) }},
};

const card_alert: zui.Style = blk: {
    var s = card; // card's every field
    s.border = .{ .width = 2, .paint = .{ .solid = .hex(0xf38ba8) } };
    s.states.hover = .{ .background = .{ .solid = .hex(0x313244) } };
    break :blk s;
};
```

A field left `null` (or `shadows` empty) is one the style doesn't set. Styles made at run time, from the app's
settings say, are built the same way.

To style a region rather than one widget, push a style before its widgets and pop it after. Pushes nest, each laid
over the theme the one around it made:

```zig
try f.pushStyle(.{ .radius = 4, .text_size = 13 }); // compact
defer f.pop();
try f.pushStyle(.{ .colors = .{ .accent = .hex(0xf38ba8) } }); // compact and pink
defer f.pop();
_ = try w.button(f, @src(), rect, "Delete", .{ .style = card_alert });
```

What reaches the widgets inside is the theme's part of a style: `colors`, `radius`, `padding`, `text_size`,
`control_height` and `line_height`, from `pushStyle` or from a container's `.style` (a panel's, a list's), until its
end. The look (`background`, `border`, `shadows`, `outline`, `states`, `transform`, `transition`, `backdrop`) is drawn
by the widget given the style alone: share one by naming the same `const`, as `card` above.

`f.style("card")` and the builder's `.style_name` look a name up in `ui.styles`, a set made from a
[styles file](/guide/styles-as-data); without one, name your Zig constants, which the compiler checks.

## Limits

- One curve for every property in a transition: no per-property durations or delays.
- Things fade in, never out: a popup is gone the frame it closes.
- A backdrop inside a group of its own (a popup fading in, a box at an opacity under 1) shows what's beneath
  unblurred while that group lasts.
- Blurs in a turned group aren't turned with it, and a filter draws on one thread.
- A style's look is per widget: no selectors, and no cascade from one named style to another.

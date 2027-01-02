---
title: "Styles as data"
description: "A theme and named styles in a ZON file read at run time: the file's format, what Styles.load refuses and how it says where, following the file live with LiveStyles, naming styles from widgets and screens, and files that read in both themes."
group: "Start"
order: 20
---

# Styles as data

A [style](/how-it-works/reference/styling) is a Zig value, but it doesn't have to be written in Zig. `zui.Styles` reads a theme
and named styles from a ZON file at run time, so a look can change without building the app again: a designer's
file, or one an app ships beside itself. In a Debug build, `zui.LiveStyles` reads the file again each time it's
saved, and the window follows.

| Its own theme | High contrast |
|---|---|
| ![The showcase example in the dark theme its file brings: two cards with gradient backgrounds and shadows, each with a gradient button; a tilted button, a dimmed Unavailable button and a Day, Week, Month segmented control; a frosted panel over a pink-to-blue radial gradient](/examples/showcase.png) | ![The same screen in high contrast: paints, shadows and the blur left out, black behind, bright edges](/examples/showcase_hc.png) |

The [showcase example](/guide/examples#showcase) is a screen whose whole look comes from one such file.

## The file

```zig
// look.zon
.{
    .styles = .{
        .card = .{
            .radius = 12,
            .background = .{ .linear = .{ .angle = 160, .stops = .{
                .{ .offset = 0, .color = "#89b4fa33" },
                .{ .offset = 1, .color = "#cba6f726" },
            } } },
            .shadows = .{.{ .y = 4, .blur = 12, .color = "#00000033" }},
            .states = .{ .hover = .{ .transform = .{ .translate = .{ 0, -3 } } } },
        },
        .primary = .{
            .radius = 18,
            .states = .{ .pressed = .{ .transform = .{ .scale = .{ 0.96, 0.96 } } } },
        },
    },
}
```

- The file holds `Style`'s fields as ZON, spelled as in Zig, with colours as strings: `"#rgb"`, `"#rrggbb"`,
  `"#rrggbbaa"`, `"oklch(0.7 0.15 270)"` or `"oklab(0.7 -0.05 0.1)"` (an alpha after ` / `), or a token's name,
  `"$brand"`. A style names only what it sets.
- `.theme` is optional. When there, it's laid over a preset ([#1158](https://github.com/forinda/z-ui/issues/1158)):
  `.base = .light` (the default) or `.dark`, and only the fields that differ from it. Frames then draw with it in
  place of `ui.theme`, and high contrast is made from it. `write` writes back only what differs from its preset.
- A style's `padding` is the widget's own inside (a card of padding 0 reaches its edge); the theme's spacing inside
  stays as it is.
- `.styles` is optional too: up to 256 styles, each named with 1 to 64 letters, digits and underscores, not starting
  with a digit.
- `Styles.write` writes the set back compact, fields at their defaults left out. A file `write` made reads back to
  the same bytes.

## Colours in OKLCH

OKLCH writes a colour as lightness (0 to 1), chroma (how vivid, about 0 to 0.4) and hue (degrees)
([#1150](https://github.com/forinda/z-ui/issues/1150)). Unlike hex, equal steps in lightness look equal, so a
palette of one hue at several lightnesses is easy to write and to keep readable. A colour past what the screen shows
is brought in by lowering its chroma, keeping its hue and lightness. A gradient with `.space = .oklab` mixes its stops
in OKLab, which keeps blue to yellow from passing through grey. In code: `Color.toOklch`, `fromOklch`, `mixOklab`,
`lightened`.

## Tokens

`.tokens` names colours once and uses them anywhere a colour goes ([#1152](https://github.com/forinda/z-ui/issues/1152)):

```zig
.{
    .tokens = .{ .brand = "oklch(0.6 0.16 270)", .tint = "oklch(0.6 0.16 270 / 0.2)" },
    .styles = .{
        .primary = .{ .border = .{ .width = 1, .paint = .{ .solid = "$brand" } } },
    },
}
```

Tokens are resolved when the file loads; a name with no token is `InvalidStyle`.

## Composing by name

`f.style("card raised")` (and `.style_name = "card raised"`) lays `raised` over `card`: what the later style sets
wins, records such as borders and state looks are merged field by field, lists such as shadows are replaced. So a
file keeps small styles and a widget combines them.

## A default per kind

`.kinds` gives every builder node of a kind a style to start from:

```zig
.kinds = .{ .button = .{ .radius = 18 } },
```

A button then has radius 18 unless its own `style_name` says otherwise; its style is laid over the kind's.

## Layers, conic paint and group looks

- **`.layers`**: up to 4 paints over the `background`, the first lowest: the other way round from CSS's several backgrounds, whose first is on top
  ([#1156](https://github.com/forinda/z-ui/issues/1156)). A tint over the theme's surface, a gradient over that.
- **`.conic`**: a paint of stops round a centre, from `angle` degrees (0 is up), as CSS's `conic-gradient`. A
  ring's border, a colour wheel.
- **`.opacity`**: the whole box's opacity before any state's.
- **`group_hover`, `group_focus`**: looks a widget takes while the builder node marked `.group` around it is hovered
  or holds the keyboard's focus ([#1154](https://github.com/forinda/z-ui/issues/1154)).
- In code, `Style.elevation(level)` gives two shadows per level (1 to 5), `Style.concentric(outer, inset)` the radius
  of something inset in a rounded box, and `Frame.hairline` one device pixel.

## Loading it

```zig
var problem: zui.styles.Problem = .{};
defer problem.deinit();
var look = zui.Styles.load(gpa, bytes, &problem) catch |err| {
    std.log.err("{t}: {f}", .{ err, problem.fmt("look.zon") }); // look.zon:4:22: error: ...
    return err;
};
defer look.deinit();
ui.styles = &look;
```

The file is untrusted, so `Styles.load` refuses, never crashes on:

| Error | When |
|---|---|
| `TooLarge` | past 256 KiB, a paint of more than 8 stops or more than 4 shadows |
| `TooDeep` | braces nested past 16 |
| `TooMany` | more than 256 styles |
| `Malformed` | anything ZON doesn't have |
| `InvalidStyle` | a value out of bounds: a number not finite or past ±1,000,000, a scale past 16, a backdrop blur outside 0 to 32, an opacity outside 0 to 1, a `focused` outline under 1 px wide (the focus wouldn't show), a colour that isn't one, a bad style name |
| `ParseZon` | what ZON couldn't read as a style |

`problem`, when given, says what and where: `problem.fmt(path)` writes `path:line:column: error: ...` lines, out of
range values named by their place in the file (`card.states.hover.border.width`). What loads is audited for
contrast (`Styles.audit`: the theme's pairs, each style's colours as the theme they make, then its paints and the
looks its states make, as [the style audit](/how-it-works/reference/styling#the-style-audit) reads them) and its findings are warned
of with the style's name, the first 8 KiB of them: a file with many failing styles may have some left unwarned. For
every finding, call `look.audit(writer)` with a writer of your own. Widgets drawing a style check it again in debug
builds, for what they know of where it's used.

## Naming styles

`ui.styles` is borrowed: keep the set alive while the app runs. A frame finds a style by name with `f.style("card")`,
null when there's none of that name (warned of once a name, in debug builds):

```zig
if (try w.button(f, @src(), rect, "Open", .{ .style = f.style("primary") orelse .{} })) open();
```

In a [builder](/guide/building-screens) chain or a screen file, `style_name` does the same on every kind that takes
a style:

```zig
ui.panel("Ocean").set(.style_name, "card").mount(.{
    ui.button("Open").set(.style_name, "primary").on(.click, .opened),
}),
```

```zig
.{ .panel = .{ .title = "Ocean", .style_name = "card", .children = .{
    .{ .button = .{ .text = "Open", .style_name = "primary", .on_click = .opened } },
} } },
```

A builder panel with a hover look gets an id from its place in the tree, so it's a [card](/how-it-works/reference/styling#cards).
An unknown name draws the widget unstyled.

## Following the file live

```zig
var live: zui.LiveStyles = try .init(gpa, "ui/look.zon");
defer live.deinit();

// in the build function, after the app's widgets:
try live.show(f);
```

`LiveStyles` looks at the file's size and modification time every 500 ms while it's shown, reads it again when it
changed, and puts what it read in `ui.styles`, from the next frame on. Call `show` after the app's own widgets: when
a save doesn't load, it keeps the last good set and draws an error bar over the top of the window, with the first
`path:line:column` line, until the file loads again. A failure right after a good load is shown only once a second
look 50 ms later agrees, so an editor caught halfway through a save doesn't flash an error. Ship the file built in
(`@embedFile` and `Styles.load`) and follow it live only in Debug builds, as the showcase does.

## Reading in both themes

A style's paint sits under the theme's text, and the theme may be dark or light, by the desktop's choice. Three ways
keep a file readable in both:

- **Translucent paints.** Tints such as `"#89b4fa33"` over the theme's surface: the theme's text reads on them in a
  dark theme and a light one, and the audit checks them over both presets.
- **Opaque paints with their own text.** A solid background and a `colors.text` that reads on it: the theme's
  colours don't come into it.
- **A theme in the file.** With `.theme`, the file picks the background and text its paints are read against, and
  the app no longer follows the desktop's light or dark.

The gallery example's file brings no theme: every paint under text is a translucent tint, and it reads in dark,
light and high contrast. The showcase's file brings the dark theme. A frosted panel's text has to read over whatever the glass shows, black
or white, so a glass style's text and tint belong to one scheme. A file used in both schemes would need colours per
scheme, which styles don't have yet.

High contrast drops paints, shadows and backdrops whichever way the file is written.

## Limits

- No selectors and no cascade: styles are composed where they're named (`"card raised"`), not inherited.
- `Frame.style` scans the names: fine for a few hundred styles, not for many lookups a frame.
- `LiveStyles` draws its error bar over the app's window rather than laying it out above it, and only while a file
  doesn't load.
- No colours per scheme: a file reads in both dark and light through translucent tints or paints with their own
  text, and a glass style's
  text and tint belong to one scheme, so a file with frosted glass brings its theme.

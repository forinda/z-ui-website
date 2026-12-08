---
title: "Icons"
description: "Vector icons in a zui app: the bundled Lucide set, an app's own icons from any Iconify set or folder of SVGs, generated into Zig at build time or loaded at run time, and how they are drawn."
group: "Start"
order: 5
---

# Icons

zui draws icons as vector paths, sharp at any size and scale. It bundles [Lucide](https://lucide.dev) (ISC, 2,275
icons and 251 aliases). An app brings its own icons two ways: an [Iconify](https://iconify.design) JSON file or a
folder of SVG files turned into Zig when the app is built, or SVG loaded while it runs, such as an icon theme a user
installed. Both give the same `zui.Icon`, drawn the same way. zui never fetches icons from the network.

::: warning Not in a release yet
Vector icons are on main, not in a release yet: follow main to use them.
:::

## Drawing one

```zig
const zui = @import("zui");
const lucide = zui.icons.lucide;

try zui.widgets.icon(f, rect, lucide.folder_open, .{ .label = "Open" });
try zui.widgets.icon(f, rect, lucide.house, .{ .size = 16, .color = f.theme.colors.accent, .weight = 0.75 });
_ = try zui.widgets.iconButton(f, @src(), rect, lucide.plus, "Add", .{});
```

- **Names** are Lucide's with `-` as `_`: `folder-open` is `lucide.folder_open`, `trash-2` is `lucide.trash_2`.
  Aliases are there too (`lucide.home` is `lucide.house`).
- **Size:** the icon fills the rectangle's height unless `size` (logical pixels) says otherwise, centred, its top left
  corner on a whole pixel so Lucide's lines stay crisp at 16, 20 and 24 px.
- **Colour:** what the SVG paints with `currentColor` takes the theme's text colour, or `color`; shapes with their
  own colours keep them.
- **Weight:** strokes scale with the icon; `weight` multiplies them (`0.75` thinner, `1.5` bolder).
- **Meaning:** an icon with a `label` is an image to screen readers; one without is decoration, beside text that says
  what it is.

`icon` still takes a code point for icon fonts and symbols in the frame's fonts:
`zui.widgets.icon(f, rect, 0x2605, .{})` draws ★.

## Your own icons

An icon is a `zui.Icon` value, wherever it came from. Which icon goes with what (a file type, a command, a document
kind) is the app's own table: zui doesn't map names to icons beyond a set's declarations.

### At build time

For icons the app ships. Vendor the set's file in your repository (Iconify publishes 150+ sets as JSON in
[iconify/icon-sets](https://github.com/iconify/icon-sets/tree/master/json)) or keep a folder of SVG files, and
generate a module from it in `build.zig`:

```zig
const zui_dep = b.dependency("z_ui", .{ .target = target, .optimize = optimize });
const mdi = @import("z_ui").iconSet(b, zui_dep, .{ .iconify = b.path("icons/mdi.json") });
const mine = @import("z_ui").iconSet(b, zui_dep, .{ .svg_dir = b.path("icons/app") });
exe.root_module.addImport("mdi", mdi);
exe.root_module.addImport("app_icons", mine);
```

Then `@import("mdi").home` or `@import("app_icons").star` (from `icons/app/star.svg`) is a `zui.Icon` like Lucide's.
The generator prints the set's license and any icon it skipped when it runs. Only the icons the app names end up in
its binary. For a folder, every `.svg` in it is an input of the build: editing one, adding one or removing one
generates the module again. (A folder another build step makes can't be listed beforehand, so its module is
generated on every build.)

### At run time

For icons that exist only while the app runs: an icon theme the user installed (a folder of SVGs, coloured, mapped
by file type), an office app's icon packs. Parse each icon once and keep it:

```zig
var why: []const u8 = "";
var ts = zui.icons.fromSvg(gpa, svg_bytes, .{ .why = &why }) catch |err| {
    std.log.warn("icon skipped: {s} ({s})", .{ @errorName(err), why });
    return;
};
defer ts.deinit();
// Later, every frame:
try zui.widgets.icon(f, rect, ts.icon, .{ .label = "TypeScript file" });

var gear = try zui.icons.fromIconify(gpa, set_json, "gear", .{}); // one entry (or alias) of a set
defer gear.deinit();
```

The same rules apply as at build time: `currentColor` takes the theme's colour, other colours are kept (a
multi-coloured file icon stays multi-coloured), and the icon scales from its viewBox. The bytes are untrusted:
`media.svg`'s budgets cap what a file can make, a malformed file is `error.Malformed`, too big `error.TooLarge`, and
one using what icons can't draw is `error.Unsupported`, with the reason in `why`. Nothing panics. The budgets cap the
icon's SVG, not the set: `fromIconify` parses the whole JSON set on every call, so limit the size of a set you
didn't make before you pass it in.

::: warning Licenses
Each set has its own license: MIT, ISC, Apache-2.0, CC BY, some GPL. zui bundles only Lucide, whose notice is in
the notices zui gives apps to ship (`licenses/lucide.txt`). A set you add is yours to credit: the generated file's
header names its license when the set gives one. A folder of SVGs has none in its header, and an Iconify set may
give none ("no license given"): check the source.
:::

## How it works

A generator, `tools/gen_icons.zig`, reads the set at build time. Each icon's SVG body goes in an `<svg>` with the
set's grid (24 × 24 for Lucide) and is parsed by zui's own SVG reader, twice: once with `currentColor` black, once
white. A shape whose colour changed is tinted when drawn; the rest keep their colours. Each shape is written as
compact path data on the grid (`M`, `L`, `Q`, `C`, `Z` in absolute coordinates, rounded to a thousandth) with its fill
rule, stroke and transform. Stroke widths, miter limits, dashes and transform coefficients are written exactly, not
rounded: a tiny scale or a hairline stroke under a big transform keeps its size. One `pub const` per icon. Iconify's
aliases become declarations naming their icon, following a chain of up to 8 aliases; its rotations and flips are
applied. The set's name, author, license and source go in the generated file's `//!` header on one line each: line
breaks and other control characters in them become spaces.

Zig compiles only the declarations a program uses, so an app naming one Lucide icon builds to the same binary, byte
for byte, as one built against a set holding only that icon; zui's tests check it. The bundled Lucide file is
generated the same way from a vendored copy of Iconify's `lucide.json` (`zig build icons` regenerates it).

A run-time icon goes through the same steps in the app (`zui.icons.fromSvg`), giving the same shapes in memory
instead of in a Zig file.

When an icon is drawn, its path data is decoded once and kept while frames draw it, then added to the frame's draw
list as vector paths, scaled from the grid to the size asked, and rasterized by the
[renderer](/how-it-works/renderer) like any path.

## Limits

- Icons using what zui's SVG reader leaves out (masks, filters, text, images, patterns, markers) or what an icon
  can't hold (gradients, group opacity, clip paths) are skipped, never half drawn; the generator says which. A clip
  path, mask, filter or marker counts wherever it is set: as an attribute, in a `style` attribute or in a `<style>`
  sheet. Group opacity and clip paths are refused even in a group past `media.svg`'s group budget, which the reader
  drops and folds into its shapes (`svg.Document.folded`): folded, overlapping shapes would show through. All of
  Lucide is drawn.
- An alias chain longer than 8 steps leads nowhere: `fromIconify` gives `error.NotFound` and the generator skips the
  alias out.
- An icon's outline is decoded once, but its paths are rasterized on every render that redraws them, not cached as
  masks the way glyphs are.
- `fromIconify` reads the whole set on every call; to load many icons of a big set, keep them as SVG files or
  generate the set at build time.
- Toolbars, segmented controls and actions don't show icons yet; an action's icon is a name.
- Only static icons: no animated or multi-colour layers beyond the shapes' own colours.

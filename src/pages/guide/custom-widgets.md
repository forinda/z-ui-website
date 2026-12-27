---
title: "Custom widgets"
description: "Widgets of your own, built from scratch on the pieces zui's widgets use: an id, input, a node for screen readers, drawing in the theme's colors, focus, motion. A rotary knob, a color wheel and a bar chart, tested and audited."
group: "Start"
order: 19
---

# Custom widgets

zui doesn't try to ship every widget an app could want. It ships the pieces its own widgets are made of, and an app
builds the rest on them: a knob, a fader, a waveform, a timeline, a piano roll, a chart, a canvas. A widget you build
is drawn, styled, read by screen readers and tested the same way the kit's are.

A widget is a function that draws into a rect. This page walks through
[`examples/custom.zig`](https://github.com/forinda/z-ui/blob/main/examples/custom.zig)
([#1041](https://github.com/forinda/z-ui/issues/1041)), `zig build custom`. It has three widgets:

- `knob`, a rotary control: a control that takes input;
- `colorWheel`, a color wheel as in paint programs: a picker drawn from pixels it makes;
- `bars`, a bar chart: data drawn, with hover.

![A volume knob at 40% with a Reset button, a color wheel with its pick, and a week of plays as a bar chart](/examples/custom.png)

## The shape of a widget

```zig
pub fn knob(f: *zui.Ui.Frame, comptime src: std.builtin.SourceLocation, key: u64, rect: Rect,
    name: []const u8, value: *f32, min: f32, max: f32, step: f32) !bool
```

- **It takes the frame.** `f` holds everything the widget works with: the events, the theme, the scale, the draw
  list.
- **It takes `@src()` and a key.** The caller's place in the source gives the widget an id that is the same every
  frame. The key tells apart widgets made by the same line: 0 for one knob, the index in a loop.
- **It takes a rect.** That's where it goes, in pixels. Layout decides it; the widget only draws in it.
- **The app owns the value.** The widget reads it and writes it back when it changes, and returns whether it did.
  Nothing is retained: the app's data is the truth, and the screen is drawn from it every frame.

## 1. An id

```zig
const id = f.id(src, key);
```

The key is the widget's own argument, passed on: knobs made in a loop each pass their index, so each keeps its own
state, focus and hover. All of those are kept by id.

## 2. Input

```zig
const i = try f.interact(id, rect, .{ .click = true, .focus = true, .scroll = true });
```

`interact` registers the widget's region and says what it heard. The `Sense` says what the widget takes:

- `click` for presses and hover;
- `focus` for a Tab stop and keys;
- `scroll` for the wheel.

The `Interaction` it returns has these fields:

- `hovered`;
- `pressed`, with its place in `pressed_at`;
- `active` while the press is held;
- `clicked`;
- `focused`.

A region missing a sense lets that input pass to what's beneath it.

**Every change lands on a stop and inside the range at once.** Then two keys in one frame do what they would in two
frames:

```zig
fn stop(x: f32, lo: f32, hi: f32, by: f32) f32 {
    return std.math.clamp(lo + @round((x - lo) / by) * by, lo, hi);
}
```

The stops count from `min`, so a knob of 3 to 11 by 4 stops at 3, 7 and 11.

**State between frames** comes from `f.state(T, id)`, a value of your type kept as long as the widget is built.
The knob keeps where a drag began and whether it's still held:

```zig
const drag = try f.state(Drag, id);
if (i.pressed) drag.* = .{ .x = i.pressed_at.x, .y = i.pressed_at.y, .from = v, .held = true };
if (drag.held) {
    if (f.pointer) |p| {
        const moved = (p.x - drag.x) - (p.y - drag.y);
        v = stop(drag.from + moved / (200 * f.scale) * (max - min), min, max, step);
    }
    if (!i.active) drag.held = false;
}
```

`i.active` is false in the frame that hears the release, and a press, a move and a release can all arrive in one
frame. Following the drag until the frame that hears the release takes the pointer's last place, where it was let go.

**The wheel** over the widget, with its source and modifiers (so Ctrl+wheel can mean zoom):

```zig
for (try f.scrolled(id)) |s| {
    v = stop(v - if (s.steps_y != 0) s.steps_y * step else s.y / (20 * f.scale) * step, min, max, step);
}
```

**Keys** come from the frame's events. `widgets.sentTo` says whether event `n` went to this widget, which is the
focused one when it came. That keeps two key presses in one frame in order, even when the focus moved between them:

```zig
for (f.events, 0..) |e, n| if (e == .key and e.key.pressed and w.sentTo(f, n, id, i)) {
    v = switch (e.key.sym) {
        .right, .up => stop(v + step, min, max, step),
        .left, .down => stop(v - step, min, max, step),
        .page_up => stop(v + 10 * step, min, max, step),
        .page_down => stop(v - 10 * step, min, max, step),
        .home => min, // the ends themselves, a stop or not
        .end => max,
        else => continue,
    };
};
```

These are WAI-ARIA's slider keys. Follow the pattern for the role your widget plays.

**A screen reader** can set a value too:

```zig
if (f.requestedValue(id)) |want| v = stop(@floatCast(want), min, max, step);
```

## 3. A node for screen readers

```zig
try f.describe(.{
    .id = id,
    .role = .slider,
    .label = name,
    .value = try std.fmt.allocPrint(f.arena, "{d}", .{v}),
    .bounds = rect,
    .range = .{ .min = min, .max = max, .value = v, .step = step },
});
```

What a widget is goes in its node: a role, a label, a value, states (`disabled`, `checked`, `expanded`...) and a
range. Screen readers read it over AT-SPI, the audit checks it, and tests find widgets by it. Pick the role that says
how the widget behaves, not how it looks: a knob behaves as a slider.

Something that only shows data is a picture. The chart is one `image` node, described by every value:

```zig
try f.describe(.{ .id = id, .role = .image, .label = name, .bounds = rect });
try f.describeBy(id, words.items); // "Mon 3, Tue 5, Wed 2, ..."
```

Strings that last only for the frame go in `f.arena`. It's freed when the next frame begins.

## 4. Drawing

Drawing is commands added to the frame's draw list with `f.draw`:

- `rect`, with rounded corners;
- `border`;
- `shadow`;
- `line`;
- `path`: lines and curves, filled or stroked, in solid paint or linear and radial gradients, with dashes, joins and
  caps;
- `image`;
- glyphs;
- clips;
- groups with opacity, masks, blend modes and filters.

Helpers draw common shapes: `widgets.ellipse`, `widgets.icon`, `widgets.label`, `widgets.image`. Sizes are pixels,
so multiply logical sizes by `f.scale`.

The knob's arc is a stroked path. Its points go in the frame's arena, because the list borrows them until it's
drawn:

```zig
try f.draw(.{ .path = .{
    .segments = segs,
    .paint = .{ .solid = color },
    .stroke = .{ .width = width, .cap = .round, .join = .round },
} });
```

**Colors come from the theme**, `f.theme.colors`, never from hex values in the widget. Then the widget reads right
in dark, light and high contrast, and follows the desktop's accent:

```zig
try arc(f, cx, cy, arc_r, 0, 1, thick, c.control); // the track
try arc(f, cx, cy, arc_r, 0, t, thick, c.accent);  // turned so far
```

The chart lights the bar under the pointer and draws its value above it. It finds the bar from `f.pointer` while
`i.hovered`. It draws the day names with `widgets.label`, which gives each a label node too.

## A color wheel

The wheel shows a widget that makes its own pixels. Hue goes round the ring, with red at the top. Saturation goes
from the grey middle out to the edge. The value it edits is a `zui.Hsv`.

**Input** works like the knob's. A press or a drag picks the color under the pointer: its angle from the middle is
the hue, and its distance is the saturation:

```zig
if (at) |p| {
    const dx = p.x - cx;
    const dy = p.y - cy;
    h = @mod(std.math.radiansToDegrees(std.math.atan2(dx, -dy)), 360);
    sat = @min(1, @sqrt(dx * dx + dy * dy) / radius);
}
```

Focused, Left and Right turn the hue 5° (Page Up and Page Down 30°). Up and Down move the saturation 5%.

**The disc** is one pixel per screen pixel, made in the frame's arena and handed to the draw list as an image.
Pixels are premultiplied ARGB. The edge pixels are covered by how much of each lies inside the circle, so the edge
is smooth:

```zig
const pixels = try f.arena.alloc(u32, n * n);
for (0..n) |y| for (0..n) |x| {
    // dx, dy from the middle; d its distance
    const cover = std.math.clamp(radius - d + 0.5, 0, 1);
    const c = zui.Color.fromHsv(.{ .h = angle_in_degrees, .s = @min(1, d / radius), .v = 1 }, 255);
    pixels[y * n + x] = alpha << 24 | red << 16 | green << 8 | blue; // each times `cover`
};
try f.draw(.{ .image = .{ .bounds = face, .pixel_width = n, .pixel_height = n, .pixels = pixels } });
```

The pick is a ring in the theme's text color around the chosen color, drawn with `widgets.ellipse`.

**To a screen reader** the wheel is one slider. Its range is the hue, and its value says both parts:

```zig
.value = try std.fmt.allocPrint(f.arena, "hue {d}°, saturation {d}%", .{ h, @round(sat * 100) }),
.range = .{ .min = 0, .max = 359, .value = h, .step = 5 },
```

zui's own color picker goes further: its area is two sliders, Saturation and Brightness, over one region with one Tab
stop. Choose by how people will use yours.

## 5. Focus and motion

```zig
if (i.focused) try w.focusRing(f, face, side / 2);
```

`widgets.focusRing` draws zui's ring, and only once the keyboard is in use. A press with the mouse doesn't show it.
`focusEdge` draws a text control's focused edge.

Motion uses the kit's transitions. Each jumps under reduced motion and asks for frames only while it moves:

- `widgets.hoverFill(f, id, i)`: the theme's control color fading to its hover color under the pointer. The knob's
  dial uses it.
- `widgets.transition(f, key, on)`: 0..1 following a bool.
- `widgets.glide(f, key, target)`: a value sliding to its target.
- `widgets.appear(f, key)`: 0 to 1 from the first frame something shows.
- `f.animate(key, target, curve)`: any curve or spring, for anything else.

## 6. On a screen

The builder places a widget of your own with `custom`. It calls your function at the node's laid-out rect, with a
context you choose, which is copied:

```zig
ui.custom(@constCast(app), drawKnob).set(.width, .fixed(96)).set(.height, .fixed(96)),
```

```zig
fn drawKnob(app: *App, f: *zui.Ui.Frame, rect: Rect) !void {
    _ = try knob(f, @src(), 0, rect, "Volume", &app.volume, 0, 100, 1);
}
```

A `custom` node is 0 × 0 unless you size it. Outside the builder, call the widget with any rect, for example one from
[`zui.layout`](/how-it-works/text-and-frames#layout).

## 7. Looks from a style

To let a widget take a look from the app's styles, push the style for its call and read the tokens:

```zig
try f.pushStyle(style);
defer f.pop();
```

This works with a `zui.Style`, or one named in a [styles file](/guide/styles-as-data) through `f.style("knob")`.

## 8. Tests

The example tests its widgets the way an app would, headless and through the tree:

```zig
const node = try find.one(.{ .role = .slider, .label = "Volume" });
zui.testing.focus(&ui, node);
zui.testing.press(&w2, .up, .{});
zui.testing.press(&w2, .page_up, .{});
try ui.run(testing.io, &w2, &app, App.build);
try testing.expectEqual(51, app.volume);
```

It also tests a drag held across frames, the mouse wheel, a pick on the color wheel, and the chart's hover. It checks goldens in dark and light at 1x
and 2x, and passes [`zui.testing.audit`](/guide/testing#accessibility-audit). The audit checks that interactive
widgets are named, that enabled controls are at least 24 × 24, that text contrasts with what's drawn under it (given
the bitmap), and that Tab moves in a sensible order. It doesn't check everything a screen reader user meets: see
[Testing](/guide/testing#accessibility-audit) for its rules and limits.

## Sharing widgets as a package

A set of widgets can ship as a Zig package of its own, such as a chart pack or a knob pack. Zig has no peer
dependencies. Instead, the package's module imports `zui` and leaves that import to the app, which passes in its own
zui. Then the app and the widgets share one copy of zui, and `zui.Ui.Frame` is one type for both.

In the package's `build.zig`, export the module without wiring zui into it:

```zig
const knobs = b.addModule("knobs", .{ .root_source_file = b.path("src/knobs.zig") });
_ = knobs; // its `@import("zui")` is the app's to supply
```

In the app's `build.zig`, give it the app's zui:

```zig
const zui = b.dependency("z_ui", .{ .target = target, .optimize = optimize }).module("zui");
const knobs = b.dependency("knobs", .{}).module("knobs");
knobs.addImport("zui", zui);
exe.root_module.addImport("zui", zui);
exe.root_module.addImport("knobs", knobs);
```

The package can still list zui in its own `build.zig.zon` for its tests, wired into its test module only:

```zig
const tests = b.addTest(.{ .root_module = b.createModule(.{
    .root_source_file = b.path("src/knobs.zig"),
    .target = target,
    .imports = &.{.{ .name = "zui", .module = b.dependency("z_ui", .{ .target = target }).module("zui") }},
}) });
```

Two packages that each depend on zui directly share it only when they pin the same version (the same hash in
`build.zig.zon`). Two different versions are two copies, and a frame from one won't pass to widgets built on the
other: the compiler says the types differ.

## Checklist

- an id from `@src()` and a key;
- `interact` with the senses the widget takes;
- a node with the role it behaves as, its label, value and states;
- the theme's colors, sizes times `f.scale`;
- the focus ring when focused, and keys for its role;
- motion through the transitions, so reduced motion holds;
- a headless test, goldens, and the audit.

---
title: "Testing"
description: "Testing a zui app without a screen: a headless window with injected input, the semantic tree to find widgets, and golden screenshots compared pixel for pixel with zui.testing.golden."
group: "Start"
order: 10
---

# Testing

A zui app runs the same on a headless window as on a real one: frames are drawn into memory, input is injected, and
nothing needs a display. So an app's tests click, type and look at what it drew, in `zig build test`, on any machine.

## A headless window

`zui.headless.Window` takes the place of the system's window in `Ui.run`. Inject events, run, and read the result:
the app's state, the semantic tree (`ui.semantics`, what screen readers see) or the pixels (`w.bitmap()`).

```zig
test "clicking the button counts" {
    const gpa = std.testing.allocator;
    var ui = zui.Ui.init(gpa);
    defer ui.deinit();
    var sans = try zui.Font.parse(zui.fonts.sans);
    var faces = [_]zui.text.Face{.{ .font = &sans, .id = try ui.glyphs.addFont(sans) }};
    ui.faces = &faces;
    var app: App = .{};

    var w: zui.headless.Window = try .open(gpa, 400, 200, 1);
    defer w.close();
    try ui.run(std.testing.io, &w, &app, App.build);
    // The button, found as a screen reader finds it.
    const b = for (ui.semantics) |n| {
        if (n.role == .button) break n.bounds;
    } else return error.NoButton;
    const p: zui.Event.Point = .{ .x = b.x + b.w / 2, .y = b.y + b.h / 2 };
    w.inject(.{ .pointer_button = .{ .button = .left, .pressed = true, .x = p.x, .y = p.y } });
    w.inject(.{ .pointer_button = .{ .button = .left, .pressed = false, .x = p.x, .y = p.y } });
    try ui.run(std.testing.io, &w, &app, App.build);
    try std.testing.expectEqual(1, app.clicks);
}
```

The headless window keeps a clock that only moves when the test says (`w.advance(ms)`), so animations, blinking carets
and timers are tested without waiting. Without a desktop it decorates like KDE; `offers_decorations = false` gives
GNOME's case, where zui draws the title bar itself.

## Golden screenshots

`zui.testing.golden.expectMatchesFile` compares a frame with a reviewed PNG in your project, pixel for pixel:

```zig
try ui.run(std.testing.io, &w, &app, App.build);
try zui.testing.golden.expectMatchesFile(w.bitmap(), "goldens/main_window.png");
```

- **No golden yet:** the frame is written there (folders made) and the test fails once, so someone looks at the image
  before committing it.
- **A difference:** `main_window.actual.png` (what was drawn) and `main_window.diff.png` (the golden dimmed, the
  pixels that differ in red) are written beside it, and the test fails naming them and the first different pixel.
- **A match:** stale `.actual` and `.diff` images are removed.
- **A change on purpose:** run the tests with `ZUI_UPDATE_GOLDENS=1`; differing and missing goldens are written over
  and the tests pass. Review the images in your diff before committing.

Add `*.actual.png` and `*.diff.png` to your `.gitignore`.

The path is relative to where the tests run, so run them in your project's folder. Golden tests depend on the
environment too, so have them run every time:

```zig
const run_tests = b.addRunArtifact(tests);
run_tests.setCwd(b.path("."));
run_tests.has_side_effects = true; // ZUI_UPDATE_GOLDENS changes what they do
b.step("test", "Run the tests").dependOn(&run_tests.step);
```

**Stable across machines** when the frame is built as tests build it: the bundled fonts (`zui.fonts`), never the
system's; zui's software renderer, which gives the same pixels bit for bit whatever the number of threads. Leave the
desktop's settings out of it: a headless window has no theme, accent or font from the desktop unless the test sets
them.

`zui.png.encode` writes any `Bitmap` as a PNG, for saving frames yourself (screenshots for docs, say); `zui.png.decode`
reads one back.

zui's own tests use the same checks: see [Contributing](/guide/contributing).

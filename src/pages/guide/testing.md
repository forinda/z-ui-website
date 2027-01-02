---
title: "Testing"
description: "Testing a zui app without a screen: a headless window with injected input, the semantic tree to find widgets, and golden screenshots compared pixel for pixel with zui.testing.golden."
group: "Start"
order: 15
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

## Finding widgets

In [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#683](https://github.com/forinda/z-ui/issues/683)). `zui.testing.Finder` finds nodes as
users see them, as Compose's `onNodeWithText` or Flutter's finders do, and the actions act on them through the
headless window:

```zig
try ui.run(std.testing.io, &w1, &app, App.build);
const find: zui.testing.Finder = .of(&ui);
const save = try find.one(.{ .role = .button, .label = "Save" });

var w2: zui.headless.Window = try .open(gpa, 400, 200, 1);
defer w2.close();
zui.testing.click(&w2, save);
zui.testing.typeText(&w2, "notes.txt");
zui.testing.press(&w2, .enter, .{});
try ui.run(std.testing.io, &w2, &app, App.build);
```

- **A query** is any of `role`, `label`, `label_contains`, `name`, `description` and `state` (`.{ .focused = true }`:
  each state given must be set). `name` is the whole name `zui.testing` works out for a node: its label, the label of
  the node it's `labelled_by`, or, for a role named by its contents (a table cell, a row, a column header, a list or
  tree item, a button, a check, a radio, a toggle button, a tab, a menu item, a link, a heading, a tooltip) built
  from other widgets, the words described inside it. A name built from contents is cut at 256 bytes, on a
  character. It isn't yet what a screen reader hears: AT-SPI and UI Automation still send the label alone. So `.{ .role = .gridcell, .name = "notes.txt" }` finds the cell whose label sits on a child.
- **`one`** wants exactly one match. None or several fail, printing what was looked for and the whole tree, so the
  failure says what was there instead. **`all`** gives every match in order, and **`within(node)`** looks only
  among a node's descendants (the fields of a group, the rows of a list).
- **Actions:** `click`, `rightClick`, `doubleClick` and `hover` at a node's centre; `press(key, mods)` and `typeText`
  to whatever has the keys; `focus(&ui, node)` gives it the keys, as a screen reader does. They queue input for the
  window's next `run`.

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
  When the sizes differ there is no diff to draw: only `.actual.png` is written (a stale `.diff.png` removed), and
  the test says both sizes.
- **A match:** stale `.actual` and `.diff` images are removed.
- **A change on purpose:** run the tests with `ZUI_UPDATE_GOLDENS=1`; differing and missing goldens are written over
  and the tests pass. Review the images in your diff before committing.

Add `*.actual.png` and `*.diff.png` to your `.gitignore`.

The path is relative to where the tests run, so run them in your project's folder. Golden tests depend on the
environment too, so have them run every time. In the `build.zig` of [Getting started](/guide/getting-started), after
the executable:

```zig
const tests = b.addTest(.{ .root_module = b.createModule(.{
    .root_source_file = b.path("src/main.zig"),
    .target = target,
    .optimize = optimize,
    .imports = &.{.{ .name = "zui", .module = zui }},
}) });
const run_tests = b.addRunArtifact(tests);
run_tests.setCwd(b.path("."));
run_tests.has_side_effects = true; // ZUI_UPDATE_GOLDENS changes what they do
b.step("test", "Run the tests").dependOn(&run_tests.step);
```

**Stable across machines** when the frame is built as tests build it: the bundled fonts (`zui.fonts`), never the
system's; zui's software renderer, which gives the same pixels bit for bit whatever the number of threads. Leave the
desktop's settings out of it: a headless window has no theme, accent or font from the desktop unless the test sets
them.

`zui.png.encode(gpa, bitmap)` turns any `Bitmap` into PNG bytes, for saving frames yourself (screenshots for docs,
say): it returns them allocated, the caller writes them to a file and frees them. `zui.png.decode(gpa, bytes)` reads
PNG bytes back into an image the caller frees (`deinit`); reading the file is the caller's too.

zui's own tests use the same checks: see [Contributing](/guide/contributing).

## Accessibility audit

In [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#684](https://github.com/forinda/z-ui/issues/684)). `zui.testing.audit` checks a frame
as it was built and drawn, as Flutter's `meetsGuideline` and XCUITest's `performAccessibilityAudit` do:

```zig
try ui.run(std.testing.io, &w, &app, App.build);
var findings = try zui.testing.audit(gpa, .fromUi(&ui, w.bitmap()));
defer findings.deinit();
try findings.expectAccessible(.{});
```

| Rule | WCAG 2.2 | Finds |
|---|---|---|
| `name` | 4.1.2 | a button, field, link or other interactive widget, or a list item, row or table cell, with no name: no label, and for those named by their contents nothing described inside them (the advice then is to describe what it holds) |
| `heading` | 2.4.6 | a heading with no words, its own or inside it |
| `target_size` | 2.5.8 | an enabled control under 24 × 24 logical pixels (links in text excepted) |
| `contrast` | 1.4.3 | text under 4.5:1 (3:1 when large) against the pixels drawn behind it; a disabled control's text excepted, and text under an open modal dialog (inactive) |
| `focus_order` | 2.4.3 | Tab going back up within a column |
| `hidden_focus` | 2.4.11 | a Tab stop clipped out of view or under a region that blocks it |
| `relation` | 4.1.2 | `labelled_by`, `described_by` or `controls` naming no widget |

`expectAccessible` prints each finding and fails. Its `exempt` list lets one through by rule, by label or both,
for what's below on purpose. Without a bitmap (`null`), contrast isn't checked. On a running app the debug server's
`audit` method, and the `audit` tool of `zui-mcp`, give the next frame's findings.

## Limits

- A headless window has no compositor: popups (menus, tooltips, the palette) are layers drawn inside its frame, not
  surfaces of their own, so where a desktop would place, flip or close them isn't tested here, nor anything else the
  compositor decides (focus, frame pacing, a window hidden behind another).
- Golden images are exact, pixel for pixel: a change to zui's rendering (a font, a widget's spacing) changes them, and
  `ZUI_UPDATE_GOLDENS=1` is how they're accepted again.

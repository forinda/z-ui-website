---
title: "App setup"
description: "Every switch a zui app sets at the start, in one place: zui_options in the root file (bundled fonts, the debug server), build options (locales), the Ui's fields before run (theme, contrast, motion, fonts, locale, zoom, title bar, closing), what main connects (the desktop, screen readers, one instance), environment variables, and the app's tree as text."
group: "Start"
order: 4
---

# App setup

What an app can turn on or off when it starts, in one place, with its default and the page that says more. There are
four kinds:

- switches in the root file, read when the app compiles;
- options of the build;
- the `Ui`'s fields, set before `run`;
- environment variables a user or a test sets.

## A main that sets them

```zig
const std = @import("std");
const zui = @import("zui");

// Read when the app compiles, as std_options is.
pub const zui_options: zui.Options = .{
    .bundled_sans = true,   // Inter as the widget font when the app sets no faces
    .debug_server = .auto,  // ZUI_DEBUG starts a debug server in Debug builds only
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    var ui = zui.Ui.init(gpa);
    defer ui.deinit();

    // One instance a session: a second launch hands its files over and exits.
    if (try ui.singleInstance(init.environ_map, "org.example.App", &.{}) == .handed_off) return;

    var window = try zui.Window.openFromEnv(gpa, init.environ_map, "App", null);
    defer window.close();
    try ui.connectDesktop(init.environ_map); // dark or light, accent, contrast, motion, file dialogs

    var a11y = try zui.atspi.Bridge.open(gpa, init.environ_map, "App"); // screen readers
    defer if (a11y) |*b| b.deinit();
    ui.accessibility = if (a11y) |*b| b else null;

    ui.confirm_close = true; // the app decides when its window closes (unsaved work)

    var app: App = .{};
    try ui.run(init.io, &window, &app, App.build);
}
```

Each line is optional. Without `connectDesktop` the app runs on its own settings: the dark theme, no file dialogs,
no notifications. Without a `Bridge` screen readers don't see it on Linux; on Windows each window answers them itself.

## In the root file: `zui_options`

| Field | Default | What it does | More |
|---|---|---|---|
| `bundled_sans` | `true` | Inter (about 1.2 MB) is the widget font when the app sets no `ui.faces`. Off, the fonts aren't in the binary, and text drawn with no faces logs it once. | [Fonts](/guide/fonts) |
| `debug_server` | `.auto` | When `ZUI_DEBUG` may start a debug server: `.auto` in Debug builds only, `.allow` in any build, `.never` not at all (none of it is compiled in). A server the app starts itself still runs. | [Debugging](/guide/debugging) |

## In the build

| Option | Default | What it does | More |
|---|---|---|---|
| `-Dcldr-locales=en,de-CH` | every locale | Which languages' dates and numbers are built in; the rest are left out of the binary (about 3.9 MB with all). | [Dates and times](/guide/dates-and-times) |

## The `Ui`'s fields, before `run`

Set them after `zui.Ui.init` and before `run`, or later from the app's own settings: a frame built after the change
uses it.

| Field | Default | What it does | More |
|---|---|---|---|
| `theme` | `.dark` | The theme frames are built with. | [Themes](/guide/themes) |
| `follow_system` | `true` | The theme follows the desktop's dark or light and its accent (once `connectDesktop` is called). Off keeps `theme`. | [Themes](/guide/themes) |
| `high_contrast` | `null` | `true` or `false` is the app's own setting; `null` follows the desktop. | [Themes](/guide/themes) |
| `reduced_motion` | `null` | `true` cuts animations out; `null` follows the desktop. | [Text and frames](/how-it-works/text-and-frames) |
| `focus_visible` | `.auto` | `.auto` shows focus rings once the keyboard is used; `.always` after clicks too. | [Widgets](/how-it-works/widgets) |
| `styles` | `null` | Named styles (and a theme) from a file, `zui.Styles.load`. | [Styles as data](/guide/styles-as-data) |
| `faces` | none | The fonts widgets draw with, primary first. None: the bundled sans, set by `run`. | [Fonts](/guide/fonts) |
| `locale` | from the environment | The user's language (`LC_ALL`, `LC_MESSAGES`, `LANG`), read by `run` when the app sets none. | [Dates and times](/guide/dates-and-times) |
| `direction` | `null` | `.ltr` or `.rtl`; `null` follows `locale`. | [Text and frames](/how-it-works/text-and-frames) |
| `zoom` | `1` | The main window's zoom on top of the system's scale, 0.5 to 3. | [Widgets](/how-it-works/widgets) |
| `title_bar` | `.auto` | `.auto`: the system's title bar where it draws one, zui's otherwise. `.app`: the app draws its own. | [Widgets](/how-it-works/widgets) |
| `confirm_close` | `false` | On, a close asks the app (`f.close_requested`) and the window stays until `f.closeWindow()`. | [Text and frames](/how-it-works/text-and-frames) |
| `app_id` | `""` | The app's reverse-DNS id: the debug socket's name; `singleInstance` sets it. | [Debugging](/guide/debugging) |
| `url_schemes` | none | URL schemes the app takes (`myapp:`), handed to the running instance. | [D-Bus](/how-it-works/dbus) |
| `send_environment` | `false` | A second launch hands its environment to the first too (it may hold secrets). | [D-Bus](/how-it-works/dbus) |
| `render_threads` | one per core | How many threads draw a frame. | [Renderer](/how-it-works/renderer) |

## Environment variables

| Variable | What it does | More |
|---|---|---|
| `ZUI_BACKEND` | `wayland` or `x11` forces a backend; unset, Wayland first, then X11. | [X11](/how-it-works/x11) |
| `ZUI_DEBUG` | `1` starts the debug server, where `debug_server` allows it. | [Debugging](/guide/debugging) |
| `ZUI_UPDATE_GOLDENS` | `1` makes golden tests write the images and trees they draw. | [Testing](/guide/testing) |

## The app's tree as text

Everything a frame built is in its semantic tree: each node's role, name, value, state and box. It can be written
out as text, one node a line, indented by depth:

```
heading[2] "Volume" @16,16 55x19
slider "Volume" = "40" @16,47 96x96
button "Reset" @16,184 62x25
```

- **In a test:** `zui.semantics.write(ui.semantics, &out.writer)` writes the last frame's tree;
  `zui.testing.golden.expectTextMatchesFile(text, "testdata/main.tree.txt")` keeps it as a golden, so a change to
  what the app builds shows in review. See [Testing](/guide/testing).
- **In a running app:** with `ZUI_DEBUG=1`, `zui tree` prints it, and `zui tree --json` gives it as JSON. See
  [Debugging](/guide/debugging).

---
title: "Text and frames"
description: "zui's text (Unicode segmentation, line breaking, bidirectional text, shaped runs) and its frames: the immediate-mode loop, layout, theme and the semantic tree."
group: "Layers"
order: 9
---

# Text and frames

## Text

All of zui's text handling follows the Unicode standard (version 17), with tables generated from the Unicode
Character Database. Where Unicode publishes a test file, zui passes all of it.

- **UTF-8** that never fails: invalid bytes show as U+FFFD instead of stopping the text.
- **Grapheme clusters** (UAX #29): carets and deletes move over what a reader sees as one character: an accented
  letter, a flag, a family emoji.
- **Line breaking** (UAX #14), and wrapping to a width.
- **Bidirectional text** (UAX #9): Hebrew and Arabic in visual order, mirrored brackets, carets and selections that
  stay correct where the direction changes.
- **Scripts** (UAX #24): text is cut into runs of one script, each shaped with its own script's features
  ([Scripts](/how-it-works/font-engine#scripts)).
- **Shaped runs:** text is laid out once with kerning, ligatures and font fallback, cached across frames, and then
  measured, drawn and hit-tested from the same glyphs. Spans of a run can be bold or italic
  ([Bold and italic](/how-it-works/font-engine#bold-and-italic)).
- **Case mapping and general categories** for every script.
- **Vertical text** (UAX #50): `run.shapeVertical` lays a line out top to bottom, as CSS's `vertical-rl` with
  `text-orientation: mixed`. Chinese, Japanese and Korean stand upright in the font's vertical forms (`vert`, else
  `vrt2`: the full stop in the corner, brackets turned), advanced and placed by its `vmtx` and `VORG` as HarfBuzz
  places them (checked glyph for glyph on Noto Sans CJK); Latin and digits are shaped as a horizontal run and turned
  sideways. A label takes `.vertical = true`: a column a paragraph, the first at the right. Not yet: wrapping into
  more columns, two digits set upright together (tate-chu-yoko), Mongolian.

## Frames

zui is immediate mode: the app's build function runs every frame and describes the whole UI. There is no tree of
widget objects to keep in sync with the app's data.

- **A frame** gives the build function the window's size and scale, the input events since the last frame, a
  per-frame arena (freed in one go) and the draw list.
- **The loop** builds a frame only when something changed: input, a resize, a timer, one of the app's fds, or
  `ui.wake()` or `ui.post()` from another thread. It draws only the damaged area and is paced by the compositor.
- **Widget state** (a text field's caret, a scroll offset) is kept across frames under stable IDs made from the code
  location. State a frame doesn't use is dropped.
- **Layout:** a flexbox subset of rows and columns, with padding, gap, fixed, fit, grow (by weight) and percent
  sizes, alignment, stretch and wrapping rows ([Layout](#layout)). Wrapped text sizes width first, then height.
- **Theme:** dark and light presets whose colour tokens are tested for WCAG contrast, including a style for each
  kind of code token (keyword, string, comment...) for any code view to colour with.
- **The semantic tree:** every widget says what it is (role, label, value, state, bounds). Tests, agents and, on Linux,
  [screen readers](/how-it-works/screen-readers) read it.
- **Headless:** the same app runs in a window with no screen. Frames go to memory, input is injected and time is
  stepped, which is how the tests run.

## Several windows

One app can have several windows: a settings window, an about box, a second view of a document. They share one
`Ui`, one loop and one set of fonts, caches and theme; each window has its own frames, draw list, damage, input,
keyboard focus, widget state, semantic tree and title.

```zig
// In build: called for every window, f.window_id says which.
fn build(app: *App, f: *zui.Ui.Frame) !void {
    if (app.settings) |id| if (f.window_id == id) return app.buildSettings(f);
    // ... the main window, with a button that opens the settings once.
    // ui.openWindow does the same before ui.run.
    if (try w.button(f, @src(), settings_rect, "Settings", .{})) {
        const open = if (app.settings) |id| f.windowOpen(id) else false;
        if (!open) app.settings = try f.openWindow(.{ .title = "Settings", .width = 480, .height = 360 });
    }
}
```

- **Opening:** `ui.openWindow` asks for a window; `run` opens it from the window it drives (on Wayland, another
  `xdg_toplevel` on the same connection) and builds it on the same turn. The size is the app's where the desktop
  leaves it to the app; limits go with it. Ids are never reused, so a closed window's id stays closed
  (`f.windowOpen`).
- **Input:** each event goes to the window it came to. On Wayland the first window reads the socket and routes by
  object: the pointer's events to the window it entered, keys and input methods to the one with the keyboard focus,
  a drag from another app to the window it entered. The same widget code in two windows gets the same id, but each
  window keeps its own state for it.
- **One app state:** a frame that took input (or a timer's, a portal's answer) has the other windows built again, so
  what it changed shows everywhere. Timers, posts and the portals' answers are heard in the main window's frames (once
  it closed, the first window still open; `f.hears()` says whether this frame's are them, [#563](https://github.com/forinda/z-ui/issues/563)).
- **Focus:** `f.focused_window` says which window has the keyboard focus; `f.focused` whether this one does.
- **Closing:** a close from the desktop goes to that window's frame (`f.close_requested` with `confirm_close`, the
  window stays until `f.closeWindow()`); without `confirm_close` it closes after one last frame. `f.closeWindowOf(id)`
  closes another window. Closing a window closes it alone. Planned for [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#563](https://github.com/forinda/z-ui/issues/563)): the main one too, its
  platform window keeping the Wayland connection for the others, and `run` returns when the last closes; until then,
  closing the main one ends `run`.
- **Raising:** planned for [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#564](https://github.com/forinda/z-ui/issues/564)): `f.raiseWindow(id)` asks the system to bring a window to the front.
  On Wayland that is an xdg-activation token of the app's own, asked with the latest input's serial, then `activate`
  on the window; without a recent input the compositor may only mark it as wanting attention.
- **Launch tokens:** in zui v0.20.0 ([#1040](https://github.com/forinda/z-ui/issues/1040)): a window another process opens comes to the front
  only with a token of its own (the launcher's `XDG_ACTIVATION_TOKEN` was the app's, used once). `f.launchToken()`
  returns an id, and a later frame's `f.launch_tokens` has the answer by that id; put `token.text()` in the child's
  environment under `token.kind.env()`. On Wayland that is an xdg-activation token asked with the latest input's
  serial, the app id and the surface (`XDG_ACTIVATION_TOKEN`); on X11 a startup id at the latest input's time,
  announced with `_NET_STARTUP_INFO`'s `new:` (`DESKTOP_STARTUP_ID`). Where neither is offered the answer is none:
  start the process anyway, without the variable. At most 8 are asked, sent or waiting at once; past that
  `launchToken` returns null.

  ```zig
  // Answers first, so one asked this frame doesn't replace one answered.
  for (f.launch_tokens) |t| if (app.asked == t.request) {
      app.asked = null;
      var env: std.process.Environ.Map = .init(gpa); // the child's environment
      defer env.deinit();
      if (t.token) |tok| try env.put(tok.kind.env(), tok.text()); // none: no variable, still started
      _ = try f.sources.?.spawn(io, &.{ "swala", "--new-window" }, .{ .environ = &env });
  };
  if (start_new_window and app.asked == null) app.asked = f.launchToken();
  ```
- **Headless:** windows opened from a headless window share its clock, and its `wait` waits for all of them, so tests
  drive several windows the same way they drive one.

A window can be another's dialog (in [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11),
[#686](https://github.com/forinda/z-ui/issues/686)): `.parent` names the main window (`.main`) or another open one,
and `.modal` makes it modal to it. On Wayland the parent goes in `xdg_toplevel.set_parent`, so the compositor keeps
the dialog above it, and the modal hint goes through xdg-dialog-v1, which GNOME uses to attach the dialog and dim
the parent. Compositors without xdg-dialog (Sway, niri, Weston) get the parent alone. A dialog of zui's own drawn
inside the window (`beginDialog`) is still the choice for short prompts.

## Timers, fds and results

An app has its own things to wait for besides input: a timer, a pipe from a build, a socket to a language server, a
search running on another thread. `ui.sources` holds them, and the loop sleeps until the soonest is due or ready, so
an idle app still uses no CPU. Each is heard once, in the next frame built, like an event:

```zig
// Before ui.run, or from a frame through f.sources.?
const tick = try ui.sources.addTimer(1000, true); // every second
try ui.sources.watchFd(child_stdout, .{ .readable = true });

// From a worker thread: a kind of the app's own and a 64-bit value
// (a count, an index, a pointer to a result it allocated).
try ui.post(.{ .kind = search_done, .value = matches });

// In build:
for (f.timers) |t| if (t == tick) app.redrawClock(f.time_ms); // missed beats come as one
for (f.fds) |r| try app.readOutput(r.fd, r.ready); // read it now
for (f.posts) |p| if (p.kind == search_done) app.matches = p.value;
```

- **Timers** run on the frame clock (`f.time_ms`), so in a headless window the test steps time and they fire at
  exactly their beats. A timer added before `ui.run` counts from when `run` starts. A repeating timer keeps its beat; firings missed while the app was busy are one.
- **Fds** are polled without blocking each turn, and the window's `wait` sleeps on them beside the compositor's
  socket ([poll(2)](https://man7.org/linux/man-pages/man2/poll.2.html)). One that is ready is not polled again until a
  frame has heard it, so read it (or write it) in that frame. A hangup, an error or the fd closed while watched is
  heard once (`ready.hangup`, `.failed`, `.closed`) and ends the watch. Unwatch before closing an fd.
- **Child processes** (`ui.sources.spawn(io, &.{ "zls" }, .{})`, Linux and Windows; on Windows each in a job
  object of its own, [Windows](/how-it-works/windows)): stdin, stdout and stderr each a pipe (the default for
  stdin and stdout), inherited or ignored. `pipes(p)` gives the app's ends, nonblocking; stdout and stderr are watched
  like fds and heard in `f.fds`, without counting against the fd limit, nor does its stdin when watched for room
  after `error.WouldBlock`. Its end wakes the loop through a
  [pidfd](https://man7.org/linux/man-pages/man2/pidfd_open.2.html) and is reaped without waiting, then heard once in
  `f.exits` (exited with a code, or ended by a signal). `write(p, bytes)` never raises SIGPIPE: a child that's gone is
  `error.BrokenPipe`, whatever the app does with the signal. `kill(p)` kills it if it still runs and closes its
  pipes, never waiting: it's gone for the app at once, and reaped on a later turn. Call it after its exit too, once
  its output is read. `deinit` kills what's left and waits for it. A kernel without pidfds (before Linux 5.3)
  can't wake the loop when a child ends, so there the spawn fails. One limit: Zig's
  spawn doesn't reap a child whose program fails to start, so a bare program name not on `PATH` leaves a zombie;
  zui checks a path with a `/` in it before spawning, so it fails without one.
  `.cwd` starts the child in a folder (a path, or a `std.Io.Dir` the app opened; a relative program with a `/` is
  checked from there), and `.process_group = true` makes it lead a process group of its own, so `kill` ends what it
  started too (a shell's children, a build's compilers). Members still running after the leader exited and was
  reaped aren't killed: by then its id may name another process.
- **Posts** go into a fixed queue: a worker never allocates and never blocks for long, and `ui.post` wakes the loop.
  A full queue is an error the worker sees (`QueueFull`), not a lost result.
- The frame that hears any of them is built a second time without them before it is shown, as for input, so what it
  changed shows at once.

## Animated values

A widget that wants a number to glide rather than jump asks for it every frame with `f.animate`, giving a key of its
own, the value it should end at and how to get there:

```zig
// The switch's knob: 0 off, 1 on, sliding over 200 ms and slowing at the end.
const t = try f.animate(.of(id, @src(), 0), if (on) 1 else 0, .eased(200, .ease_out_quad));
knob.x = off_x + (on_x - off_x) * t;
```

The curves (`zui.animate.Curve`):

- `.linear(ms)`: even speed.
- `.eased(ms, bezier)`: along a cubic Bézier, as CSS's `cubic-bezier()`: `.ease`, `.ease_in`, `.ease_out`,
  `.ease_in_out`, GNOME's `.ease_out_quad` and `.ease_out_cubic`, or control points of the app's own
  (`zui.animate.Bezier`; y may overshoot). `zui.animate.transition` is the widgets' own: 200 ms of `.ease_out_quad`
  ([Transitions](/how-it-works/widgets#transitions)).
- `.spring(ms)` or `.springStiffness(k)`: a critically damped spring, the fastest way back with no overshoot from rest (one retargeted while
  moving keeps its speed and can pass a target just ahead), settled
  (within 0.1% of the distance) in `ms`, or with ω = √k.

How it works:

- **State in the store.** Each key keeps where its move began (value, speed, time) and its target, in the same
  per-widget store as other state, dropped when a frame stops asking for it.
- **Worked out, not stepped.** The value at the frame's time (`f.time_ms`) is computed from the start: a tween's
  progress through its easing, a spring's exact solution `x(t) = target + (c1 + c2·t)·e^(−ωt)`. A slow frame doesn't
  slow the motion, a frame built twice gets one value, and any gap between frames is fine.
- **Retargeting.** A new target starts a new move from where the value is now; a spring keeps its speed, so it turns
  around smoothly.
- **The first frame snaps.** The first time a key is asked for, it gives its target: nothing slides in from zero
  when a window opens. `f.animateFrom(key, from, target, curve)` starts that first frame at `from` instead, for what
  should fade or slide in as it appears.
- **Idle stays idle.** While it moves, `animate` asks for another frame (`f.redraw`, paced by the compositor); once
  there, it asks for nothing more.
- **Easing as browsers do.** x is solved for the curve's parameter by Newton's method, with bisection where the
  slope is too flat, as WebKit's `UnitBezier`; checked against CSS's named curves.

### Reduced motion

Motion can make people dizzy or sick, so desktops have a setting to cut it down. zui follows it: when motion is
reduced, `f.animate` gives the target at once and asks for no more frames. A move already under way when the
setting changes ends on the next frame. Widgets built on `animate` (every [transition](/how-it-works/widgets#transitions)) follow with nothing more to do.

Where the setting comes from:

- **The desktop.** After `ui.connectDesktop`, `ui.system` holds the Settings portal's `reduced-motion` and GNOME's
  animations switch, kept current while the app runs; either one reduces motion.
- **The app.** `ui.reduced_motion` is the app's own choice, for a setting in its preferences: `true` or `false` wins
  over the desktop; `null`, the default, follows it.

`f.reduceMotion()` gives the answer for the frame, for motion an app draws itself:

```zig
ui.reduced_motion = prefs.reduce_motion; // ?bool: null follows the desktop

// In a frame: a still in place of a GIF, if the app wants one.
if (f.reduceMotion()) try widgets.image(f, rect, still, .{}) else try widgets.animation(f, @src(), rect, &gif, .{});
```

What zui leaves moving, and why:

- **GIFs** (`widgets.animation`) keep playing, as they do in GNOME's own apps: they are the app's content, not zui's
  motion. An app that wants them still checks `f.reduceMotion()`, as above.
- **Scrolling** jumps already: zui has no smooth scrolling.
- **The text caret** doesn't blink yet.

## Layout

`zui.layout` places boxes the way CSS flexbox does, for the parts that fit: build a tree of nodes in the frame's arena,
`solve` it once, then draw each widget at `l.rect(node)`.

```zig
var l: zui.layout.Layout = .init(f.arena);
const root = try l.node(.none, .{ .dir = .column, .width = .grow, .height = .grow, .padding = .all(8), .gap = 4 });
// A toolbar whose buttons wrap onto more lines when the window is narrow.
const bar = try l.node(root, .{ .width = .grow, .wrap = true, .gap = 4 });
for (actions) |_| _ = try l.node(bar, .{ .width = .fixed(80), .height = .fixed(24) });
// Two columns sharing the width 1:2, as tall as the rest of the window.
const cols = try l.node(root, .{ .width = .grow, .height = .grow, .cross_align = .stretch });
const side = try l.node(cols, .{ .width = .growBy(1) });
const main = try l.node(cols, .{ .width = .growBy(2) });
// A bar a quarter of its parent wide.
_ = try l.node(root, .{ .width = .percent(25), .height = .fixed(4) });
l.solve(.{ .x = 0, .y = 0, .w = f.width, .h = f.height });
// Then draw each widget at its rect: l.rect(side), l.rect(main)...
```

- **Sizes**, per axis: `.fixed(px)`, `.fit` (its content and padding), `.grow` and `.growBy(weight)` (what the parent has
  left, shared by weight, like `flex-grow`), `.percent(p)` (of the parent's size less its padding; a root's is of the
  bounds; never smaller than its children need, unless its `min` is set lower). Each has a `min` and a `max`.
- **Grow weights:** children grow from their fit size, the lowest size per weight first, until they even out; one that
  reaches its `max` stops there and the rest is shared by the others, as CSS's loop for flexible lengths does. Weight 0
  doesn't grow; a positive weight counts between 1e-6 and 1e6, so the shares never overflow.
- **Stretch:** `cross_align = .stretch` makes `fit` children as tall as the row (as wide as the column), within their
  `min` and `max`. Fixed and percent sizes stay.
- **Wrap:** a row with `wrap = true` breaks its children into lines by their fit sizes. Each line then grows and
  shrinks on its own, is aligned on its own (`main_align`), and is as tall as its tallest child; lines go one under
  another, `gap` apart. A wrapping row's narrowest is its widest child, so it can shrink in a parent that's too small
  and wrap instead of overflowing.
- **Text:** widths are solved first, then heights. Lines are broken and columns stretched in the width pass, so a label
  is asked its height at the width it ends up with.
- **Whole pixels:** `rect` rounds edges, not sizes, so neighbours share an edge: children tile their parent with no gap
  or overlap, whatever the weights or the lines.
- **Bad numbers** are safe: a NaN, negative or infinite weight or percent counts as 0, a percent over 100 as 100.

How it works: Clay's passes. Per axis, fit sizes from the leaves up, then grow, shrink, percents and line breaks from
the roots down; then positions. Nodes are stored parents first, so each pass is a loop over the list, forwards or
backwards, with no recursion.

### Grid

A node with `grid` puts its children on columns and rows instead of in a line, as CSS Grid does. Each child says
which cell it takes with `cell`: its column and row (from 0), how many it spans, and how it sits there.

```zig
const L = zui.layout;
// Labels as wide as the longest, fields taking the rest, a row of buttons across both.
const form = try l.node(.none, .{ .width = .grow, .padding = .all(16), .gap = 12, .grid = .{
    .columns = &.{ .fit, .fr(1) },
    .rows = &.{ .fit, .fit, .fit },
    .row_gap = 8,
} });
const name_label = try l.node(form, .{ .content = try zui.widgets.labelContent(f, "Name", .{}), .cell = .{ .cross_align = .center } });
const name = try l.node(form, .{ .height = .fixed(h), .cell = .{ .column = 1 } });
// ...the email row the same, at .row = 1...
const buttons = try l.node(form, .{ .main_align = .end, .gap = 8, .cell = .{ .row = 2, .column_span = 2 } });
```

- **Tracks** (`L.Track`), each column and row: `.fixed(px)`; `.fit`, sized by its cells (CSS's `auto`); `.fr(weight)`,
  a share of what the other tracks leave (CSS's `fr`). Each has a `min` and a `max` in pixels. No columns (or rows)
  is one `fit` one.
- **Gaps:** `gap` between columns, `grid.row_gap` between rows (`gap` too when unset).
- **Cells** (`L.Cell`): `column`, `row`, `column_span`, `row_span`, and `main_align` (along the row) and
  `cross_align` (across it): `start`, `center`, `end` or `stretch` (the default). Stretch fills the area when the child's size
  is `fit`; a `fixed` child keeps its size at the start, a `grow` child fills, and a `percent` is of the area.
- **How tracks are sized**, after CSS's [track sizing algorithm](https://www.w3.org/TR/css-grid-2/#algo-track-sizing):
  a `fit` track is at least its widest cell's minimum (a label's longest word) and wants its widest cell's fit size; an
  `fr` track is at least its cells' minimum (CSS's `minmax(auto, 1fr)`). A cell spanning several tracks adds what they
  lack, spread evenly over the `fit` tracks it covers, or by weight over the `fr` ones if it covers any; cells over
  fewer tracks go first. Once the grid's size is known, `fit` tracks grow toward what their cells want, then the `fr`
  tracks share the rest by weight, a track already over its share keeping its size. In a grid sized `fit` on an axis
  (CSS's indefinite size) an `fr` track first grows to its cells' fit size, as a `fit` track does, and only the room
  past that (the grid's `min`, a stretch) is shared by weight; a sized grid shares it all by weight, as CSS does.
- **Text in a cell** is measured at its column's width, or its span's: columns are sized in the width pass and rows in
  the height pass, as everything else is.
- **Whole pixels:** track edges are worked out once and every cell uses them, so cells tile the grid.
- **Bad input is clamped:** a cell past the last column or row goes on it, a span of 0 is 1 and a span past the end
  stops there; NaN, negative or infinite fractions count as 0, a positive one between 1e-6 and 1e6, a NaN gap as 0; at most `max_tracks` (1000) a side.

The [form example](/guide/examples#form) is a grid.

### Laying out an app

The [examples](/guide/examples) are all laid out this way. A frame builds its nodes, solves them in `f.client` (the
window less zui's title bar), then draws each widget at its node's `rect`:

```zig
var l: zui.layout.Layout = .init(f.arena);
const column = try l.node(.none, .{ .dir = .column, .padding = .all(pad), .gap = pad });
const label = try l.node(column, .{ .content = try w.labelContent(f, text, .{}) });
const button = try l.node(column, .{ .content = try w.buttonContent(f, "Click me") });
l.solve(f.client);
try w.label(f, l.rect(label), text, .{});
if (try w.button(f, @src(), l.rect(button), "Click me", .{})) app.clicks += 1;
```

- **Sizing widgets:** text and buttons have content sizes (`labelContent`, `buttonContent`; `fixedContent` for any
  size). One-line controls (fields, checkboxes, sliders) take `.height = .fixed(w.controlHeight(f))` and a width of
  their own, often `.grow`.
- **A layout a region:** a container widget (`split`, `beginPanel`, `beginDialog`, `beginPopup`) gives the rect inside
  it once it's drawn, so what goes in it gets a `Layout` of its own, solved in that rect. The
  [widgets example](/guide/examples#widgets) has one for the window (menu bar, panes, status bar), one per pane, one
  in the dialog and one in the popup.
- **Regions that may shrink:** a `grow` node is at least as big as what it holds, as CSS's `min-height: auto`. Give it
  `min = 0` (`.{ .kind = .grow, .min = 0 }`) when it should shrink instead, so a status bar under a long list stays in
  the window; then leave out what falls past the region's edge (the todo example cuts its list).
- **Built after:** widgets report what happened when they're drawn, after the layout was solved. A list a widget
  grows in this frame (an item added) has more items than nodes: draw the ones with nodes; zui builds a frame that took
  input again before showing it, and the new one shows there.
- **Placed by hand:** what's sized only once it's built, such as an expander opening (its height animates), and
  what sits over another widget, such as a badge on a button.

### Right to left

`f.direction` is `.rtl` when the user's language is written right to left: `zui.locale.fromEnv` reads `LC_ALL`, then
`LC_MESSAGES`, then `LANG` (`ar_EG.UTF-8`, `he`, `fa_IR`, `ur`, a script such as `sd_IN@arabic`), and `Ui.run` reads it
once from the window's environment. An app sets `ui.direction` to choose itself, or `ui.locale` to name a language.

A layout given `.direction = f.direction` is mirrored within its bounds once solved: rows run from the right, a
`left` padding and `start` alignment are on the right, grid columns count from the right. The kit's widgets follow the
frame on their own: a label's `start` is its right edge, a popup below or above its anchor lines up with the anchor's
right edge and `.right` opens to the left (submenus too; native popups ask the compositor the same), a disclosure
chevron points left, a navigation view's back button sits at the header's right. Icons that point a way take
`.directional = true` (`icon`, and icon buttons' `Options`) to be mirrored; others aren't.

```zig
var l: zui.layout.Layout = .{ .arena = f.arena, .direction = f.direction };
```

### Translations

`zui.gettext` reads the `.mo` catalogs gettext's tools make (`msgfmt`), one per language:

```zig
var loaded = try zui.gettext.load(gpa, "/usr/share/locale", "org.example.App", locale);
defer if (loaded) |*l| l.deinit(gpa);
const cat: zui.gettext.Catalog = if (loaded) |l| l.catalog else .none;
try w.label(f, rect, cat.tr("Open"), .{});
const text = cat.trn("%d file", "%d files", count); // then fill in the count
const menu = cat.trc("menu", "File"); // a context tells two "File"s apart
```

`load` tries gettext's names for the locale, most specific first (`sr_RS@latin`, `sr_RS`, `sr@latin`, `sr`), each as
`<dir>/<name>/LC_MESSAGES/<domain>.mo`. A string the catalog lacks comes back as written, and `.none` has none. Plural
forms follow the catalog's own `Plural-Forms` rule (gettext's C expressions, Arabic's six forms too); a catalog
without one uses English's. The file is checked once as it's read: a malformed or oversized one (32 MiB) is passed
over.

For plurals an app writes itself, `zui.plural` has CLDR's rules for every language CLDR knows:
`zui.plural.select(zui.plural.rulesFor(locale), .of(count))` gives `zero`, `one`, `two`, `few`, `many` or
`other`. A number shown with a fraction counts as shown: `.parse("1.0")` is `other` in English ("1.0 files").

## Specs

- [CSS Flexible Box Layout](https://www.w3.org/TR/css-flexbox-1/) (wrap, `flex-grow`, `align-items: stretch`)
- [CSS Grid Layout Level 2](https://www.w3.org/TR/css-grid-2/) (track sizing, `fr`, spans, `justify-self`/`align-self`)
- [CSS Easing Functions: cubic Bézier](https://www.w3.org/TR/css-easing-1/#cubic-bezier-easing-functions),
  [critical damping](https://en.wikipedia.org/wiki/Damping#Critical_damping_(%CE%B6_=_1))
- [GNU gettext's MO file format](https://www.gnu.org/software/gettext/manual/html_node/MO-Files.html),
  [CLDR plural rules](https://www.unicode.org/reports/tr35/tr35-numbers.html#Language_Plural_Rules)
- [UAX #29 Text Segmentation](https://www.unicode.org/reports/tr29/), [UAX #14 Line Breaking](https://www.unicode.org/reports/tr14/),
  [UAX #9 Bidirectional Algorithm](https://www.unicode.org/reports/tr9/),
  [UAX #24 Unicode Script Property](https://www.unicode.org/reports/tr24/), [Unicode Character Database](https://www.unicode.org/ucd/)

## Limits

- Kerning, ligatures, Arabic joining, and Indic, USE, Khmer and Myanmar reordering
  ([Font engine](/how-it-works/font-engine#universal-shaping-engine)).
- No dictionary-based line breaks for Thai, Lao, Khmer and Myanmar. Wrapping is greedy, without hyphenation.
- A wrapped line's text direction comes from that line, not from its whole paragraph.
- Translations: no sysdep strings in `.mo` files (`<PRIu64>`), and the kit's own strings ("Back", "Close") aren't
  translated yet.
- Right to left: the desktop's language setting isn't read, only the environment. Left and Right aren't swapped in
  focus groups, sliders and text fields' word moves; the kit's own widgets lay out their insides left to right except
  labels, popups, chevrons and the navigation header.
- Layout: only rows wrap (a wrapping column would need heights before widths; use a grid for two dimensions).
  Wrapped lines are packed at the start, with no `align-content`. Shrinking takes from the largest child first, not by
  weight. A percent of a `fit` parent is of the size its content gave it.
- Grid: cells go only where they say: no auto-placement and no implicit tracks (a cell past the end goes on the last
  track). A spanning cell's minimum and wanted size are spread in one step each, where CSS has one per kind of size. In
  a `fit` grid an `fr` track is its cells' fit size, not a share of the largest (CSS sizes every `fr` track to the
  largest's share); only room past that is shared by weight. With no `fr` tracks, `fit` tracks don't
  stretch to fill the grid, and tracks always start at its content edge (no `justify-content`/`align-content`). No
  named lines or areas, `repeat()`, `minmax()` beyond a track's `min`/`max`, or subgrid.
- Layout in apps: one tree can't span a container widget (a panel, a dialog, a popup), since the widget gives its
  inside only once drawn; a widget whose size is known only after it's built (an expander) is placed by hand; a
  popup's size is given before its contents are laid out. A widget's text is given twice, to its content size and to
  the widget.
- The app's timers, fds and posts are heard only in a frame built: a minimized window gets none from the compositor,
  so it hears them when shown. At most 64 timers, 16 fds and 64 posts waiting. Watching fds is Linux only; timers
  and posts work everywhere. A watched fd that stays writable gives a frame every turn: unwatch it when done.
- Several windows: the main window (the one given to `run`) owns the Wayland connection, so closing it ends the app
  with every window (planned for [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11): any window closing first, [#563](https://github.com/forinda/z-ui/issues/563)). Once the main one closed, screen readers
  still see its last tree until `run` ends. The debug server sees the main window only (every window planned for [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11), [#562](https://github.com/forinda/z-ui/issues/562)); screen readers see every window since [#561](https://github.com/forinda/z-ui/issues/561). A window can't be raised from
  code yet (planned for [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11), [#564](https://github.com/forinda/z-ui/issues/564)). Text runs and shrunk images are cached by the main window's frames: another window's are made again
  after each main frame. At most 16 windows besides the main one.
- Animated values are floats: a color or rect mixes a 0..1 value of its own. A tween turned into a spring mid-flight
  starts it at rest.

API: [zui reference](https://forinda.github.io/z-ui/).

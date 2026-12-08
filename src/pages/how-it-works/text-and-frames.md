---
title: "Text and frames"
description: "zui's text (Unicode segmentation, line breaking, bidirectional text, shaped runs) and its frames: the immediate-mode loop, layout, theme and the semantic tree."
group: "Layers"
order: 7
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
- **Shaped runs:** text is laid out once with kerning, ligatures and font fallback, cached across frames, and then
  measured, drawn and hit-tested from the same glyphs. Spans of a run can be bold or italic
  ([Bold and italic](/how-it-works/font-engine#bold-and-italic)).
- **Case mapping and general categories** for every script.

## Frames

zui is immediate mode: the app's build function runs every frame and describes the whole UI. There is no tree of
widget objects to keep in sync with the app's data.

- **A frame** gives the build function the window's size and scale, the input events since the last frame, a
  per-frame arena (freed in one go) and the draw list.
- **The loop** builds a frame only when something changed: input, a resize, a timer, one of the app's fds, or
  `ui.wake()` or `ui.post()` from another thread. It draws only the damaged area and is paced by the compositor.
- **Widget state** (a text field's caret, a scroll offset) is kept across frames under stable IDs made from the code
  location. State a frame doesn't use is dropped.
- **Layout:** a flexbox subset of rows and columns, with padding, gap, fixed, fit and grow sizes, and alignment.
  Wrapped text sizes width first, then height.
- **Theme:** dark and light presets whose colour tokens are tested for WCAG contrast, including a style for each
  kind of code token (keyword, string, comment...) for any code view to colour with.
- **The semantic tree:** every widget says what it is (role, label, value, state, bounds). Tests, agents and, on Linux,
  [screen readers](/how-it-works/screen-readers) read it.
- **Headless:** the same app runs in a window with no screen. Frames go to memory, input is injected and time is
  stepped, which is how the tests run.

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

## Specs

- [CSS Easing Functions: cubic Bézier](https://www.w3.org/TR/css-easing-1/#cubic-bezier-easing-functions),
  [critical damping](https://en.wikipedia.org/wiki/Damping#Critical_damping_(%CE%B6_=_1))
- [UAX #29 Text Segmentation](https://www.unicode.org/reports/tr29/), [UAX #14 Line Breaking](https://www.unicode.org/reports/tr14/),
  [UAX #9 Bidirectional Algorithm](https://www.unicode.org/reports/tr9/), [Unicode Character Database](https://www.unicode.org/ucd/)

## Limits

- Kerning and ligatures, but no complex-script shaping (Arabic joining, Indic reordering).
- No dictionary-based line breaks for Thai, Lao, Khmer and Myanmar. Wrapping is greedy, without hyphenation.
- A wrapped line's text direction comes from that line, not from its whole paragraph.
- Layout has no wrapping of children onto a next line, and no percentages.
- The app's timers, fds and posts are heard only in a frame built: a minimized window gets none from the compositor,
  so it hears them when shown. At most 64 timers, 16 fds and 64 posts waiting. Watching fds is Linux only; timers
  and posts work everywhere. A watched fd that stays writable gives a frame every turn: unwatch it when done.
- Animated values are floats: a color or rect mixes a 0..1 value of its own. A tween turned into a spring mid-flight
  starts it at rest.

API: [zui reference](https://forinda.github.io/z-ui/).

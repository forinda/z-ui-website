---
title: "Wayland"
description: "zui opens its window on Linux by speaking the Wayland protocol itself, with no libwayland: what that covers and what it doesn't yet."
group: "Layers"
order: 2
---

# Wayland

zui opens a window on Linux by speaking the Wayland protocol itself. There is no libwayland, xkbcommon or other C
library: zui connects to the compositor's Unix socket and reads and writes the protocol's messages as bytes.

## What it covers

- **Finding the compositor:** the socket `$WAYLAND_DISPLAY` names in `$XDG_RUNTIME_DIR` (`wayland-0` when it's
  unset, as libwayland does; an absolute name is the path itself). `Window.openFromEnv` says why it couldn't open:
  `NoDisplay` (`$WAYLAND_DISPLAY` is a relative name and `$XDG_RUNTIME_DIR` is unset, or neither
  `$WAYLAND_DISPLAY` is set nor anything is at `wayland-0`), `ConnectionRefused` (no compositor at that socket),
  `AccessDenied` (the socket is there but the app may not open it: a sandbox, another user's) or `MissingGlobal` (the
  compositor lacks `wl_compositor`, `wl_shm` or `xdg_wm_base`, named in `Window.Diagnostics.missing_global`), so an
  app can tell its user what's wrong.
- **A window:** an `xdg_toplevel` with a title, resizing, closing, and the compositor's ping. Its title bar is the
  compositor's when it offers one (xdg-decoration), zui's otherwise; moving, resizing, minimizing, maximizing and the
  window menu are asked of the compositor, which says what it supports. The app can set size limits
  (`set_min_size`, `set_max_size`), go fullscreen, and pick the size where the compositor leaves it to the app (an
  initial size, the size after unmaximizing): [Window size and state](/guide/settings#window-size-and-state).
- **Pixels:** shared-memory buffers, double buffered. Only the damaged area is sent, and frames are paced by the
  compositor's frame callbacks.
- **HiDPI:** fractional scaling where the compositor supports it, with an integer scale as the fallback. Widgets work
  in logical pixels; drawing happens in real pixels.
- **Pointer:** motion, buttons, scrolling (wheel and touchpad), and cursor shapes.
- **Touch and gestures:** touchscreens tap, scroll and fling; touchpad swipes and pinches reach the app
  ([below](#touch-and-gestures)).
- **Tablets and pens:** pressure, tilt and the eraser reach the app; a pen also works as a pointer
  ([below](#tablets-and-pens)).
- **Keyboard:** zui reads the compositor's XKB keymap itself, with layouts, Caps Lock, key repeat, dead keys and the
  Compose key.
- **Clipboard:** copy and paste, in several formats at once: HTML with its plain text, images as PNG
  ([Clipboard formats](#clipboard-formats)). Pasting reads in the background, so a slow app never freezes the window.
- **Primary selection:** text selected in a field is offered to other apps, and a middle click pastes theirs
  ([primary-selection-unstable-v1](https://wayland.app/protocols/primary-selection-unstable-v1)). It is the
  clipboard's own code over the protocol's own objects: the same background reads, the same 64 MiB cap and UTF-8
  cleaning, the same non-blocking writes to the app pasting.
- **Drag and drop:** files and text dropped from other apps, and the app's own drags out to them: files, text and
  images ([Dragging out](#dragging-out)).
- **Input methods:** `text-input-v3`, for composing text (CJK, emoji pickers) at the caret; never in a password
  field, whose keys go straight to it.
- **Several windows:** `Window.openWindow` makes another `xdg_toplevel` on the same connection, with the first
  window's app id; events are routed to the window they belong to ([Several windows](/how-it-works/text-and-frames#several-windows)).

Messages from the compositor are untrusted input: every one is bounds-checked, and a malformed one is an error, never
a crash. The tests run against a fake compositor on a thread, so they need no display.

## Clipboard formats

A copy can hold the same thing in several formats, each a MIME type, so every app pasting it takes the richest one it
understands: a web page's selection as HTML for a word processor and as plain text for a terminal. A paste names the
types it takes, best first, and gets the first one the clipboard has.

```zig
const zui = @import("zui");

// Copy rich text with its plain text beside it.
_ = try f.copyData(&.{
    .{ .mime = zui.clipboard.html, .data = "<b>bold</b> words" },
    .{ .mime = zui.clipboard.text, .data = "bold words" },
});

// Paste the best there is: HTML, else plain text.
if (try f.pasteData(&.{ zui.clipboard.html, zui.clipboard.text })) |got| {
    // got.mime: which one it was; got.data: its bytes, in the frame's arena.
}

// Images: a bitmap is copied as a PNG; a pasted PNG (else JPEG) comes back decoded.
_ = try f.copyImage(bitmap);
if (try f.pasteImage()) |image| { // image.width, image.height, image.pixels
}
```

How it works:

- **Copying** keeps the formats in memory and offers every type on a `wl_data_source`
  ([wl_data_device](https://wayland.freedesktop.org/docs/html/apa.html#protocol-spec-wl_data_device)). When an app
  pastes, the compositor hands zui a pipe and the type it wants, and zui writes that format into it without blocking.
  Plain text goes by its three Linux names (`text/plain;charset=utf-8`, `UTF8_STRING`, `text/plain`), and any one of
  them stands for all three, when copying and when asking.
- **Pasting** reads the types another app offers as they are announced, picks the first of the paste's types it has,
  and reads that one through a pipe in the background. `pasteData` returns null until it is in; a `paste` event then
  says to ask again. One read goes at a time: a second type asked for waits for the first, so two widgets asking for
  different types take turns instead of undoing each other's reads.
- **Untrusted.** Types from other apps are kept only if they are printable ASCII of at most 255 bytes, and only 1 KiB
  of them per offer (plain text and file lists are always known). A paste is cut at 64 MiB. A pasted image is decoded
  by zui's own PNG and JPEG decoders, and refused (logged at info) past 16 Mi pixels before its
  pixels are allocated, or when it doesn't decode.
- **HTML is data.** zui offers and reads it as bytes; it doesn't parse or render it.
- **Images** are copied as PNG files written by zui's own encoder, uncompressed: large, but every app reads them.
- The headless window keeps the same formats in memory (`setClipboardData`, `clipboardAs`), so apps test their copy
  and paste without a display.

## Dragging out

An app's drag can leave the window and land in another app: files in a file manager, text in an editor, an image in
a paint program. Nothing new to call: a drag source whose kind other apps know goes out when the pointer leaves the
window.

```zig
const zui = @import("zui");

const id = f.id(@src(), 0);
const i = try f.interact(id, row_rect, .{ .click = true });
// Files as a text/uri-list of file:// URIs, percent-encoded.
const uris = try zui.drag.fileUris(f.arena, &.{"/home/me/notes.txt"});
_ = try f.dragSource(id, i, .{
    .kind = "text/uri-list",
    .data = uris,
    .actions = .{ .copy = true, .move = true }, // what the other app may do
    .icon = thumbnail, // a zui.Bitmap under the pointer; null for the cursor alone
});
// A later frame says how it ended, once.
if (f.dragEnded(id)) |outcome| switch (outcome) {
    .move => try app.removeFromList("/home/me/notes.txt"), // the other app moved it
    .copy, .cancelled => {},
};
```

How it works:

- **What goes out.** Kinds every desktop app knows: `text/uri-list` (files), plain text, `text/html`, `image/png` and
  `image/jpeg` (`zui.drag.exportable`). An app's own kinds (`zui/tab`, a list's rows) stay in the app, as before. The
  drag starts in the app as it always did; the frame whose pointer is outside the window hands it to the platform, once.
- **On Wayland** zui makes a `wl_data_source` of the drag's own, offers its kind, says the actions it allows
  (`set_actions`), and calls
  [`wl_data_device.start_drag`](https://wayland.freedesktop.org/docs/html/apa.html#protocol-spec-wl_data_device) with
  the serial of the button press that began it, and an icon surface when the app gave a bitmap. From then on the
  compositor has the pointer. The app it lands on reads the data as it would a paste: zui writes it into the pipe the
  compositor hands over, without blocking.
- **The result.** The source hears what the other app and the user chose (`action`), then `dnd_finished` (copied or
  moved) or `cancelled` (refused, dropped where nothing takes it). It becomes a `drag_end` event, and the frame that
  hears it has `f.dragEnded(id)` for the widget that started the drag. After a move, deleting the original is the
  app's job.
- **Back over the window** the compositor shows zui its own drag as an offer, like another app's. While a drag out
  goes, zui knows it is its own: the app's targets see the drag with its payload as before, and the platform accepts
  it for them. A drop on a target is an in-app drop, with nothing read through a pipe (the app has the data) and no
  `dragEnded` for the source.
- **Escape** cancels it: zui destroys the source, and the source hears nothing more.
- **Headless.** The headless window keeps the drag out (`outgoing`: its formats, actions and icon size) and a test
  ends it as the other app would (`finishDrag(.copy)`, `.move`, `.cancelled`), so apps test their drags out without a
  display.

## Popups

Menus, dropdowns, the command palette, comboboxes and tooltips go on surfaces of their own where the compositor allows
it, so a menu near the window's edge opens past it instead of being cut off. Nothing changes for apps: the same
`w.beginPopup` and its `end`, menus and tooltips, the same frame.

How it works:

- **One frame, several surfaces.** A popup is still a layer of the window's frame (`f.pushPopup`, which
  `beginPopup` and `tooltip` call). Where the window has popups of its own (`f.popup_native`), `f.end` keeps that
  layer's commands out of the window's draw list (`f.native_layers`) but keeps its input regions, in the window's
  pixels. After the frame is shown, `run` asks the window for the popups the frame built and draws each layer on its
  surface, moved by whole pixels from the window's coordinates to the surface's, only what changed.
- **Placement is the compositor's.** Each popup is an
  [`xdg_popup`](https://wayland.app/protocols/xdg-shell#xdg_popup) made with an `xdg_positioner`: the anchor rect (the
  button, the menu row), the side as anchor and gravity (below: the anchor's bottom left corner, growing down and
  right), the gap as offset, and constraint adjustments that do what zui's in-window placement does (flip to the other
  side, slide along, shrink), against the screen instead of the window. The compositor's answer
  (`xdg_popup.configure`) is where the popup is; the next frame builds it there (`f.popupPlace`). An anchor or size
  that changes moves it with `xdg_popup.reposition`. The shadow is drawn on the surface, outside the box placed
  (`set_window_geometry`).
- **Grabs.** Menus, dropdowns and the palette take an explicit grab with the serial of the last press (key or
  button) that opened them: the compositor gives them the keyboard, and a press outside the app sends `popup_done`,
  which closes the popup as a press outside it would. Tooltips take no grab. A popup opened from code, with no press
  before it, takes none either (the compositor would refuse it). A grab chain has one end: a grabbing popup opens
  from the newest grabbing popup of the window, even one built beside it rather than inside it (signature help and
  completion open together), and one that couldn't opens without the grab, since xdg-shell ends the app for a grab
  that doesn't come from the topmost popup (`not_the_topmost_popup`,
  [#921](https://github.com/forinda/z-ui/issues/921)).
- **Submenus** are popups opened from the menu's popup, made once the menu shows, and destroyed before it.
- **Input** on a popup's surface reaches the window's frame at the popup's place there, so widgets, hover, clicks,
  focus and keys work as before. Crossing from the window onto its popup is a motion, not a leave and an enter: a
  press held on a menu button carries on into the menu. Keys under a grab come from the popup's surface and go to
  the window's focused widget.
- **Screen readers** see the menus in the window's tree, where they were: their nodes are the window's, with bounds
  in its coordinates.
- **The fallback.** Without `xdg_wm_base` version 3 (`reposition`) or a seat, and on the headless window, popups stay
  layers inside the window, as before. Tests cover both.

## Touch and gestures

A touchscreen's fingers come from [`wl_touch`](https://wayland.app/protocols/wayland#wl_touch) as `touch` events:
each finger's down, motions and up by its id, in the pixels of the window it touched (a popup's in its window's). A
`cancel` (the compositor took the fingers for a gesture of its own), or the seat losing its touchscreen, cancels them
all.

Widgets don't hear fingers: `Ui` turns the first finger into a pointer, as GTK and Qt do
([core/touch.zig](https://github.com/forinda/z-ui/blob/main/src/ui/core/touch.zig)):

- **Tap:** a finger that lifts without moving 8 logical pixels is a left click where it went down. Then the pointer
  leaves, so nothing stays hovered under the finger.
- **Drag:** past 8 pixels it scrolls whatever is under where it went down, the content following the finger.
- **Fling:** lifted while moving, the scroll goes on, slowing (its speed falls to 1/e every 325 ms, as iOS and Android
  scroll views do), a step a frame, until it is slow or another finger touches. None under reduced motion.

Other fingers down meanwhile are left out. A modal dialog over the window drops its touches.

Touchpads' swipes and pinches come from
[pointer-gestures-unstable-v1](https://wayland.app/protocols/pointer-gestures-unstable-v1) as `gesture` events: their
fingers, the movement of each step in pixels, a pinch's scale since it began and its turn in degrees, and an `end`
or a `cancel`. Apps read them from `f.events`; no widget uses them yet.

```zig
for (f.events) |e| switch (e) {
    .gesture => |g| if (g.kind == .pinch and g.phase == .update) {
        zoom = start_zoom * g.scale;
    },
    else => {},
};
```

## Tablets and pens

A drawing tablet's tools come from [tablet-v2](https://wayland.app/protocols/tablet-v2): the pen, the eraser end,
brushes, pencils, airbrushes. zui gathers each tool's events until the compositor's `frame`, then tells them as `pen`
events, in this order: it came near the window (`enter`), touched (`down`), moved, a button, lifted (`up`), went
away (`leave`). Each carries the tool's whole state at the end of the frame:

- `pressure` and `distance`, 0 to 1;
- `tilt_x` and `tilt_y`, in degrees from upright;
- `rotation` about its own axis, in degrees;
- `slider`, -1 to 1;
- `down`, and for a `button` step which button (its evdev code) and whether it was pressed.

Each `pen` event is followed by the pointer event it means: touching is the left button, the stylus's first button
the right one, its second the middle one. So buttons, sliders and text fields work with a pen. A drawing app reads the
`pen` events for the stroke:

```zig
for (f.events) |e| switch (e) {
    .pen => |p| if (p.down) try stroke.append(gpa, .{ .x = p.x, .y = p.y, .width = 1 + 7 * p.pressure }),
    else => {},
};
```

Pads (a tablet's own buttons, rings and strips) are destroyed as they come; the tool's wheel isn't read, and the
compositor picks the cursor a tool shows.

## Layer surfaces

Panels, docks, launchers, notification bubbles and wallpapers aren't ordinary windows: the compositor puts them on an
edge or over everything, and may keep room for them. A window of the app opens as one when `WindowOptions.layer` is
set:

```zig
_ = try ui.openWindow(.{ .layer = .{
    .layer = .top,
    .anchor = .{ .top = true, .left = true, .right = true },
    .height = 32,
    .exclusive_zone = 32, // other windows keep clear of it
    .namespace = "panel",
} });
```

Its frames are built by `build` like any other window's. `layer` is `background`, `bottom`, `top` or `overlay`;
`anchor` the edges it sticks to (a side of 0 stretches between two opposite anchors); `margin` the gap from them;
`keyboard` none, exclusive or on demand; `output` a connector name (`"DP-1"`), else the compositor's pick.

How it works: [wlr-layer-shell](https://wayland.app/protocols/wlr-layer-shell-unstable-v1) (bound up to version 4).
`get_layer_surface` with the output, then its size, anchor, zone, margin and keyboard, then a commit with no buffer;
the compositor's `configure` gives the size (0: the app's), acked before the first frame. Outputs are bound once
layer shell is offered, so a name finds its output; one unplugged is released. The compositor's `closed` (its output
gone) destroys the surface and closes the window. A layer surface has no title bar, popups or window requests.
`f.canLayer()` says whether one can open; where it can't (GNOME, headless with `layer_shell` off) none opens, logged.

## Session lock

A lock screen locks the session through [ext-session-lock](https://wayland.app/protocols/ext-session-lock-v1): the
compositor then shows only the app's lock surfaces, one on every output (zui follows up to 16), and nothing else gets input.

```zig
if (want_lock) f.lockSession();
if (f.isLockSurface()) return drawLockScreen(f); // every lock surface's frames
if (password_ok) f.unlockSession();
```

`run` does it on its next turn: `lock`, then a lock surface per output, each a window of its own that `build` builds
(it isn't the app's to close, and doesn't count in `Windows.max`). Each is drawn at the size its `configure` gives,
nothing committed before. `f.lockState()` is `locking` until the compositor says `locked`. `unlockSession` sends
`unlock_and_destroy` once locked (`destroy` before), then the surfaces go. The compositor's `finished` (it refused or
ended the lock) is answered the same way, and the surfaces close. An output removed takes its surface with it.

**A lock outlives the app.** An app that quits or crashes locked leaves the session locked: that's the protocol's
point. zui never unlocks on exit.

## Apps with no main window

A panel, a dock or a lock screen has no ordinary window to open. It connects without one, asks for its surfaces
before `run`, and `run` draws them:

```zig
var window = try zui.Window.connectFromEnv(gpa, init.environ_map, null);
defer window.close();
_ = try ui.openWindow(.{ .layer = .{ .layer = .top, .anchor = .{ .top = true, .left = true, .right = true }, .height = 32 } });
// or, for a lock screen: ui.lockSession();
try ui.run(init.io, &window, &app, App.build);
```

`connectFromEnv` opens the Wayland connection with no toplevel, ever; X11 has neither layer surfaces nor session
locks, so it is Wayland only (`ZUI_BACKEND=x11` is `Unsupported`, and there is no fallback to `$DISPLAY`).
`ui.openWindow` and `ui.lockSession` are called on `run`'s thread before it starts; inside a frame, `f.openWindow` and
`f.lockSession` do the same. `run` returns once the last surface closes and no lock is asked for or held; with none
asked for at all, after its first turn (logged at info). There is no main window to close, so `f.closeWindowOf(.main)`
does nothing: a panel's Quit closes its own surface instead.

## Outputs

`f.outputs()` lists the compositor's outputs, the monitors, so a panel can open one on each:

```zig
if (f.outputs()) |outs| for (outs) |o| {
    // o.name ("DP-1"), o.description ("Dell Inc. U2720Q"), o.width, o.height, o.scale, o.primary
};
```

The name is what `WindowOptions.layer`'s `output` takes. The size is in logical pixels, what a window on it is sized
in, turned as the output is: from [xdg-output](https://wayland.app/protocols/xdg-output-unstable-v1) where the
compositor offers it, else the mode over the scale. `primary` is null: Wayland doesn't say. The first call starts the
list, so it is empty until the compositor sends it; a frame is built at each change (an output plugged in, unplugged,
moved to another scale). Names and descriptions are cut on a character and checked as UTF-8.

On X11 they are RandR's monitors ([X11](/how-it-works/x11#outputs)). Null where the window can't list them. A headless
window lists what a test gives `setOutputs`.

## Other apps' windows

A dock or a task bar lists the other apps' windows. `f.foreignWindows()` gives them, in the order they opened, the
app's own included:

```zig
if (f.foreignWindows()) |list| for (list) |x| {
    if (button(f, x.title, x.flags.activated)) _ = f.activateForeign(x.id);
};
```

Each has an `id`, `title`, `app_id` and `flags` (activated, maximized, minimized, fullscreen). The first call starts
the list, so it's empty until the compositor sends it; a frame is built at each change. Where the compositor offers
[wlr-foreign-toplevel-management](https://wayland.app/protocols/wlr-foreign-toplevel-management-unstable-v1) (sway,
Hyprland, niri), titles, app ids and state come from it and `f.activateForeign(id)` brings one to the front; else
[ext-foreign-toplevel-list](https://wayland.app/protocols/ext-foreign-toplevel-list-v1) (KWin, COSMIC) lists them
with no state and no activation. Null on GNOME, which offers neither. Titles and app ids are cut on a character
(`max_title`, `max_app_id`) and checked as UTF-8. Other apps' titles may be private: Wayland's debug log shows them.

## Specs

- [Wayland protocol](https://wayland.freedesktop.org/docs/html/), [xdg-shell](https://wayland.app/protocols/xdg-shell),
  [xdg-decoration](https://wayland.app/protocols/xdg-decoration-unstable-v1)
- [fractional-scale-v1](https://wayland.app/protocols/fractional-scale-v1), [viewporter](https://wayland.app/protocols/viewporter),
  [cursor-shape-v1](https://wayland.app/protocols/cursor-shape-v1), [text-input-v3](https://wayland.app/protocols/text-input-unstable-v3),
  [primary-selection-unstable-v1](https://wayland.app/protocols/primary-selection-unstable-v1)
- [pointer-gestures-unstable-v1](https://wayland.app/protocols/pointer-gestures-unstable-v1)
- [tablet-v2](https://wayland.app/protocols/tablet-v2)
- [wlr-layer-shell-unstable-v1](https://wayland.app/protocols/wlr-layer-shell-unstable-v1),
  [ext-session-lock-v1](https://wayland.app/protocols/ext-session-lock-v1),
  [xdg-output-unstable-v1](https://wayland.app/protocols/xdg-output-unstable-v1)
- [wlr-foreign-toplevel-management-unstable-v1](https://wayland.app/protocols/wlr-foreign-toplevel-management-unstable-v1),
  [ext-foreign-toplevel-list-v1](https://wayland.app/protocols/ext-foreign-toplevel-list-v1)
- [XKB keymap format](https://xkbcommon.org/doc/current/keymap-text-format-v1.html)

## Limits

- Linux on Wayland only. Windows and macOS come in zui v1.0.
- An app with no main window whose only layer surface the compositor closes before its first configure (no output
  yet, say at login) ends at startup: nothing is left open. At most 16 outputs are followed; outputs have no position,
  make, model or refresh rate yet.
- Other apps' windows: no window's output, parent or rectangle, and no requests but activate (close, minimize).
- One seat, one pointer, one keyboard and one touchscreen, shared by the app's windows. At most 8 tablets and 16
  tools; no tablet pads, tool wheels or tool cursors. On a
  touchscreen only the first finger acts: no long press (a right click), no two-finger pinch, and a drag scrolls
  rather than selects text. Touch frames, shapes and orientations are left out, and at most ten fingers are
  followed.
- Several windows: closing the main window closes it alone; the others stay, on the same connection, until the last
  closes.
- Input methods work only on compositors that offer `text-input-v3`.
- Without `primary-selection-unstable-v1` (logged at info), selected text pastes by a middle click only within the
  window.
- Clipboard: images are copied uncompressed (4 bytes a pixel), and each app pasting gets its own copy of the data while
  it reads (at most 4 at once). HTML is passed as it comes, in whatever encoding the other app wrote it. The primary
  selection stays text only.
- Dragging out: one format per drag (its kind); the icon is drawn at buffer scale 1 with its top left corner at the
  pointer; it needs `wl_data_device_manager` version 3 (without it, or before any button press, the drag stays in the
  window, logged at info). Drops from other apps ask for copy only.
- Popups: drawn at their window's scale; until the compositor has placed a new popup (one round trip) its input
  regions sit where it would go in the window; an input method's preedit doesn't reach a text field while a grabbing
  popup holds the keyboard; a drag from another app over a popup lands at the wrong place. Checked on GNOME (Mutter);
  not yet by hand on KDE.
- Dead keys accent ASCII letters only. Compose sequences start with the Compose key.

API: [zui reference](https://forinda.github.io/z-ui/).

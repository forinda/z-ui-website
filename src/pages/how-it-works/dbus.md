---
title: "D-Bus"
description: "zui talks to the Linux desktop over D-Bus with its own client, no libdbus: the wire format, the session bus, calls, signals, exported objects and fd passing."
group: "Layers"
order: 5
---

# D-Bus

On Linux, desktop services live on D-Bus: [screen readers](/how-it-works/screen-readers) (AT-SPI), the desktop's settings, file chooser and
notifications (xdg-desktop-portal), [tray icons](#tray-icon). zui speaks D-Bus itself, as it speaks Wayland: no libdbus, GDBus or
sd-bus. It connects to the bus's Unix socket and reads and writes the protocol's messages as bytes.

## What it covers

- **The wire format:** every type (integers, doubles, strings, object paths, signatures, arrays, structs, dict
  entries, variants, file descriptors) written with its alignment and read back in either byte order.
- **Connecting:** the session bus from `DBUS_SESSION_BUS_ADDRESS` (each entry tried in turn) or
  `$XDG_RUNTIME_DIR/bus`; the SASL `EXTERNAL` handshake; `Hello` and the connection's unique name.
- **Calls:** `call` sends a method call and returns its serial; replies come back through `next`, matched by
  serial. `callWait` waits for a reply, for startup and simple uses, keeping whatever else arrives meanwhile for
  `next`, up to 32 MiB and 256 file descriptors; past that (or if memory runs out) a message is dropped with a
  warning. Error replies give their name and message.
- **Signals:** sent with `signal`, received through `next` once a match rule (`addMatch`) asks the bus for them.
- **Exported objects:** calls to the app come through `next`; the app answers with `reply` or `replyError`.
  `replyDefault` answers the standard `Peer` interface and `UnknownMethod` for anything else.
- **File descriptors:** passed both ways alongside messages, when the bus agrees to it.
- **Never blocking the frame:** the socket is nonblocking. When its fd is readable, `receive` reads what's there,
  then `next` gives each whole message until it returns null; output the socket won't take yet waits in a queue
  (`wantsWrite`, poll for writable, `flush`). The bus helpers (`addMatch`, `removeMatch`, `requestName`) wait for
  the bus's answer like `callWait`, so call them at startup, outside the frame loop.

```zig
var bus = try zui.dbus.Connection.openSession(gpa, &env);
defer bus.deinit();
var reply = try bus.callWait(.{
    .destination = "org.freedesktop.DBus",
    .path = "/org/freedesktop/DBus",
    .interface = "org.freedesktop.DBus",
    .member = "GetId",
}, .{}, zui.dbus.Connection.default_timeout_ms);
defer reply.deinit(gpa);
var r = reply.message.reader();
const id = try r.string();
```

Everything from the bus is untrusted input. Lengths, padding, UTF-8, nesting depth (variants included) and header
fields are checked; messages are capped at 32 MiB; the work to check one grows with its size, never with how
deeply it nests. A malformed message hangs up the connection, as GDBus and sd-bus do: the stream can't be trusted
after it. The tests run against a fake bus on a thread, plus one check against the real session bus when
`ZUI_DBUS_LIVE=1` is set.

## Opening links and files

An app opens a link, a file or its folder in the app the user picked for it through
`org.freedesktop.portal.OpenURI`, over the connection `ui.connectDesktop` made (see
[Themes](/guide/themes#following-the-desktop)). From a frame:

```zig
if (clicked) _ = try f.openUri("https://example.org"); // a browser
if (show_file) _ = try f.openFile("notes.txt"); // the app for its type
if (reveal) _ = try f.openDirectory("notes.txt"); // the file manager, the file selected

for (f.opened) |o| switch (o.result) {
    .opened => {},
    .cancelled => {}, // the user closed the app chooser
    .failed => {}, // no app for it, an older portal, or the bus went away
};
```

Each call returns at once with an id; how it went comes in a later frame's `f.opened`, with that id. Nothing waits on
the portal, which may be showing an app chooser for as long as the user likes.

**Which links open.** Only `http`, `https`, `mailto` and `file`; anything else is `error.UnsafeUri` and nothing is
sent. The app that handles a scheme is whatever registered for it, and some run code from the link itself
(`javascript:`, `data:`, an IDE's or a game launcher's own scheme). A link in a document or a message is someone
else's text, so it gets the schemes that only show a page, write a mail or open a file. A link with a space, a control
character or bytes that aren't UTF-8 is refused too. A `file:` link opens as the file it names, written `file:///path`, `file://localhost/path` or `file:/path`.

**How it works.** The first open adds a match rule for the portal's `org.freedesktop.portal.Request.Response`
signal, sent before the call so the bus has it in place first. `OpenURI(parent_window, uri, options)` returns a
Request object's path; the portal later sends `Response` on that path: 0 opened, 1 cancelled, anything else failed.
Only the portal that answered the call counts, on that path. `openFile` and `openDirectory` open the file with
`O_PATH` and pass the fd (`OpenFile`, `OpenDirectory`): the portal sees which file, never a path it might read
differently. An error reply, or the bus going away, makes the open `failed`.

Without `connectDesktop` or a session bus, and on macOS, the calls return `error.NoPortal`. On Windows they don't go
over D-Bus: `connectDesktop` makes a Windows desktop and the same calls open through the shell
([Windows](/how-it-works/windows#file-dialogs-and-opening-things)). With a bus but no portal
on it, the call is sent and the bus's error reply comes later as `failed` in `f.opened`: handle both. A file that
can't be opened here is `error.CantOpenFile`.

## File dialogs

An app asks the desktop for its own open, save or folder dialog (GTK's on GNOME, KDE's on Plasma) through
`org.freedesktop.portal.FileChooser`, which also works inside a Flatpak. From a frame:

```zig
if (open_clicked) app.open_id = try f.chooseFile(.open, .{
    .title = "Open",
    .multiple = true,
    .filters = &.{
        .{ .name = "Images", .globs = &.{ "*.png", "*.jpg" }, .mimes = &.{"image/webp"} },
        .{ .name = "All files", .globs = &.{"*"} },
    },
});
if (save_clicked) app.save_id = try f.chooseFile(.save, .{ .title = "Save as", .current_name = "Untitled.txt", .current_folder = "/home/me" });
if (folder_clicked) app.folder_id = try f.chooseFile(.folder, .{ .title = "Open folder" });

for (f.chosen) |c| switch (c.result) {
    // Absolute paths, in the frame's arena; a save's may not exist yet.
    .chosen => if (c.id == app.open_id) {
        for (c.paths) |path| try app.open(path);
    } else if (c.id == app.save_id) {
        try app.saveTo(c.paths[0]);
    } else if (c.id == app.folder_id) {
        try app.openFolder(c.paths[0]);
    },
    .cancelled => {},
    .failed => {}, // no portal, the bus went away, or an answer zui can't take
};
```

`chooseFile` returns an id at once; the answer comes in a later frame's `f.chosen` with that id, as an open's does in
`f.opened`. The dialog stays up as long as the user likes, and the frame loop goes on. `.save` gives one path, which
may not exist yet; `.open` and `.folder` give one unless `multiple` is set.

**How it works.** As for opening a link: the match rule for `Request.Response` first, then `OpenFile` (with
`directory` for `.folder`) or `SaveFile`, whose reply names the Request object; its `Response` (0 chosen, 1
cancelled, else failed) is taken only from the portal that answered, on that path. The options go as the portal's
`a{sv}`: `accept_label`, `multiple`, `directory`, `filters` (`a(sa(us))`: a name and its globs and MIME types),
`current_name`, and `current_folder` as NUL-terminated bytes. A string that isn't UTF-8 without NULs, or a folder that
isn't an absolute path, is `error.InvalidOptions`, and nothing is sent.

**The answer is untrusted.** `uris` must be an array of strings, or the dialog failed. Only `file:` URIs on this
host are taken, percent-decoded to absolute paths (as a drop's are); others are left out and logged. A sandboxed app
gets paths under the document portal (`/run/user/<uid>/doc/…`), which are local paths too. At most 1024 paths, and
one unless `multiple`. An answer with nothing left is `failed`, and so is one that arrives when there is no memory to
keep its paths: a dialog is never left without an answer.

## Picking a color from the screen

The color picker's eyedropper ([Color pickers](/how-it-works/widgets#color-pickers)) asks the desktop's own picker
through `org.freedesktop.portal.Screenshot`'s `PickColor`: the desktop takes the pointer, the user clicks anywhere on
screen, and the color comes back. An app can do the same from a frame:

```zig
if (try f.canPickColor() and pick_clicked) app.pick_id = try f.pickColor();
for (f.picked_colors) |p| if (p.id == app.pick_id) switch (p.result) {
    .picked => app.ink = p.color, // opaque
    .cancelled, .failed => {},
};
```

`canPickColor` is false until the portal says it can: the first call asks for the Screenshot interface's `version`
(`Properties.Get`, nothing waited for), and its answer brings a frame; version 2 or later can pick. No portal, an
older one, an error or a reply of another type: false, logged at info, and not asked again. Only the main window's
frames hear picks, so `canPickColor` is false and `pickColor` `error.NoPortal` in other windows.

**How it works.** As for a file dialog: the match rule for `Request.Response` first, then `PickColor` with no
options, whose reply names the Request object; its `Response` (0 picked, 1 cancelled, else failed) is taken only from
the portal that answered, on that path. **The answer is untrusted:** `color` must be a `(ddd)` of finite numbers in 0
to 1, or the pick failed.

## Keeping awake

While an app works (a build, an export, a video playing) it can keep the screen on and the computer from suspending,
through `org.freedesktop.portal.Inhibit`, over the same connection. A frame asks, every frame the work goes on:

```zig
if (exporting) try f.keepAwake(.{ .idle = true, .sleep = true }, "Exporting video");
```

`idle` keeps the screen on and unlocked, `sleep` holds off suspend; `logout` and `user_switch` make the desktop ask
first. The reason is shown by the desktop (GNOME lists it when you try to log out or suspend).

**Why every frame.** It works like widget state: what a frame asks for is held, and the first frame `run` builds
without it lets go. There is no handle to forget, so nothing stays held after the work stops, whichever way it stops.
Calls in one frame are joined (an export and a player together hold both), keeping the first reason. Between frames
nothing changes: an app that builds no frames while a job runs in the background stays inhibited until it builds one
without asking. A frame built when the job ends (`ui.wake` from the worker) releases it.

**How it works.** After each frame is built, zui compares what it asked for with what is held. Something new sends
`Inhibit(parent_window, flags, {reason})` (flags: logout 1, user switch 2, suspend 4, idle 8), which returns a Request
object's path; letting go calls `org.freedesktop.portal.Request.Close` on it. A change while the call is still on its
way closes that Request as soon as the reply names it. The same flags as last time send nothing. When the app quits
(`ui.deinit` hangs up) the portal drops whatever its caller held. An error reply is logged at info and not retried
for the same flags.

Without `connectDesktop`, a session bus or a portal, and off Linux, `keepAwake` holds nothing.

## Notifications

An app tells the user something outside its window (a build finished, a download failed) with `f.notify`, and hears
which button they clicked in a later frame:

```zig
// Once, when the build finishes:
if (build_finished) try f.notify(.{
    .id = "build-done",
    .title = "Build finished",
    .body = "3 warnings",
    .icon = "dialog-information", // an icon theme name; none is the app's
    .priority = .normal, // low, normal, high, urgent
    .default_action = "show", // a click on the notification itself
    .buttons = &.{.{ .label = "Open log", .action = "open-log" }},
});

for (f.notification_actions) |*a| {
    if (std.mem.eql(u8, a.id(), "build-done") and std.mem.eql(u8, a.name(), "open-log")) openLog();
}

// Later, when it no longer applies (a new build started):
if (build_started) try f.withdraw("build-done"); // gone from the screen; its actions no longer heard
```

The id is the app's: sending the same id again replaces the notification, and `withdraw` takes it away. Each action
comes once, in the next frame `run` builds (the action wakes the loop), with the id it was picked on. A notification
is checked before anything is sent (`InvalidNotification`): ids, action names and labels up to 64 bytes, a title up
to 256, a body up to 4096, at most 3 buttons (what GNOME shows), no button named `default`, and no action starting with `app.` (the portal sends those to the app's exported actions, which zui doesn't have, not to `ActionInvoked`). Without
`connectDesktop`, a session bus, or off Linux, `notify` and `withdraw` return `NoPortal`.

**Which service.** A sandboxed app (Flatpak, seen by `/.flatpak-info`) goes through
`org.freedesktop.portal.Notification`: `AddNotification(id, {title, body, icon: ("themed", [name]), priority,
default-action, buttons})`, `RemoveNotification(id)` and the `ActionInvoked(id, action, parameter)` signal. An app on
the host talks to the notification server itself, `org.freedesktop.Notifications`, because the portal doesn't work
for it: the portal knows an app by its app id, a host process has none unless it runs in an `app-<id>-….scope` or
registers one, and on GNOME a notification with an empty app id is dropped. The portal still answers success (its
GNOME backend replies before gnome-shell does); gnome-shell then refuses the backend with `InvalidApp`. Checked by
hand on GNOME 50 with xdg-desktop-portal 1.21.

**How it works on the host.** `Notify(app_name, replaces_id, icon, title, body, actions, {urgency}, -1)` returns the
server's number for the notification, which zui keeps beside the app's id: sending the id again passes it as
`replaces_id`, `withdraw` calls `CloseNotification` with it. One withdrawn before its number came is closed when it
does. The default action is the action key `default`; buttons are `[action, label]` pairs. Priority becomes the
urgency hint (low 0, normal 1, high and urgent 2). The body is escaped (`&`, `<`, `>`), since servers read it as
markup. `ActionInvoked(number, action)` becomes an action for the app's id; `NotificationClosed` forgets the
number, so the same id later makes a new notification.

**Whose signals count.** The match rule (sent before the first notification) asks the bus for the signals of
whichever connection owns the service's name, but anyone on the bus can send us a signal directly. Signals are taken
only from the unique name that answered our last notification, and only for a notification we sent and haven't
withdrawn; the rest are ignored. (On GNOME the fdo name is owned by a small relay process that sends the signals on
to the caller; gnome-shell's own broadcasts come from another name and don't match.)

## Single instance

An editor opens files into the window already running rather than starting a second copy. `ui.singleInstance`, called
before the window opens, says which launch this is:

```zig
var ui = zui.Ui.init(gpa);
defer ui.deinit();
// The command line's files (args[1..]): relative paths, or URIs.
if (try ui.singleInstance(init.environ_map, "io.github.me.Editor", files) == .handed_off) return;
// The first instance: open the window and run.

// In build: what later launches asked, each once.
for (f.activations) |a| switch (a.kind) {
    .activate => {}, // launched again with no files: the window comes to the front
    .open => for (a.files) |path| try app.open(path), // "/abs/path", or an https/mailto URI
    .action => try app.run(a.action, a.parameter),
};
```

**How it works.** `singleInstance` connects to the session bus as `connectDesktop` does (it is the same connection,
`Ui.desktop`) and asks the bus for the app id with `RequestName(id, DO_NOT_QUEUE)`. The app id is a reverse DNS
name, which is also a valid D-Bus name.

- **The name is ours:** the app is the `first` instance. It exports `org.freedesktop.Application` at the path the
  [Desktop Entry spec](https://specifications.freedesktop.org/desktop-entry-spec/latest/dbus.html) makes from the
  id (a leading `/`, dots as slashes, dashes as underscores: `/io/github/me/Editor`): `Activate(platform_data)`,
  `Open(uris, platform_data)`, `ActivateAction(name, parameter, platform_data)`, plus `Introspect` and `Peer`.
  A call is answered at once and kept for the next frame `run` builds (it wakes the loop), as `f.activations`.
- **The name is taken:** the arguments become `file://` URIs (made absolute from this launch's working directory and
  percent-encoded, as RFC 8089 says; an argument that is a link `openUri` allows, `http`, `https`, `mailto` or `file`, passes as it is, and anything else, `/tmp/a://b` included, is a path) and go to the owner's `Open`, at most 64
  a call, or `Activate` when there are none. The answer is `handed_off`: the app exits without opening a window.
- **What else is handed on:** the second launch's working folder, as `a.cwd`, so the running app can resolve a
  relative path or open a terminal where the user was. Its environment (`a.environ`, `KEY=value` each) only when the
  app sets `ui.send_environment = true`: it is off by default, as GApplication's `SEND_ENVIRONMENT`, because the
  environment may hold secrets and goes to whoever owns the app's name on the bus. Both travel in
  `platform_data`, under GApplication's keys.
- **Anything else** (no session bus, an id that isn't one, a running instance that doesn't answer within 2 s):
  `first`, logged at info. The app runs as an instance of its own.

### URL schemes

A sign-in that comes back as `com.example.app:/callback`, or a link that opens the app at a place, needs the desktop
to launch the app with the URL and the running copy to receive it. The app declares the schemes it handles before
`singleInstance`:

```zig
ui.url_schemes = &.{"com.example.App"}; // reverse DNS names you control (RFC 8252 §7.1)
if (try ui.singleInstance(init.environ_map, "com.example.App", args) == .handed_off) return;
// A first launch's own argv: a URI of the app's scheme, or a file?
for (args) |a| if (zui.portal.application.isAppUri(a, ui.url_schemes)) try app.go(a) else try app.open(a);

// In build: a later launch's URI comes in `files` as it was sent.
for (f.activations) |a| if (a.kind == .open) for (a.files) |x| {
    if (x[0] == '/') try app.open(x) else try app.go(x); // a path starts with `/`, a URI never does
};
```

A scheme is declared only in reverse DNS form (a dot, RFC 3986's scheme characters: letters, digits, `+`, `-`,
`.`): `vscode:` style names without a dot are ignored, logged at warn. Matching ignores case, and the app receives
the scheme in lowercase (RFC 3986's canonical form: `com.example.app:/cb`), the rest as it came. A second launch
passes an argument with a declared scheme on as it is instead of making it a file path (one with a space or a control
character is dropped, never made a path, and not logged: it may carry a code), and the running app keeps such a URI
from `Open` (at most 4096 bytes, no control characters or spaces, UTF-8); every other scheme is still left out. `f.openUri` still refuses app schemes: the app receives them, it doesn't open them.

The desktop finds the app for a scheme through its `.desktop` file, named after the app id
(`~/.local/share/applications/com.example.App.desktop`):

```ini
[Desktop Entry]
Type=Application
Name=Example
Exec=example %U
MimeType=x-scheme-handler/com.example.app;
```

Write the MIME type in lowercase: desktop tools lowercase it. Then register it and try it:

```sh
update-desktop-database ~/.local/share/applications
xdg-mime default com.example.App.desktop x-scheme-handler/com.example.app
xdg-open 'com.example.App:/x'   # the running app hears it in f.activations
```

Any app can register the same scheme (RFC 8252 §8.6), so what comes with one is untrusted: check it as you would any
input (a sign-in checks its `state`).

**Coming to the front.** The launcher (the dash, a file manager) gives a new process an xdg-activation token in
`XDG_ACTIVATION_TOKEN`. The second launch passes it on as the `activation-token` platform data, and `run` hands it
to the window (`xdg_activation_v1.activate` with the window's surface), so the compositor may raise and focus it.
Planned for [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11) ([#564](https://github.com/forinda/z-ui/issues/564)): `ui.activation_window` names which of the app's windows it goes to; by default the
main one, or once it closed the first still open.

**Trust.** Any app on the session bus can call the exported object, so every call is checked before the app sees
it: the exact signature (`InvalidArgs` otherwise), at most 64 URIs of at most 4096 bytes, `file:` URIs on this host
only (decoded to paths), other links only with the schemes `openUri` allows (`http`, `https`, `mailto`; the rest
are left out), action names of GAction's characters up to 64 bytes, a string parameter up to 4096 bytes, a token of
printable ASCII up to 256 bytes (dropped otherwise). At most 16 calls wait between frames; more get
`LimitsExceeded`. A refused call leaves nothing behind.

## Tray icon

A background app (sync, chat, a timer) shows an icon in the panel's tray, with a menu, through the
[StatusNotifierItem](https://www.freedesktop.org/wiki/Specifications/StatusNotifierItem/StatusNotifierItem/)
protocol that KDE, GNOME's AppIndicator extension, waybar and others host. Like `keepAwake`, a frame asks for it,
every frame it should show:

```zig
const acts = [_]zui.Action{
    .{ .name = "app.show", .label = "Show window" },
    .{ .name = "app.pause", .label = "Pause syncing", .checked = app.paused },
    .{ .name = "app.quit", .label = "Quit" },
};
const shown = f.tray(.{
    .id = "org.example.Sync",
    .title = "Sync",
    .icon = zui.icons.lucide.refresh_cw, // or .icon_name = "emblem-synchronizing"
    .tooltip = "Sync",
    .tooltip_body = "3 files waiting",
    .status = if (app.failed) .needs_attention else .active,
    .menu = &.{ .{ .action = &acts[0] }, .{ .separator = true }, .{ .action = &acts[1] }, .{ .action = &acts[2] } },
});
for (f.tray_events) |e| switch (e) {
    .activate => app.show_window = true, // a click on the icon
    else => {},
};
for (try zui.action.dispatch(f, &acts)) |i| app.run(acts[i].name); // menu choices, with shortcuts
```

`shown` says whether a tray shows it: false before the tray answered, without `ui.connectDesktop` or off Linux, and
on desktops with no tray (stock GNOME). Without one the app runs on: no icon, a line logged at info.

**The menu** is the same `menu.Item`s as a window's menu: labels, separators, check marks, disabled items, one level
of submenus. An item's `action` stands for its label and state, and choosing it in the tray fires the action, heard by
`action.dispatch` with the shortcuts and the window's menus. `f.tray_events` also says which item was chosen
(`.chosen`: the item, the one in its submenu), along with clicks on the icon (`.activate`), middle clicks
(`.secondary_activate`) and scrolls (`.scroll`, 120 a notch).

**The icon** is a theme icon name (`icon_name`), which hosts prefer because it follows the user's theme, and/or a
`zui.icons.Icon` (`icon`), drawn by zui's renderer at 24 and 48 pixels in `icon_color` (the theme's text colour by
default) and sent as ARGB pixmaps. It's drawn again only when the icon or its colour changes. The panel's own colours
aren't known to the app, so pick a colour that reads on it.

**How it works.** After each frame of the main window is built, zui compares what it asked for with what it sent
last, part by part. The first tray asks the bus for a name of the process's own (`org.kde.StatusNotifierItem-<pid>-1`)
and calls `RegisterStatusNotifierItem` on `org.kde.StatusNotifierWatcher`, without waiting: its answer comes through
the frame loop like any reply. The item answers at `/StatusNotifierItem` (`org.kde.StatusNotifierItem`'s properties,
`Activate`, `SecondaryActivate`, `Scroll`) and its menu at `/MenuBar` (`com.canonical.dbusmenu`: `GetLayout`,
`GetGroupProperties`, `GetProperty`, `Event`, `EventGroup`, `AboutToShow`). A menu entry's id is its place in the
flattened menu plus one (0 is the menu). Later frames send only what changed: `NewTitle`, `NewIcon`, `NewToolTip`,
`NewStatus`, and a new menu as `LayoutUpdated` with the next revision, after which the host reads the layout again.
The first frame without a tray releases the name, and the watcher, following the name's owner, takes the icon away.

zui follows the bus's `NameOwnerChanged` for the watcher's name: a tray that starts after the app, or restarts (a
panel crashing), gets the item registered again. Every call from the bus is checked: its exact signature, the ids it
names, at most 1024 ids a call; the rest get `InvalidArgs` and are heard as nothing. At most 32 events wait between
frames.

## Global shortcuts

A music player's play and pause, a screenshot tool's key, a push-to-talk: shortcuts that work while another app has
the keyboard. A frame names the actions, every frame they should stay bound:

```zig
f.globalShortcuts(&.{play_pause, next_track}); // zui.Action values, with their shortcuts
```

Presses come in a later frame's `f.global_shortcuts`, by name, and fire through `action.dispatch` with the app's
other actions; a disabled action stays bound but isn't fired.

How it works: the [GlobalShortcuts portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.GlobalShortcuts.html).
`CreateSession`, then once its Request's `Response` names the session, `BindShortcuts` with each action's name as the
id, its label as the description and its shortcut as the preferred trigger ("CTRL+SHIFT+s", as the XDG shortcuts
spec writes it). The desktop may ask the user first, and may bind other keys. `Activated` signals are taken only from
the portal that answered, on our session, for ids we bound. The same list as last time sends nothing; a changed one
closes the session and opens another; the first frame without one unbinds. The portal closing the session binds
again. Without `connectDesktop`, the portal (GNOME before 48) or off Linux, nothing is bound, logged at info.

## Specs

- [D-Bus specification](https://dbus.freedesktop.org/doc/dbus-specification.html): type system, marshalling,
  message format, addresses, authentication, the message bus
- [OpenURI portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.OpenURI.html) and
  [Request](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Request.html)
- [FileChooser portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.FileChooser.html)
- [Screenshot portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Screenshot.html)
- [Inhibit portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Inhibit.html)
- [GlobalShortcuts portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.GlobalShortcuts.html)
- [Notification portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Notification.html)
  and the [Desktop Notifications specification](https://specifications.freedesktop.org/notification-spec/latest/)
- [RFC 3986 § 3.1](https://www.rfc-editor.org/rfc/rfc3986#section-3.1): URI schemes
- [Desktop Entry specification, D-Bus activation](https://specifications.freedesktop.org/desktop-entry-spec/latest/dbus.html):
  `org.freedesktop.Application` and its object path; [RFC 8089](https://www.rfc-editor.org/rfc/rfc8089): file URIs
- [xdg-activation-v1](https://wayland.app/protocols/xdg-activation-v1): activation tokens
- [StatusNotifierItem](https://www.freedesktop.org/wiki/Specifications/StatusNotifierItem/StatusNotifierItem/) and
  [StatusNotifierWatcher](https://www.freedesktop.org/wiki/Specifications/StatusNotifierItem/StatusNotifierWatcher/);
  [com.canonical.dbusmenu](https://github.com/AyatanaIndicators/libdbusmenu/blob/master/libdbusmenu-glib/dbus-menu.xml)

## Limits

- The session bus only, on Linux; the system bus and other transports (TCP) are not supported.
- `callWait` and the bus helpers block until the bus answers or their timeout; the frame loop uses `call`, then
  `receive` and `next` when the connection's fd is readable.
- Parent window: until [#685](https://github.com/forinda/z-ui/issues/685) (planned for zui v0.7.0) every portal
  call sends an empty `parent_window`. With it, the window is exported with xdg-foreign (`zxdg_exporter_v2`) and
  file dialogs, the color pick, opens and inhibits name it as `wayland:<handle>`, so the desktop opens them over
  the window, modal to it. The handle comes a frame after it's first asked for: a dialog asked for in the very
  first frame still has no parent. Without the protocol (some wlroots compositors) nothing changes.
- Opening: the app chooser isn't tied to the window (no xdg-foreign `parent_window`), so it may open behind it, and
  the opened app gets no activation token, so it may not take focus. The allowed schemes are a fixed list; an app
  can't add its own deep-link scheme yet.
- File dialogs: not tied to the window (no xdg-foreign `parent_window` yet), so they aren't modal to it and may open
  behind it. No `choices` (extra checkboxes and combos), `current_filter` or `current_file`, and the filter the
  user picked isn't reported. Only local files: a remote location the dialog offers comes back without a path and
  is left out. Checked against a fake portal only; the live dialog on GNOME and KDE is still to be checked by hand.
- Picking a color: the `version` is the portal frontend's, so a backend without `PickColor` (some wlroots setups)
  still offers it, and every pick fails. The picker isn't tied to the window (no `parent_window`). Other windows
  than the main one can't pick. Checked against a fake portal only; GNOME and KDE are still to be checked by hand.
- Keeping awake: the portal only. A desktop whose portal has no Inhibit (wlroots' `xdg-desktop-portal-wlr`) holds
  nothing; Wayland's `idle-inhibit-unstable-v1` on the window would cover idle there while the window shows. A new
  reason with the same flags isn't sent.
- Notifications: a themed icon name only (no image bytes or files); no action targets, sounds, categories or other
  version 2 portal keys; the activation token a click carries isn't used, so the window isn't raised. The body is
  escaped as markup for every server, so one without `body-markup` may show `&amp;`. At most 32 live notifications
  have their actions heard (the oldest is forgotten past that), and 32 actions wait between frames. A Snap talks to
  the notification server, like a host app.
- Single instance: over the session bus on Linux; Windows uses a user-only named pipe instead
  ([Windows](/how-it-works/windows#one-instance)), macOS none yet. URL schemes in reverse DNS form only; a first launch's own URL is the app's to read
  from its argv (`isAppUri`), not put in `f.activations`. The activation token is only the launcher's (`XDG_ACTIVATION_TOKEN`); a second launch
  from a terminal has none, so the running window may not come to the front.
  An action's parameter is kept only when it is one string. A running instance that hangs makes a second launch
  wait 2 s, then run on its own.
- Tray icon: Linux only, one per process, set from the main window's frames. A frame is built only for the window,
  so an app whose window is closed or minimized keeps its last tray, and hears clicks only when a frame is next built
  (running with no window is [#563](https://github.com/forinda/z-ui/issues/563)). No attention or overlay icons, no
  shortcuts shown in the menu, one level of submenus, at most 256 entries. KDE's activation token on a click is
  dropped, so a window shown from a click may not take focus. A click that lands while the menu is being replaced is
  read against the new menu. An icon is told apart by where its shapes are, not their data. Checked by hand on GNOME
  with the AppIndicator extension; KDE still to check.
- No introspection data (`Introspectable`) from the client itself; the [AT-SPI bridge](/how-it-works/screen-readers),
  the single-instance object and the tray item answer a minimal one for their objects.

API: [zui reference](https://forinda.github.io/z-ui/).

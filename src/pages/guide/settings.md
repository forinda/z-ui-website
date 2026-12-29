---
title: "Settings and files"
description: "Where a zui app keeps its files (XDG directories per app id) and how it saves its settings: a typed store in a small text file, read with budgets and written atomically; the window's size and state kept between launches."
group: "Start"
order: 7
---

# Settings and files

An app keeps settings the user picked, state like recent files or window sizes, data it made, and caches. zui gives
it the directories to keep them in, and a small store for settings.

## Where files go

`zui.paths.dirs(gpa, env, app_id)` gives four directories for the app, each ending in its
[app id](/how-it-works/design/features#app-plumbing), following the
[XDG Base Directory spec](https://specifications.freedesktop.org/basedir-spec/latest/):

| Directory | For | From | Else |
|---|---|---|---|
| `config` | settings the user would carry to another machine | `$XDG_CONFIG_HOME` | `~/.config` |
| `data` | files the app makes and keeps | `$XDG_DATA_HOME` | `~/.local/share` |
| `cache` | files the app can make again; safe to delete | `$XDG_CACHE_HOME` | `~/.cache` |
| `state` | state kept across runs: window geometry, history | `$XDG_STATE_HOME` | `~/.local/state` |

A relative value in one of these variables is invalid by the spec and ignored, as if it were unset. Nothing is
created until the app writes: `zui.paths.create(io, path)` makes a directory and its missing parents with mode 0700,
and saving settings does it for you. An app id that isn't a reverse DNS name (`InvalidAppId`) or no usable `$HOME`
(`NoHome`) is an error.

## The settings store

`zui.Settings` keeps booleans, integers, floats and strings by key:

```zig
var dirs = try zui.paths.dirs(gpa, init.environ_map, "org.example.App");
defer dirs.deinit(gpa);

// First launch: no file, an empty store. A file the user broke: start from the defaults.
// A file that can't be read (permissions, a disk error) is an error: saving defaults over it would lose it.
var settings = zui.Settings.load(gpa, init.io, dirs.config, "settings.toml") catch |e| switch (e) {
    error.Malformed, error.TooLarge => try zui.Settings.init(gpa, init.io, dirs.config, "settings.toml"),
    else => return e,
};
defer settings.deinit();

const wrap = settings.getBool("wrap") orelse true; // the app's default
try settings.setBool("wrap", !wrap);
try settings.setString("theme", "light");
try settings.save();
```

A getter gives null when the key isn't there or holds another type, so `orelse` supplies the default; `getFloat`
reads an integer too. Setting a key replaces what it held, of any type; `remove` drops it.

### The file

The file is `key = value` lines, a subset of [TOML](https://toml.io/en/v1.0.0): any TOML reader reads it (keys are TOML's dotted keys, so
each part is nonempty and a key can't also hold others: `window` and `window.width` can't both be set, `InvalidKey`) and a person
can fix it in a text editor, which JSON's punctuation and lack of comments make harder.

```text
# hand-written comments are fine
wrap = false
tab-width = 4
window.scale = 1.25
theme = "light"
font = "JetBrains Mono \"NL\""
```

Keys are `A-Z a-z 0-9 _ - .`; values are `true`/`false`, decimal integers, floats (`1.25`, `2e3`, `inf`, `nan`) and
double-quoted strings with TOML's escapes (`\"`, `\\`, `\n`, `\t`, `\uXXXX`, ...). Keys are written back in the order
they were read or first set.

### Reading it safely

The file can be edited by anyone with the user's account, so it is read like any untrusted input. It has budgets: at
most 256 keys, keys of 64 bytes, strings of 1024 bytes, and a file of about 1.6 MiB (every key at its longest, every
string byte escaped). Anything over is `TooLarge`; a bad line, value or escape, a key twice, or bytes that aren't UTF-8
is `Malformed`. Either way the app gets an error, never a crash, and can start from the defaults. The parser is tested
with every prefix of a file, every byte flipped and random input.

### Saving it safely

`save` writes a temporary file in the same directory, syncs it to disk and renames it over the old file, so a crash
leaves the old settings or the new ones, never half a file. The file is mode 0600 and the directory 0700: settings may
hold things other users shouldn't read.

## Window size and state

An app usually wants to open at the size the user left it, maximized if it was. `zui.WindowState` saves that in the
settings store and gives it back; the app calls it, nothing happens on its own:

```zig
var window = try zui.Window.openFromEnv(gpa, init.environ_map, "Notes", null);
defer window.close();
try window.setLimits(.{ .min_width = 480, .min_height = 320 }); // logical pixels, 0 for none

// Before the first frame: last launch's size, else the app's own.
if (zui.WindowState.load(&settings)) |ws| try ws.apply(&window) else try window.setSize(1024, 768);

try ui.run(init.io, &window, &app, App.build);

try zui.WindowState.of(&window).save(&settings); // window.width, window.height, window.maximized
try settings.save();
```

How it works:

- **The size to come back to.** The window keeps its last *floating* size: the size of the last configure that wasn't
  maximized, fullscreen or tiled. `WindowState.of` saves that, so a window closed while maximized still comes back
  to its old size when the user unmaximizes it next time. The same size is used when the compositor leaves the size
  to the app (a configure of 0 × 0, as GNOME sends after unmaximizing).
- **An initial size.** `window.setSize(w, h)` sets that floating size. On Wayland the compositor usually leaves a new
  window's size to the app, so called before the first frame it is the size the window opens at; a size the
  compositor sets (a tiling compositor) wins. Without it the window opens at 800 × 600.
- **Limits.** `window.setLimits` sends xdg_toplevel's `set_min_size` and `set_max_size`; the compositor keeps the
  user's resizes within them, and a size zui picks is kept within them too. A side whose min equals its max is
  fixed: zui's resize borders leave it out. Negative values are 0, sides over 16383 are cut, a max below its min
  is raised to it.
- **Fullscreen and maximized.** Set `f.window_request = .fullscreen` (or `.unfullscreen`, `.maximize`,
  `.unmaximize`) in a frame; the compositor decides, and `f.window.state` says what it did. zui hides its title bar
  while fullscreen.
- **Bad saved values.** The file is something a person can edit. A width or height that is missing, not an integer,
  or 0 or less makes `load` give null (the app's defaults are used); a side over 16383 is cut to it; a
  `window.maximized` that isn't a bool is false.

The headless window does the same: it records the requests, resizes to `setSize`
and keeps its resizes within the limits, so this is tested without a screen.

## Recent files

Desktop apps add what they open to the user's recent files, so file choosers and launchers offer them again.
`zui.recent` keeps the list every desktop reads, freedesktop's `recently-used.xbel`:

```zig
try zui.recent.add(gpa, io, env, .{
    .path = "/home/me/notes.txt",
    .mime = "text/plain",
    .app_id = "org.example.Notes",
});

var got = try zui.recent.list(gpa, io, env, "org.example.Notes");
defer got.deinit();
for (got.items) |item| {
    // item.path, item.mime, item.modified: newest first
}
```

`add` reads the file, puts the path's bookmark at the end with its modified time now and this app counted once
more, keeps every other app's entries, holds the list to 1000 (the least recently modified go) and writes it again
atomically. `list` gives the files that name the app, newest first; other apps' and links that aren't files are left
out.

The file belongs to every app, so it is read with care: past 4 MiB, not XBEL, or there and unreadable, `add` writes
nothing and returns why (`TooLarge`, `Malformed`, `Unreadable`), leaving the user's file as it was. Off Linux, `add`
logs that it does nothing and `list` is empty.

## Limits

- **macOS uses XDG's layout.** On Windows config and data go under `%APPDATA%` and cache and state under
  `%LOCALAPPDATA%`, in folders only the user can open ([Windows](/how-it-works/windows#the-apps-folders)). macOS
  (`~/Library/Application Support`, `~/Library/Caches`) gets its own with its backend (zui v1.0); until then it uses
  the XDG layout under `$HOME`.
- **Scalars only.** No lists or tables; keys with dots (`window.width`) group related values.
- **Comments aren't kept.** Saving writes the store's values; comments and layout in a hand-edited file are lost.
- **The directory isn't synced after the rename,** so a power cut right after saving may bring back the old file
  (never a broken one).
- **Loading blocks.** The file is small and read once at startup, on the caller's thread.
- **No window position.** Wayland doesn't let a client place its window or learn where it is; the compositor does.
  `WindowState` saves the size and maximized state only.
- **One window's state.** The keys are fixed (`window.width`, `window.height`, `window.maximized`); several windows
  come with [#230](https://github.com/forinda/z-ui/issues/230).
- **Fullscreen on the compositor's output.** `.fullscreen` doesn't pick a monitor.
- **Recent files: the touched entry is written again.** Its icon, private flag and other apps' metadata in it
  aren't kept; another app writing at the same moment can lose its change (the last write wins, as with GTK).

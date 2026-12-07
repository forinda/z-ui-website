---
title: "Settings and files"
description: "Where a zui app keeps its files (XDG directories per app id) and how it saves its settings: a typed store in a small text file, read with budgets and written atomically."
group: "Start"
order: 4
---

# Settings and files

An app keeps settings the user picked, state like recent files or window sizes, data it made, and caches. zui gives
it the directories to keep them in, and a small store for settings.

## Where files go

`zui.paths.dirs(gpa, env, app_id)` gives four directories for the app, each ending in its
[app id](/design/features#app-plumbing), following the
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
var settings = zui.Settings.load(gpa, init.io, dirs.config, "settings.toml") catch
    try zui.Settings.init(gpa, init.io, dirs.config, "settings.toml");
defer settings.deinit();

const wrap = settings.getBool("wrap") orelse true; // the app's default
try settings.setBool("wrap", !wrap);
try settings.setString("theme", "light");
try settings.save();
```

A getter gives null when the key isn't there or holds another type, so `orelse` supplies the default; `getFloat`
reads an integer too. Setting a key replaces what it held, of any type; `remove` drops it.

### The file

The file is `key = value` lines, a subset of [TOML](https://toml.io/en/v1.0.0): any TOML reader reads it and a person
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

## Limits

- **XDG everywhere.** Windows (`%APPDATA%`, `%LOCALAPPDATA%`) and macOS (`~/Library/Application Support`,
  `~/Library/Caches`) get their own directories with their backends (zui v1.0); until then the XDG layout under
  `$HOME` is used on every system.
- **Scalars only.** No lists or tables; keys with dots (`window.width`) group related values.
- **Comments aren't kept.** Saving writes the store's values; comments and layout in a hand-edited file are lost.
- **The directory isn't synced after the rename,** so a power cut right after saving may bring back the old file
  (never a broken one).
- **Loading blocks.** The file is small and read once at startup, on the caller's thread.

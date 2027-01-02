---
title: "Debugging a running app"
description: "Turning on a zui app's debug server with ZUI_DEBUG=1 and driving it from the zui command line: its windows, tree, screenshots, logs and events, taps and keys, actions and values."
group: "Start"
order: 17
---

# Debugging a running app

Every zui app can answer questions about itself while it runs: what it shows, what it logged, what it heard. `zui`,
a command line in the spirit of Android's `adb`, asks them. It talks to the app's
[debug server](/how-it-works/debug-server), a socket only you can open.

## Start the app with ZUI_DEBUG=1

```sh
ZUI_DEBUG=1 zig build run
```

On Windows, in PowerShell:

```powershell
$env:ZUI_DEBUG = "1"; zig build run
```

With `ZUI_DEBUG` set (to anything but empty or `0`), `Ui.run` starts the debug server and logs where it listens:

```text
info: debug server listening on /run/user/1000/zui/org.example.Notes-12345.sock
```

That works in Debug builds without any code. A release build ignores the variable unless the app allows it in its
root file:

```zig
pub const zui_options: zui.Options = .{ .debug_server = .allow }; // .auto (Debug builds only), .allow, .never
```

With `.never`, or any release build left at `.auto`, none of it is compiled in. A release build that allows it
starts its server **read-only** ([#1148](https://github.com/forinda/z-ui/issues/1148)): a client can read the tree,
logs, screenshots and timings, but not click, type or set values. `ZUI_DEBUG=write` lifts that where the app
allows it. While any client is connected, a thin bar runs across the top of the window: amber when it may write,
blue when it only reads, so nobody is driven without seeing it.

## Build the command line

```sh
zig build zui-cli      # in z-ui: zig-out/bin/zui
```

## Find the app

```sh
$ zui devices
org.example.Notes	12345	Notes — todo.txt
```

`devices` lists the apps running with a debug server: app id, pid and the main window's title (64 at most; stderr
says how many more weren't listed). When one app runs, every other command talks to it. With several, name one with `-a`, by app id or pid:

```sh
zui -a org.example.Notes tree
zui -a 12345 shot notes.png
```

## The commands

| Command | Does |
|---|---|
| `devices` | the apps running: app id, pid, title |
| `about` | the app: id, pid, zui version, main window's title, how many windows |
| `windows` | its windows: id (0 is the main one), size, which has the keyboard, title |
| `tree [-w id]` | its semantic tree: every widget's role, label, value, state and place |
| `audit [-w id]` | the [accessibility audit](/guide/testing#accessibility-audit) of its next frame |
| `stats` | performance numbers: frame times, cache hits |
| `shot [-w id] <out.png>` | a screenshot |
| `wait` | until the app has handled everything and drawn its last frame |
| `tap [-w id] <target>` | a click at the target's centre |
| `scroll [-w id] [-m ctrl+shift] <target> <dy> [dx]` | the pointer over the target, then a scroll by pixels, `-m` the modifiers held (Ctrl+wheel zoom) |
| `type [-w id] <text>` | text, as if typed |
| `key [-w id] <ctrl+shift+s>` | a key with its modifiers, typing nothing |
| `logs [-l level] [-s scope,...]` | its log, then each new line as it comes |
| `events [--kinds k,...] [-w id]` | what it heard and did, then each new event as it comes |
| `action [-w id] <name>` | fires one of its [actions](/how-it-works/reference/actions) |
| `get <name>`, `set <name> <value>` | its [console values](/how-it-works/debug-server#console) |
| `methods` | its [own methods](/how-it-works/debug-server#app-methods): name, whether it writes, what it does |
| `call <app.name> [json]` | one of them, its params a JSON object (`{}` when left out); prints its result |
| `frames` | each frame's times by phase (build, layout, render, present) and why it was built: the last ones, then new ones as they come, until the app goes away (as `logs` and `events`) |
| `counts [on\|off\|reset]` | how often each builder node was built, skipped, and its time |
| `overlay <damage\|widgets\|all\|off>` | outlines over the window: what each frame repainted, each widget's region |
| `profile start`, `profile stop <out.json> [--budget ms]` | a profile as Chrome trace JSON (open it in Perfetto); exits 1 past the budget |
| `perf [--budget ms]` | a performance audit of the last frames (codes 4001 to 4005) |
| `inspect <on\|off\|x,y>` | what's at a point: the builder node (kind, style, text), the widget's region and state, the semantic node |
| `record` | the input from now on, as JSON lines |
| `replay <file>` | a recording played back, a frame's wait after each step |

`-w` names a window by the id `windows` gives; without it, the main window.

A script, with `wait` between steps so each sees the last one's result:

```sh
zui tap "New Task"
zui type "Buy milk"
zui key enter
zui wait
zui tree | grep "Buy milk"
```

## Targets

`tap` and `scroll` take a target, found in the tree:

- **A label:** `zui tap Save` clicks the node labelled "Save".
- **A role and a label:** `zui tap button:Save`, when a label and a heading share the name. The role is the tree's
  own name for it (`button`, `checkbox`, `tab`, `list_item`...). A label with a colon in it (`zui tap "Note: draft"`)
  is a label as it is, unless the part before the colon is a role's name.
- **A point:** `zui tap 120,48`, in the window's pixels.

`tap` and `scroll` wait for their target ([#1147](https://github.com/forinda/z-ui/issues/1147)): the one node named,
in view, enabled, at the same place on two looks a frame apart, and on top at its centre. `--timeout ms` (5000 by
default) says how long; if it never settles, the command says why once and exits. `--timeout 0` looks once: the node
must be the only one named, in view and enabled, but it isn't checked to stay put or to be on top. So a script no
longer needs a `wait` before each tap.

Nodes out of view, clipped away or of no size, are passed over: a click there would land on something else. A target
that names no node, or several, is an error (exit 4) listing what matched and counting those out of view, so a script
never clicks the wrong one.

## Logs and events

`logs` prints the lines the app kept, then follows: each new line as it is logged, until you stop it or the app
goes away. `-l warning` keeps warnings and errors; `-s wayland,net` keeps those scopes. The app's own `std.log` lines
are there when it routes them through zui:

```zig
pub const std_options: std.Options = .{ .logFn = zui.debug.logFn };
```

`events` does the same for what the app heard and did: input, frames shown, focus moving, windows opening and
closing, actions fired, messages and portal answers. `--kinds key,focus,action` keeps those. Typed text is a kind of
its own, `text`, sent only when asked for (`--kinds text`) and never for a password field.

Times are shown in UTC (`14:05:09.120`), whatever the machine's zone. An app that stops answering (stopped in a
debugger, stuck) ends `logs` and `events` with exit 3 after 30 s.

Text from the app (labels, titles, log lines) is printed as it is, but control characters, DEL, C1 and newlines among
them, are shown escaped (`\x1b`, `\x0a`): a log line can't move the terminal's cursor, clear it, set its title or pass
for another line.

## Values

`get zoom` shows one of the app's [console values](/how-it-works/debug-server#console) and its kind; `set zoom 1.5`
sends the value as that kind: `true` or `false`, an integer, any finite number for a float (`2` is 2.0), or text as
it is written.

## For scripts

`--json` prints each reply as the app sent it, for `jq` and the like; `zui --json devices` prints one array of
`{"app_id", "pid", "path", "about"}` (`about` null for an app that doesn't answer). The exit code says how it went:

| Code | Means |
|---|---|
| 0 | done |
| 1 | the app refused (its message on stderr), or answered something that doesn't read |
| 2 | the command line was wrong, or there's no `XDG_RUNTIME_DIR` (on Windows `LOCALAPPDATA`) to find apps in |
| 3 | no app running, several and none named, or the app not answering or gone |
| 4 | a target not in the tree, or not the only one |

## From an agent

The same server is there for AI tools as MCP: `zui-mcp` with no argument finds the one app running. See
[For agents: MCP](/how-it-works/debug-server#for-agents-mcp).

## Diagnostics

What zui tells you (an accessibility finding, a style's contrast, a Debug check, a slow frame) is one record with a
stable code ([#1140](https://github.com/forinda/z-ui/issues/1140)): `ZUI-1001` and on for the audit's rules, 2xxx
styles and themes, 3xxx Debug checks, 4xxx performance. Each code has a summary, why it matters and the fix. They're
logged as lines, written as JSON or SARIF for CI (`zui.diagnostic`), and the debug server keeps the last 64
(`diagnostics`).

Debug builds check what types can't see ([#1141](https://github.com/forinda/z-ui/issues/1141)), each said once with
its fix: a path's segments on the caller's stack, two nodes built with one id, a builder widget its parent left no
room.

## zui dev

`zui dev [--step name] <app> [args]` is a development loop on Linux
([#1149](https://github.com/forinda/z-ui/issues/1149)). It runs `zig build` (or the step named), starts the app,
and looks at the project's files twice a second. When a `.zig` file changes it builds again: if the build works, the
app saves its focus and scroll offsets (in `.zui/dev.state` in the project folder; add `.zui/` to `.gitignore`),
quits and starts again where it was. If the build fails, the running app stays and shows the errors in a bar over
its window until a build works. Any other file changed builds again too, and the app starts again only when its program changed. A screen or
styles file (ZON) reloads in place only when the app loads it at run time, through
[`builder.Live`](/guide/building-screens#screens-as-files) or [`zui.LiveStyles`](/guide/styles-as-data); one
compiled in with `@import` restarts the app like code.

## Limits

- Linux and Windows, and only your own apps: the socket is in your runtime directory, mode 0600 (on Windows in
  `%LOCALAPPDATA%\zui`, a folder only you can open).
- An app running in another pid namespace (a sandbox) is listed while its socket still answers, but its pid there
  may not be the one you see.
- `zui dev` is Linux only and polls the files rather than watching them.
- No breakpoints or memory: the server shows what the app draws, logs and hears, and the values it registers, nothing
  else of it.

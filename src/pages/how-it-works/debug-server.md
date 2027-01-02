---
title: "Debug server"
description: "Driving a running app from outside over a Unix socket: screenshots, the semantic tree, injected input, its logs and events, its actions and values, over JSON-RPC, from the zui command line, and as MCP tools for agents."
group: "Tools"
order: 1
---

# Debug server

A running app can be driven from outside: a test, a script, the [`zui` command line](/guide/debugging) or an agent
asks for a screenshot or the semantic tree, reads the app's log and what it heard, clicks, types and scrolls, fires
its actions and sets its values.

## Turning it on

It is never on unless asked for. The simplest way is the environment:

```sh
ZUI_DEBUG=1 ./my-app
```

With `ZUI_DEBUG` set (not empty, not `0`) and no server of the app's own, `Ui.run` starts one and logs where it
listens:

```text
info: debug server listening on /run/user/1000/zui/org.example.Notes-12345.sock
```

What the variable may do is the app's choice, in its root file:

```zig
pub const zui_options: zui.Options = .{ .debug_server = .auto };
```

- `auto` (the default): in Debug builds only, so a release app is never debuggable by the variable alone.
- `allow`: in any build.
- `never`: not at all, and none of it is compiled in.

An app can also start one itself, whatever `zui_options` says:
`var server = try zui.DebugServer.listen(gpa, path); ui.debug = &server;`. swala does when built with
`zig build -Ddebug-server` (in [forinda/swala](https://github.com/forinda/swala)).

A child the app spawns (`ui.sources.spawn`) doesn't inherit `ZUI_DEBUG`, so a zui child doesn't start a server of its
own; an app that wants one passes it in the child's `environ`.

## Finding running apps

The server started for `ZUI_DEBUG` listens at `$XDG_RUNTIME_DIR/zui/<app id>-<pid>.sock` (on Windows
`%LOCALAPPDATA%\zui\<app id>-<pid>.sock`, [Windows](/how-it-works/windows#the-debug-server)), the way
[`adb devices`](https://developer.android.com/tools/adb) finds phones: a tool lists that directory to find every app
running. The app id is `Ui.app_id` (set by `singleInstance`), cleaned to letters, digits, `.`, `_` and `-`, else the
program's name.

- **Only yours.** The directory is made mode 0700 and must be the user's own, not a link; the socket is 0600. A
  listing passes over anything else in it.
- **Never /tmp.** On Linux, with no absolute `XDG_RUNTIME_DIR` there is no server for the variable (logged at info);
  on Windows, with no absolute `LOCALAPPDATA`, which every user's session has.
- **Stale sockets.** A socket whose pid is gone is removed by the next listing, unless it still answers: an app in
  another pid namespace (a sandbox) has a pid this one doesn't see, and keeps its socket.

The `about` method says which app answered: `{app_id, pid, version, title, windows}`, zui's version, the main
window's title and how many windows are open.

## Protocol

[JSON-RPC 2.0](https://www.jsonrpc.org/specification), one message per line (newline-delimited JSON). Positions are
pixels, as the app's events have them. A request without an `id` is a notification: it runs, nothing is sent back.

A client's requests run in the order sent, so a script can write several at once: after a `screenshot` or
`wait_idle`, the lines behind it wait until it is answered. `click`, then `wait_idle`, then `tree` gives the tree after
the click.

| Method | Params | Result |
|---|---|---|
| `screenshot` | | `{"png": base64, "width", "height"}`: the next frame, drawn whole |
| `tree` | | the semantic tree: `[{role, label, value, description, state, bounds, parent, depth}]` from the last frame |
| `click` | `x`, `y`, `button` (`left` default) | `true`, after the pointer moved there, pressed and released |
| `type` | `text` (at most 4096 bytes) | `true`; text events, as a keyboard or input method sends |
| `key` | `key` (`zui.Key` name: `enter`, `a`, `page_down`), `mods` (`["ctrl", "shift", "alt", "super"]`) | `true`; a press and a release, no text |
| `scroll` | `x`, `y`, `dx`, `dy`, `mods` | `true`; the pointer moves there, then scrolls by (dx, dy) pixels with `mods` held, as `key`'s (`["ctrl"]`: Ctrl+wheel zoom) |
| `wait_idle` | | `true`, once the app has handled everything and has no frame left to draw |
| `stats` | | performance numbers: `frames` (shown, and the p50/p95/p99/max of the last 240 frames' `build_us`, `render_us`, `present_us`, `total_us`), `caches` (glyphs: entries, bytes, hits, misses; text runs: entries, hits, misses; widget state), `app` (what the app adds) |
| `audit` | | the next frame's [accessibility findings](/guide/testing#accessibility-audit): `[{rule, criterion, role, label, bounds, detail}]` |
| `windows` | | the open windows: `[{id, title, width, height, focused}]`, the main one's id 0 |
| `about` | | `{app_id, pid, version, title, windows}` |
| `logs` | `level`, `scopes`, `last`, `follow` | the log lines kept; see [Logs](#logs) |
| `events` | `kinds`, `window`, `last`, `follow` | what the app heard and did; see [Events](#events) |
| `actions`, `fire` | `name` for `fire` | the app's actions, and one run; see [Console](#console) |
| `values`, `get`, `set` | `name`, `value` for `set` | the app's values; see [Console](#console) |
| `methods` | | the app's own methods: `[{name, description, params, writes}]`; see [App methods](#app-methods) |
| `app.<name>` | the method's own | one of them; its result as the app wrote it |
| `hello` | `name` | tells the app who is connected: `{read_only}`; see [Who is connected](#who-is-connected) |

**Several windows.** `screenshot`, `tree`, `click`, `type`, `key`, `scroll`, `audit`, `events`, `actions` and `fire`
take `window`, an id from `windows`; left out, the main window, so clients written for one window keep working. A
window that isn't open is `invalid params`.

An app adds its own numbers to `stats` with `ui.stats_hook`: the size of its caches, how long its background jobs
took, memory by area (`zui.stats.Counting`, an allocator that counts bytes in use, their peak and allocations).

```zig
fn write(ctx: *anyopaque, w: *std.json.Stringify) !void {
    const app: *App = @ptrCast(@alignCast(ctx));
    try w.objectField("buffers");
    try w.write(app.buffers_memory); // a zui.stats.Counting
}
ui.stats_hook = .{ .ctx = &app, .write = write };
```

The widgets example at 1920x1080 (scale 2), the pointer moving over it, release build: a frame that changes
a hover takes 0.34 ms at the median (build 0.06, render 0.28); the first, drawn whole, 36 ms. The run cache
answered 99.6% of lookups, the glyph cache 96.5%.

Try it with a socket tool:

```sh
echo '{"jsonrpc":"2.0","id":1,"method":"tree"}' | socat - UNIX-CONNECT:$XDG_RUNTIME_DIR/zui/org.example.Notes-12345.sock
```

## Logs

The app's log lines are kept in a ring of the last few thousand (256 KiB), as `adb logcat` keeps Android's. An app
routes its `std.log` through it with zui's log function, which keeps each line and then writes it to stderr as
std's default does:

```zig
pub const std_options: std.Options = .{ .logFn = zui.debug.logFn };
```

An app with a `logFn` of its own calls `zui.debug.record` from it. Lines come from any thread; each is cut at 1024
bytes on a character, and bytes that aren't UTF-8 become U+FFFD.

`logs` answers `[{seq, time, level, scope, text}]`, oldest first, `time` in ms since 1970:

- `level`: the least severe wanted (`error`, `warning`, `info`, `debug`; `debug` by default);
- `scopes`: only these (at most 16; all by default);
- `last`: the newest n (at most 10000);
- `follow: true`: later lines come as `log` notifications (`{"method": "log", "params": {seq, time, level, scope,
  text}}`) until the connection ends or another `logs` replaces it.

A follower that reads slowly holds nothing up: lines are streamed only while it has under 64 KiB unread, and those
the ring lets go meanwhile are counted in a `dropped` notification, `{stream: "logs", count}`. The connection stays.

## Events

`events` is the same for what the app heard and did: `[{seq, time, kind, window, ...}]`, oldest first, with the
same `last`, `follow` (`event` notifications) and `dropped` (`{stream: "events", count}`), and these kinds:

| Kind | What |
|---|---|
| `pointer`, `scroll`, `key`, `touch`, `pen`, `gesture`, `resize`, `close`, `drag`, `paste` | input as frames took it: an event's `type` and fields; no clipboard or drop data, a drag its types |
| `text` | text typed, preedits, and keys that type (a letter, digit, space, punctuation with no Ctrl, Alt or Super) |
| `frame` | a frame shown: build, render and present times (ns), damage |
| `focus` | the focus moving: the role and label of what has it |
| `window` | a window opening or closing; with `active`, the keyboard moving between the app's windows, the one losing it first |
| `action` | an action fired |
| `message` | a [screen builder](/guide/building-screens) message, by its tag |
| `portal` | a portal's answer: what and how it went, never the paths or secrets |
| `app` | the app's own: `name` and `data`, the JSON it gave (`f.debugEvent`) |

`kinds` picks some; left out, all but `text`. `window` keeps one window's.

**Typed text is private.** What someone types may be a message or a password, so `text` is kept only while a client
follows it, and never in a reply's backlog. Shortcuts and keys that type nothing (Enter, Tab, arrows, Ctrl+S) stay
`key`. Nothing routed to a password field is kept, its keys included, even in the frame it is disabled.

## Console

A console of the app: its actions to run and the values it chooses to show.

- `actions` → `[{name, label, shortcut, enabled, checked}]`, the app's [actions](/how-it-works/reference/actions) as the window's
  last frame dispatched them. Names over 1024 bytes or not UTF-8 aren't listed.
- `fire {name}` runs one in the window's next frame, as a menu item would. An unknown or disabled one is refused.
  It is checked against the last frame's list, so one that is disabled or gone by the frame that runs it is answered
  `true` and then left out. The frame that hears it is built again before it is shown, so the screen shows what the
  action did.

Values are what the app registers, each with a getter and, if it may be set from outside, a setter:

```zig
try ui.values.add("zoom", app, App.zoomOf, App.setZoom);
try ui.values.add("frames", app, App.framesOf, null); // read-only
```

A getter returns `bool`, `i64`, `f64` or `[]const u8`, which fixes the value's kind; a setter takes the same and may
refuse with any error.

- `values` → `[{name, kind, value, writable}]`.
- `get {name}` → one of them; text past 4096 bytes is cut on a character, with `cut: true`.
- `set {name, value}`: the value is checked first (read-only refused before its kind; an `int` within `i64`, a
  `float` finite, text valid UTF-8 of at most 4096 bytes), then the app's setter runs on the frame thread, before the
  next frame. A refusal's error name is told.

A `zui.State` names itself with `expose`: read as `peek`, set as `set`, so the windows that read it are built again.
Bools, integers (within an `i64`; a set outside the State's own type refused), floats and enums (by name) only;
`deinit` takes the name back.

```zig
try app.count.expose("count"); // zui set count 7
```

Nothing else of the app is reachable: no memory, no code, only what it registered.

### App methods

An app with data of its own, a designer's document or an editor's buffers, registers methods that read or change it,
each named `app.<name>` with a description and a [JSON Schema](https://json-schema.org/) for its params:

```zig
try ui.methods.add(.{
    .name = "app.document",
    .description = "The open document as JSON.",
    .params = "{\"type\":\"object\",\"properties\":{}}",
}, app, App.documentJson);

try ui.methods.add(.{
    .name = "app.rename_node",
    .description = "Renames a node.",
    .params = "{\"type\":\"object\",\"properties\":{\"id\":{\"type\":\"integer\"},\"name\":{\"type\":\"string\"}},\"required\":[\"id\",\"name\"]}",
    .writes = true,
}, app, App.renameNode);

fn renameNode(app: *App, call: *zui.debug.Methods.Call) !void {
    const id = call.params.get("id") orelse {
        call.why = "give an \"id\"";
        return error.InvalidParams;
    };
    // ... change the document ...
    try std.json.Stringify.value(.{ .renamed = true }, .{}, call.out);
}
```

A handler runs on the frame thread between frames, so it may read and change the app's state; one marked `writes`
has a frame built after it. What it writes to `call.out` is its result (nothing is `null`); an error it returns goes
back to the client with `call.why` as its message, else the error's name.

What a client sends is checked before a handler sees it: params must be an object nested at most 32 deep. A result
past 1 MiB or not JSON is refused. The schema is the app's, checked to be a JSON object when added; params aren't
validated against it, so a handler checks what it reads. Names are `app.` then letters, digits, `_`, `-` and `.`, at
most 64 bytes; a handler may add or remove methods, its own too, while it runs.

### App events

`f.debugEvent(name, json)` tells clients following `events` something of the app's own, as kind `app`:

```zig
try f.debugEvent("node.changed", "{\"id\":7}");
```

The name is 1 to 64 of letters, digits, `_`, `-` and `.`; the JSON one value of at most 768 bytes, else
`error.InvalidEvent`. Nothing is allocated past the server's ring, and nothing is told without a debug server or in
a frame built again. An agent follows `events {kinds: ["app"]}` instead of polling.

### Who is connected

An app open to agents can say one is there and let its user refuse changes. A client may name itself:
`hello {name}` (1 to 64 printable ASCII). The app lists the clients connected now:

```zig
var buf: [zui.debug.Server.max_clients]zui.debug.Server.ClientInfo = undefined;
if (ui.debug) |d| for (d.clientList(&buf)) |c| {
    // c.pid (0 unknown), c.name (empty until its hello), c.last_write_ms (0 never)
};
```

`ui.debug_read_only = true` refuses `click`, `type`, `key`, `scroll`, `fire`, `set` and app methods marked `writes`,
each answered "the app is read-only to debug clients". Other requests are answered as before, app methods not marked
`writes` included: the server runs their handlers whatever they do. Mark every method that changes the app with
`writes`. An action a client fired just before is dropped, not run; a click, key or text it sent before is already the
window's input, like the user's own, and is heard.

## Good to know

- Requests are input like any other: an injected click is indistinguishable from a real mouse.
- `screenshot` and `wait_idle` work with the window hidden: the frame is built off screen.
- Bad requests get JSON-RPC errors. Line size, buffered data and clients are all capped, so a misbehaving client
  can't stall the app. Linux and Windows.

## For agents: MCP

`zui-mcp` is an [MCP](https://modelcontextprotocol.io/specification) server on stdio that exposes the methods above
as tools: `screenshot`, `tree`, `click`, `type`, `key`, `scroll`, `stats`, `wait_idle`, `audit`, `windows`, `logs`,
`events`, `about`, `actions`, `fire`, `values`, `get` and `set`, then the app's own methods, each a tool named with
`-` for `.` (`app.rename_node` is `app-rename_node`) whose `inputSchema` is the schema it registered. That way no two
methods share a tool name, and a name never passes to another method as methods come and go; a method whose name has
a `-` of its own isn't listed. Each tool call
becomes a debug request of the same name, its arguments the params. `logs` and `events` don't follow (a tool answers once), and `events` offers no
`text`. Screenshots come back as image content, the rest as the debug server's JSON in text; a debug server error,
or no app listening, is a tool result with `isError`.

```sh
zig build                       # in z-ui: builds zig-out/bin/zui-mcp
ZUI_DEBUG=1 zig build run       # in the app
```

With no argument, zui-mcp talks to the one app running with a socket in `$XDG_RUNTIME_DIR/zui` (on Windows
`%LOCALAPPDATA%\zui`). Claude Code:

```sh
claude mcp add my-app -- /path/to/z-ui/zig-out/bin/zui-mcp
```

Or any client's JSON config:

```json
{ "mcpServers": { "my-app": { "command": "/path/to/z-ui/zig-out/bin/zui-mcp" } } }
```

A socket given as the argument, or in `$ZUI_DEBUG_SOCKET`, names the app instead. With neither, and no app or several
running, zui-mcp exits with what it found: 2 when there's no `XDG_RUNTIME_DIR` (on Windows `LOCALAPPDATA`) to look in, 3 for none or several
(those listed, and how many in all). Each call opens its own connection, so the adapter outlives the app's restarts.
A call waits at most 30 s for its reply.

---
title: "Debug server"
description: "Driving a running app from outside over a Unix socket: screenshots, the semantic tree and injected input, over JSON-RPC, and as MCP tools for agents."
group: "Tools"
order: 1
---

# Debug server

A running app can be driven from outside: a test, a script, or an agent asks for a screenshot or the semantic tree,
and clicks, types and scrolls.

## Turning it on

It is never on by default. An app turns it on (`Ui.debug`); swala does when built with `zig build -Ddebug-server` (in
[forinda/swala](https://github.com/forinda/swala)), and logs where it listens:

```text
info: debug server listening on /run/user/1000/swala-12345.sock
```

Another app sets it up itself: `var server = try zui.DebugServer.listen(gpa, path); ui.debug = &server;`.

The socket lives in `XDG_RUNTIME_DIR` (the user's own directory) and is made mode 0600: only the user can connect.
There is no network listener. `listen` replaces a socket left by a crash (one nobody answers on), never a file or a
live server's socket (`AddressInUse`).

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
| `scroll` | `x`, `y`, `dx`, `dy` | `true`; the pointer moves there, then scrolls by (dx, dy) pixels |
| `wait_idle` | | `true`, once the app has handled everything and has no frame left to draw |
| `stats` | | performance numbers: `frames` (shown, and the p50/p95/p99/max of the last 240 frames' `build_us`, `render_us`, `present_us`, `total_us`), `caches` (glyphs: entries, bytes, hits, misses; text runs: entries, hits, misses; widget state), `app` (what the app adds) |

**Several windows** (planned for [zui v0.7.0](https://github.com/forinda/z-ui/milestone/11), [#562](https://github.com/forinda/z-ui/issues/562)): `windows` lists the app's open windows,
`[{id, title, width, height, focused}]`, the main one's id 0. `screenshot`, `tree`, `click`, `type`, `key`, `scroll`
and `audit` take `window`, an id from that list; left out, the main window, so clients written for one window keep
working. A window that isn't open is `invalid params`. zui-mcp has a `windows` tool and a `window` argument on the
others.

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
echo '{"jsonrpc":"2.0","id":1,"method":"tree"}' | socat - UNIX-CONNECT:$XDG_RUNTIME_DIR/swala-12345.sock
```

## Good to know

- Requests are input like any other: an injected click is indistinguishable from a real mouse.
- `screenshot` and `wait_idle` work with the window hidden: the frame is built off screen.
- Bad requests get JSON-RPC errors. Line size, buffered data and clients are all capped, so a misbehaving client
  can't stall the app. Linux only for now.

## For agents: MCP

`zui-mcp` is an [MCP](https://modelcontextprotocol.io/specification) server
on stdio that exposes the methods above as tools. An agent starts it with the app's socket; each tool call becomes a
debug request of the same name, its arguments the params. Screenshots come back as image content, the rest as the
debug server's JSON in text; a debug server error, or no app listening, is a tool result with `isError`.

```sh
zig build                                   # in z-ui: builds zig-out/bin/zui-mcp
zig build run -Ddebug-server -- notes.txt   # in swala: logs the socket, /run/user/1000/swala-12345.sock
```

Then point the agent at it. Claude Code:

```sh
claude mcp add swala -- /path/to/z-ui/zig-out/bin/zui-mcp /run/user/1000/swala-12345.sock
```

Or any client's JSON config:

```json
{ "mcpServers": { "swala": { "command": "/path/to/z-ui/zig-out/bin/zui-mcp", "args": ["/run/user/1000/swala-12345.sock"] } } }
```

`$ZUI_DEBUG_SOCKET` stands in for the argument. Each call opens its own connection, so the adapter can be started
before the app and outlives restarts (with the new socket path). A call waits at most 30 s for its reply.

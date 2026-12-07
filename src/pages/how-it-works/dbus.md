---
title: "D-Bus"
description: "zui talks to the Linux desktop over D-Bus with its own client, no libdbus: the wire format, the session bus, calls, signals, exported objects and fd passing."
group: "Layers"
order: 3
---

# D-Bus

On Linux, desktop services live on D-Bus: [screen readers](/how-it-works/screen-readers) (AT-SPI), the desktop's settings, file chooser and
notifications (xdg-desktop-portal), tray icons. zui speaks D-Bus itself, as it speaks Wayland: no libdbus, GDBus or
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

## Specs

- [D-Bus specification](https://dbus.freedesktop.org/doc/dbus-specification.html): type system, marshalling,
  message format, addresses, authentication, the message bus

## Limits

- The session bus only, on Linux; the system bus and other transports (TCP) are not supported.
- `callWait` and the bus helpers block until the bus answers or their timeout; the frame loop uses `call`, then
  `receive` and `next` when the connection's fd is readable.
- No introspection data (`Introspectable`) from the client itself; the [AT-SPI bridge](/how-it-works/screen-readers)
  answers a minimal one for its objects.

API: [zui reference](https://forinda.github.io/z-ui/).

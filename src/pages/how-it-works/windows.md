---
title: "Windows"
description: "zui's Win32 backend: a window drawn with GDI, its messages as zui's events, per-monitor DPI, wakes from other threads, the system's fonts and the debug server, with no C runtime: what that covers and what it doesn't yet."
group: "Layers"
order: 4
---

# Windows

On Windows `zui.Window` is a Win32 window. As on Linux, zui does the work itself: it calls user32, gdi32, kernel32
and Winsock, the interfaces Windows ships, and links no C runtime. The software renderer draws each frame, and GDI
puts it on the window.

The same app code opens it:

```zig
var window = try zui.Window.openFromEnv(gpa, init.environ_map, "Notes", null);
defer window.close();
try ui.run(init.io, &window, &app, App.build);
```

## The window

- **One top-level window**, Windows' own title bar and borders around it: server-side decorations, in Wayland's
  words. It opens at 800 × 600 logical pixels (`setSize` changes that) and is shown with its first frame, so it never
  appears blank.
- **Frames.** zui draws into the window's pixel buffer, premultiplied ARGB, which is the memory layout of a 32-bit
  DIB. `SetDIBitsToDevice` puts the whole frame on the window. `WM_PAINT` puts the last frame back when Windows asks.
  Frames are paced 16 ms apart.
- **Messages to events.** Waiting is `MsgWaitForMultipleObjectsEx`, and the messages that arrive become zui's
  events:
  - `WM_CLOSE` is a close request the app answers (`confirm_close`); `WM_SIZE` is a resize.
  - Focus is keyboard enter and leave. The pointer enters on its first move and leaves by `TrackMouseEvent`.
  - Buttons (left, right, middle, back, forward) are captured while held, so a drag past the edge stays the app's.
  - The wheel and tilt wheel scroll 15 px a notch, times the scale; high-resolution wheels give fractions of a
    notch.
- **Keys and text.** Virtual keys become zui's keys, left and right modifiers told apart, and the scancode is the
  key's `code`. Text comes from `WM_CHAR`, UTF-16 surrogate pairs joined. AltGr, which Windows reports as Ctrl and Alt
  together, is neither, so AltGr+Q types @ and isn't a shortcut. F10 and Alt alone don't put the window's menu in
  keyboard mode, and Alt+letter doesn't beep: they are the app's. Alt+F4 still closes.
- **DPI.** The process is per-monitor aware (v2). A window's scale is its monitor's DPI over 96, so 144 dpi is 1.5×.
  Moving it to another monitor takes the size Windows suggests and the new scale, and the frames are sharp at each.

## Waking the loop

`Ui.wake` from another thread (a job finished, an answer came) sets an event object, which the window's wait
listens to beside its messages. A sleeping loop wakes at once, as the eventfd does on Linux.

## Fonts

`zui.fonts.discovery.systemDirs(arena, env)` gives this system's font folders: on Windows the user's own
(`%LOCALAPPDATA%\Microsoft\Windows\Fonts`, where a font installed for one user goes), then the system's
(`%WINDIR%\Fonts`). `windowsDirs` takes the two variables directly. The catalog, cache and fallback work as on Linux.

## The debug server

The [debug server](/how-it-works/debug-server) listens on an AF_UNIX socket on Windows too (Windows 10 version 1803
and later). Each socket is tied by `WSAEventSelect` to one event the window waits on, so a request wakes the loop.
On Windows the app starts it itself:

```zig
var server = try zui.DebugServer.listen(gpa, path); // in a folder of the user's own
defer server.deinit();
ui.debug = &server;
```

## Not yet

- **Cursors, the clipboard and input methods** ([#72](https://github.com/forinda/z-ui/issues/72)). The pointer is
  the arrow meanwhile.
- **A title bar drawn by the app**, with Snap Layouts ([#228](https://github.com/forinda/z-ui/issues/228)).
- **Several windows, popups on surfaces of their own, drag and drop.**
- **Screen readers** (UI Automation, [#331](https://github.com/forinda/z-ui/issues/331)) and a local time zone from
  the registry ([#584](https://github.com/forinda/z-ui/issues/584)): the zone is UTC meanwhile.
- **`ZUI_DEBUG=1`** starting the debug server, and the `zui` command line and `zui-mcp` on Windows.
- **Pacing by the monitor's refresh rate** rather than 16 ms, and putting only the damaged part of a frame on the
  window.
- **Fonts the registry names outside the two folders.**

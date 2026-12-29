---
title: "Windows"
description: "zui's Win32 backend: a window drawn with GDI and paced by its monitor, its messages as zui's events, per-monitor DPI, the desktop's settings, the app's folders, child processes, the system's fonts and the debug server, with no C runtime: what that covers and what it doesn't yet."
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
  appears blank. With a dark theme the title bar is dark too (`DWMWA_USE_IMMERSIVE_DARK_MODE`).
- **Frames.** zui draws into the window's pixel buffer, premultiplied ARGB, which is the memory layout of a 32-bit
  DIB. `SetDIBitsToDevice` puts only what changed on the window, each damaged area's rows as a DIB of their own; the
  whole frame goes when it's new or its size changed. `WM_PAINT` puts the last frame back when Windows asks.
- **Pacing.** Frames are paced to the refresh rate of the window's monitor (`EnumDisplaySettingsW`: 60 Hz is 16 ms,
  144 Hz 6 ms; held to 2–50 ms), read again when the window moves to another monitor, its DPI changes or the display
  settings change. GDI isn't synced to the refresh (no `DwmFlush`), so a frame can still tear.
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

## The desktop's settings

`f.system` holds what the desktop says, read at start and again on `WM_SETTINGCHANGE`, `WM_THEMECHANGED` and
`WM_DWMCOLORIZATIONCOLORCHANGED`, so the app follows a change while it runs:

- **Light or dark:** the registry's `AppsUseLightTheme` (Settings › Personalization › Colors).
- **Accent:** `AccentColor`, else the DWM colorization color.
- **High contrast:** `SPI_GETHIGHCONTRAST`.
- **Reduced motion:** "Animation effects" off (`SPI_GETCLIENTAREAANIMATION`).
- **Caret blink and double-click time:** `GetCaretBlinkTime` (blinking off is no blink) and `GetDoubleClickTime`.

A value that can't be read is left unset, and zui's own default stands.

## The app's folders

`zui.paths.dirs` gives Windows' folders: config and data under `%APPDATA%` (roaming), cache and state under
`%LOCALAPPDATA%`, each in a folder named by the app id. `paths.create` makes them readable by the current user alone:
each folder it makes, its parents too, and the one asked for even when it was there, get a protected ACL with one
entry, the user's, inherited by what's inside (the Windows form of Linux's 0700). If the ACL can't be set, the folder
just made is removed again and the call fails with `AccessDenied`. `zui.Settings` and `zui.Persisted` save there.

## Child processes and handles

`ui.sources.spawn` works on Windows. Each child starts suspended, goes into a job object of its own
(`JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`), then runs, so `kill` ends it and everything it started. Its stdout and
stderr are read by overlapped reads that never block the frame (`zui.Sources.read` reads a pipe on either system),
stdin is written without blocking (`WouldBlock` when the pipe is full), and its exit is heard once in `f.exits`.
`watchFd` takes a waitable handle on Windows (an event, a process), heard readable once it's signalled. The window
waits on all of them beside its messages: at most 63 handles, Windows' limit.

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
- **A title bar drawn by the app**, with Snap Layouts ([#228](https://github.com/forinda/z-ui/issues/228)): dragging,
  resizing and the window buttons of zui's own title bar do nothing on Windows yet; the system's title bar does
  them.
- **Several windows, popups on surfaces of their own, drag and drop.**
- **Screen readers** (UI Automation, [#331](https://github.com/forinda/z-ui/issues/331)) and a local time zone from
  the registry ([#584](https://github.com/forinda/z-ui/issues/584)): the zone is UTC meanwhile.
- **`ZUI_DEBUG=1`** starting the debug server, and the `zui` command line and `zui-mcp` on Windows.
- **Frames synced to the refresh** (`DwmFlush` or a swap chain).
- **Fonts the registry names outside the two folders.**

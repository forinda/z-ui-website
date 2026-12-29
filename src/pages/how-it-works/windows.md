---
title: "Windows"
description: "zui's Win32 backend: windows drawn with GDI and paced by their monitor, an app-drawn title bar with Snap Layouts, popups on windows of their own, the clipboard, cursors and input methods, its messages as zui's events, per-monitor DPI, the desktop's settings, the app's folders, child processes, the system's fonts and the debug server, with no C runtime: what that covers and what it doesn't yet."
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

- **A top-level window**, Windows' own title bar and borders around it by default: server-side decorations, in
  Wayland's words (see [Its own title bar](#its-own-title-bar) for the app's). It opens at 800 × 600 logical pixels (`setSize` changes that) and is shown with its first frame, so it never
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
  keyboard mode, and Alt+letter doesn't beep: they are the app's. Alt+F4 still closes, and Alt+Space opens the
  window menu.
- **DPI.** The process is per-monitor aware (v2). A window's scale is its monitor's DPI over 96, so 144 dpi is 1.5×.
  Moving it to another monitor takes the size Windows suggests and the new scale, and the frames are sharp at each.

## Its own title bar

With `ui.title_bar = .app`, the app draws the title bar (`w.titleBar`, or `w.dragArea` with the window controls) and
Windows draws none:

- **No caption or borders.** `WM_NCCALCSIZE` makes the whole window the client area. A maximized window is kept
  inside the screen, not past its edges. DWM keeps the shadow and, on Windows 11, the rounded corners.
- **Moving and resizing are Windows' own.** A drag on the title bar or a press on zui's resize borders hands the move
  or resize to Windows (`WM_NCLBUTTONDOWN` with the caption's or the edge's hit-test code). So dragging to a screen
  edge snaps, and Win+arrows and the keyboard work as for any window. While it runs, the frame loop waits.
- **The window controls.** Minimize, maximize and restore use `ShowWindow`; fullscreen fills the monitor with no
  frame and comes back where it was. A right click on the title bar opens Windows' window menu, with its items
  greyed out for the state.
- **Snap Layouts.** Windows' hit test reports the maximize button zui drew as Windows' own maximize button
  (`HTMAXBUTTON`). So on Windows 11, resting the pointer on it shows the Snap Layouts flyout, and its hover and clicks
  still come to zui.

## Several windows

`ui.openWindow` opens another window on the same message loop: each window's messages reach it by its handle, and
the loop is paced by every window's frames. The main window can close first while others stay: it is hidden, not
destroyed, so dialogs it owns stay open. A dialog window (`.parent`) is owned by its parent: kept above it,
minimized with it, and off the task bar. A modal one (`.modal = true`) disables its parent until it closes, so a
click on the parent brings the dialog forward.

## Popups

Menus, dropdowns, comboboxes and tooltips go on windows of their own, as on Wayland and X11, so they can pass the
window's edge:

- **Layered windows.** Each popup is a layered window, owned by the app's window and never activated (keys stay
  with the window). Its pixels go on by `UpdateLayeredWindow` with per-pixel alpha, so the shadow around it is
  see-through.
- **Placement.** zui places it next to its anchor within the work area of the anchor's monitor: flipped, slid or
  shrunk to fit. It moves with the window.
- **Input.** The pointer on a popup is the window's pointer at the popup's place there, so widgets handle it as in
  the window.
- **Closing.** A menu closes when the app loses the keyboard (a click on another app) or the window's frame is
  pressed, and stays closed.

## Clipboard, cursors and input methods

- **The clipboard.** A copy puts every format at once: text as `CF_UNICODETEXT` (lines ending CR LF for other apps),
  HTML as CF_HTML, PNG under "PNG", and an app's own kinds under their MIME type. Windows owns the data after that,
  so it outlives the app. A paste reads the first format wanted that the clipboard has. Another app's data is read
  with care: at most 64 MiB, its text up to its first NUL, its CF_HTML offsets checked. A PNG wanted that the
  clipboard holds only as a bitmap (`CF_DIB`) is made one, so a screenshot pastes. If another app has the clipboard
  open, it's tried five times, 5 ms apart.
- **Cursors.** The shape zui asks for is the nearest system cursor: an I-beam over text, a hand over links, arrows
  over resize borders.
- **Input methods** (IMM32). Off while nothing takes text, so keys reach shortcuts as they are; on in a text field.
  zui draws the text being composed in the field itself, and the input method's candidate list goes beside the
  caret, clear of its line.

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
`watchFd` takes a waitable handle on Windows (an event, a process), heard readable once it's signalled: at most 16
watches (`zui.Sources.max_fds`, a seventeenth is `TooManyFds`), as on Linux; a child's pipes don't count against
them. The window waits on all its handles beside its messages, at most 63 in all, Windows' limit.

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

## File dialogs and opening things

`f.chooseFile`, `f.openUri`, `f.openFile` and `f.openDirectory` work on Windows, with the same answers in a later
frame's `f.chosen` and `f.opened` as on Linux. Each runs on a thread of its own, so the frame never waits.

- **File dialogs:** Windows' own (`IFileOpenDialog`, `IFileSaveDialog`, a folder picker), owned by the window the
  frame is for. Filters by glob (MIME-only filters are left out), a starting folder, a save's file name, several
  files when asked.
- **Links:** `http`, `https` and `mailto` open with the user's default app. A `file:` link opens only when it names a
  local drive's file: a share (`file:////server/share`, however escaped) is refused, as Windows would reach it over
  the network and send the user's credentials.
- **Files:** the path Windows will open (made absolute, short `8.3` names expanded) is the one checked. A type
  Windows calls dangerous to open (programs, scripts, shortcuts) is shown in its folder, never run.
- **Folders:** `openDirectory` opens Explorer with the file selected.

## Drag and drop

Each window is an OLE drop target. A drag from another app comes as `drag_enter`, `drag_motion` and `drag_leave`,
offering files (`CF_HDROP`, read as a URI list of the drive's files), text and PNG. A drop is read as the kind the
app's drop target took; anything else, or what doesn't read, is a `drag_leave`. Another app's data is held to 64 MiB.

A drag out (`f.dragSource` leaving the window) goes as an `IDataObject` of its formats: text, HTML, PNG, an app's own
kinds, and a URI list's files also as `CF_HDROP`, so Explorer takes them. `DoDragDrop` is modal: frames stop while
the drag is out and go on once it's dropped, how it ended (copy, move, cancelled) heard as on Linux. A drag between
the app's own windows is its own, its payload kept, as on Wayland and X11.

## One instance

`ui.singleInstance` works on Windows. The first launch makes a named pipe for the app id that only the current user
can open, one per integrity level (an elevated instance and a normal one stay apart). A second launch finds it taken,
checks the first runs as the same user at no lower integrity level, lets it come to the front, and hands it its files
(made absolute from its folder) and links, then exits. The first hears them in `f.activations` and its window comes
forward. Anything failing on the way, the second runs as its own.

## The local time zone

The zone comes from the registry (`GetDynamicTimeZoneInformation`), named by its IANA name through CLDR's table
(`W. Europe Standard Time` is `Europe/Berlin`), its rules this year's daylight saving dates. Abbreviations are the
offsets (`+01`), as tz writes zones with no name of their own.

## Not yet

- **A drag picture** (`IDragSourceHelper`): the cursor shows a drag out. Frames stop while it's out.
- **The registry's other years:** a zone's rules are this year's for every year; CLDR's world zone, not the
  user's region's.
- **TSF** (the Text Services Framework) for input methods: no reconversion, surrounding text or highlighting of the
  clause being converted with IMM32.
- **Copying an image for apps that read only bitmaps** (`CF_DIB`, such as Paint): copies go as PNG alone.
- **A mouse hook for menus:** a press on the desktop that takes no focus leaves a menu open.
- **Snap's tiled state** isn't read, so zui's rounded corners stay on a snapped window.
- **Screen readers** (UI Automation, [#331](https://github.com/forinda/z-ui/issues/331)).
- **`ZUI_DEBUG=1`** starting the debug server, and the `zui` command line and `zui-mcp` on Windows.
- **Frames synced to the refresh** (`DwmFlush` or a swap chain).
- **Fonts the registry names outside the two folders.**

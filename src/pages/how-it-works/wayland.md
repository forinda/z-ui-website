---
title: "Wayland"
description: "zui opens its window on Linux by speaking the Wayland protocol itself, with no libwayland: what that covers and what it doesn't yet."
group: "Layers"
order: 2
---

# Wayland

zui opens a window on Linux by speaking the Wayland protocol itself. There is no libwayland, xkbcommon or other C
library: zui connects to the compositor's Unix socket and reads and writes the protocol's messages as bytes.

## What it covers

- **Finding the compositor:** the socket `$WAYLAND_DISPLAY` names in `$XDG_RUNTIME_DIR` (`wayland-0` when it's
  unset, as libwayland does; an absolute name is the path itself). `Window.openFromEnv` says why it couldn't open:
  `NoDisplay` (`$WAYLAND_DISPLAY` is a relative name and `$XDG_RUNTIME_DIR` is unset, or neither
  `$WAYLAND_DISPLAY` is set nor anything is at `wayland-0`), `ConnectionRefused` (no compositor at that socket) or `MissingGlobal` (the
  compositor lacks `wl_compositor`, `wl_shm` or `xdg_wm_base`, named in `Window.Diagnostics.missing_global`), so an
  app can tell its user what's wrong.
- **A window:** an `xdg_toplevel` with a title, resizing, closing, and the compositor's ping. Its title bar is the
  compositor's when it offers one (xdg-decoration), zui's otherwise; moving, resizing, minimizing, maximizing and the
  window menu are asked of the compositor, which says what it supports. The app can set size limits
  (`set_min_size`, `set_max_size`), go fullscreen, and pick the size where the compositor leaves it to the app (an
  initial size, the size after unmaximizing): [Window size and state](/guide/settings#window-size-and-state).
- **Pixels:** shared-memory buffers, double buffered. Only the damaged area is sent, and frames are paced by the
  compositor's frame callbacks.
- **HiDPI:** fractional scaling where the compositor supports it, with an integer scale as the fallback. Widgets work
  in logical pixels; drawing happens in real pixels.
- **Pointer:** motion, buttons, scrolling (wheel and touchpad), and cursor shapes.
- **Keyboard:** zui reads the compositor's XKB keymap itself, with layouts, Caps Lock, key repeat, dead keys and the
  Compose key.
- **Clipboard:** copy and paste of text. Pasting reads in the background, so a slow app never freezes the window.
- **Primary selection:** text selected in a field is offered to other apps, and a middle click pastes theirs
  ([primary-selection-unstable-v1](https://wayland.app/protocols/primary-selection-unstable-v1)). It is the
  clipboard's own code over the protocol's own objects: the same background reads, the same 64 MiB cap and UTF-8
  cleaning, the same non-blocking writes to the app pasting.
- **Input methods:** `text-input-v3`, for composing text (CJK, emoji pickers) at the caret.

Messages from the compositor are untrusted input: every one is bounds-checked, and a malformed one is an error, never
a crash. The tests run against a fake compositor on a thread, so they need no display.

## Specs

- [Wayland protocol](https://wayland.freedesktop.org/docs/html/), [xdg-shell](https://wayland.app/protocols/xdg-shell),
  [xdg-decoration](https://wayland.app/protocols/xdg-decoration-unstable-v1)
- [fractional-scale-v1](https://wayland.app/protocols/fractional-scale-v1), [viewporter](https://wayland.app/protocols/viewporter),
  [cursor-shape-v1](https://wayland.app/protocols/cursor-shape-v1), [text-input-v3](https://wayland.app/protocols/text-input-unstable-v3),
  [primary-selection-unstable-v1](https://wayland.app/protocols/primary-selection-unstable-v1)
- [XKB keymap format](https://xkbcommon.org/doc/current/keymap-text-format-v1.html)

## Limits

- Linux on Wayland only. Windows and macOS come in zui v1.0.
- One window, one seat, one pointer and one keyboard. No touch or tablet input yet.
- Input methods work only on compositors that offer `text-input-v3`.
- Without `primary-selection-unstable-v1` (logged at info), selected text pastes by a middle click only within the
  window.
- Dead keys accent ASCII letters only. Compose sequences start with the Compose key.

API: [zui reference](https://forinda.github.io/z-ui/).

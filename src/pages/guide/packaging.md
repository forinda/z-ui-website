---
title: "Packaging"
description: "An app as an AppImage, built by its own build.zig with no tool but the AppImage runtime; and a Flatpak manifest to start from."
group: "Start"
order: 21
---

# Packaging

## AppImage

An AppImage is one file that runs on most Linux desktops. `appImage` builds one from an app's executable, in its
`build.zig` ([#469](https://github.com/forinda/z-ui/issues/469)). It needs no tool but the AppImage type 2 runtime:

```zig
const zui_dep = b.dependency("z_ui", .{ .target = target, .optimize = optimize });
const img = @import("z_ui").appImage(b, zui_dep, exe, .{
    .app_id = "org.example.App",
    .title = "App",
    .comment = "Does one thing well",
    .categories = "Utility;",
    .icon = b.path("icon.svg"),
    .runtime = b.path("runtime-x86_64"),
});
b.getInstallStep().dependOn(&b.addInstallFile(img, "App-x86_64.AppImage").step);
```

- **`app_id`**: a reverse DNS name. It names the .desktop file and the icon.
- **`title`, `comment`, `categories`**: the desktop entry's `Name=`, `Comment=` and `Categories=`.
- **`icon`**: a 256 × 256 PNG or an SVG.
- **`runtime`**: the [type 2 runtime](https://github.com/AppImage/type2-runtime) (MIT) for the target's architecture.
  It mounts the image when the file runs. Your build fetches it, pinned to a version and checksum.

The image holds:

- `AppRun`;
- the .desktop file and the icon, at the top and under `usr/share`;
- the program as `usr/bin/<exe>`;
- zui's notices under `usr/share/licenses/<exe>/`.

zui writes the image itself, as SquashFS. The same tree gives the same bytes, so builds are reproducible.

zui's own `zig build hello-appimage -Dappimage-runtime=<path>` packages the hello example this way, and CI runs it.

## Flatpak

[`examples/packaging/org.forinda.zui.Hello.yml`](https://github.com/forinda/z-ui/blob/main/examples/packaging/org.forinda.zui.Hello.yml)
is a Flatpak manifest to start from. It installs a binary built outside the sandbox with Zig, with its desktop file,
icon and notices.

## Limits

- The AppImage is stored uncompressed, so it's larger than a compressed one.
- There are no Windows or macOS installers yet (.zip/MSIX, .app/.dmg).

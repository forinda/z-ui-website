---
title: "Packaging"
description: "An app as an AppImage, a Windows .zip or an MSIX package, built by its own build.zig; and a Flatpak manifest to start from."
group: "Start"
order: 22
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

## Windows: a .zip

`windowsZip` puts an app's Windows build in a `.zip`, for people to unpack and run
([#470](https://github.com/forinda/z-ui/issues/470)):

```zig
const zip = @import("z_ui").windowsZip(b, zui_dep, exe); // exe built with -Dtarget=x86_64-windows
b.getInstallStep().dependOn(&b.addInstallFile(zip, "App-windows.zip").step);
```

It holds `<exe>/<exe>.exe` and zui's notices under `<exe>/licenses/`.

## Windows: MSIX

MSIX is the package Windows installs, updates and removes cleanly, and the one the Microsoft Store takes.
`msixLayout` makes the folder Windows' `makeappx` packs into one:

```zig
const layout = @import("z_ui").msixLayout(b, zui_dep, exe, .{
    .app_id = "org.example.App",
    .title = "App",
    .description = "Does one thing well",
    .publisher = "CN=Example Ltd, O=Example Ltd, C=KE",
    .publisher_name = "Example Ltd",
    .version = "1.2.0",
    .icon = b.path("icon.svg"),
});
b.getInstallStep().dependOn(&b.addInstallDirectory(.{ .source_dir = layout, .install_dir = .prefix, .install_subdir = "msix" }).step);
```

- **`app_id`**: the package's identity. A reverse DNS name of letters, digits, `.` and `-` (no `_`), 3 to 50 long.
- **`publisher`**: the X.500 name of whoever signs the package. It must be the signing certificate's subject,
  exactly.
- **`version`**: `major.minor.patch` (a prerelease such as `-dev` is dropped), or four parts, each up to 65535.
- **`icon`**: a PNG or an SVG. zui draws it square at 44, 50 and 150 pixels for the Start menu, the taskbar and the
  Store.

The folder holds `AppxManifest.xml` (a desktop app that runs with the user's full rights, on Windows 10 version 1809
and later, for the exe's processor), the logos under `Assets/`, the program and zui's notices.

On Windows, with the Windows SDK installed, pack it and sign the package:

```powershell
makeappx pack /d zig-out\msix /p App.msix
$cert = Import-PfxCertificate -FilePath cert.pfx -CertStoreLocation Cert:\CurrentUser\My -Password (Read-Host -AsSecureString "PFX password")
signtool sign /fd SHA256 /sha1 $cert.Thumbprint App.msix
```

`signtool` finds the certificate in your certificate store by its thumbprint, so the password is typed once at the
prompt and never written on the command line, where PowerShell could change it.

Windows installs only signed packages. For the Store, Microsoft signs it when you submit; to share it yourself, sign
it with a code-signing certificate from a certificate authority, whose subject is your `publisher`. To try a package
on your own computer, a self-signed certificate does, once it's trusted there:

```powershell
$cert = New-SelfSignedCertificate -Type Custom -Subject "CN=Example Ltd, O=Example Ltd, C=KE" -KeyUsage DigitalSignature `
  -CertStoreLocation Cert:\CurrentUser\My -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.3", "2.5.29.19={text}")
Export-PfxCertificate -Cert $cert -FilePath cert.pfx -Password (Read-Host -AsSecureString "PFX password")
Export-Certificate -Cert $cert -FilePath cert.cer
Import-Certificate -FilePath cert.cer -CertStoreLocation Cert:\LocalMachine\TrustedPeople  # as administrator
makeappx pack /d zig-out\msix /p App.msix
signtool sign /fd SHA256 /sha1 $cert.Thumbprint App.msix
Add-AppxPackage App.msix
```

zui's own `zig build hello-windows -Dtarget=x86_64-windows` makes both for the hello example
(zig-out/hello-windows.zip and zig-out/hello-msix/), and CI packs, signs and installs it.

## Limits

- The AppImage is stored uncompressed, so it's larger than a compressed one.
- The MSIX layout has one language (English) and logos at one scale.
- No macOS packages yet (.app, .dmg).

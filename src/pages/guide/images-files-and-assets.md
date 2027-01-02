---
title: "Images, files and assets"
description: "Pictures in a zui app: the app's own built in with assetSet, a user's file opened, dropped or pasted, a preview pane for any file; the formats zui reads, budgets and errors, loading, where files go, and screen readers."
group: "Start"
order: 9
---

# Images, files and assets

zui reads pictures and documents itself: PNG, JPEG, GIF, WebP, BMP, ICO, TIFF, JPEG 2000, QOI, Netpbm, TGA, XPM, XBM, PSD, DDS, OpenEXR, Radiance HDR, ICNS, HEIF, AVIF, JPEG XL, SVG, PDF, XPS, DjVu, PostScript and EPS, with no library. An
app shows them by name. `ui.assets` holds the media and decodes each file off the frame's thread, once. Its widgets
draw it: `picture`, `imageView`, `pdfView` and `preview` ([Media](/how-it-works/reference/widgets/media)).

This guide covers four cases:

- the app's own pictures, built into its binary;
- pictures, sounds and videos from a path or a web address;
- a user's file, opened, dropped or pasted;
- a preview pane that shows any of them.

## The app's own pictures

Put the files in a folder, say `assets/`, beside `build.zig`. `assetSet` turns the folder into a module, one
declaration per file, checked when the app builds: a file zui can't read fails the build and names the file.

```zig
// build.zig, after the executable (Getting started's)
const zui_dep = b.dependency("z_ui", .{ .target = target, .optimize = optimize });
const art = @import("z_ui").assetSet(b, zui_dep, b.path("assets"));
exe.root_module.addImport("assets", art);
```

Each file is named after itself without its extension, with `-` and `.` as `_`: `logo.png` is `logo` and
`app-icon.svg` is `app_icon`. Register the whole set, then show a picture by its name:

```zig
const std = @import("std");
const zui = @import("zui");

pub const App = struct {
    /// The app's own pictures, built in: a screen file may name them.
    pub const assets = @import("assets");
    notes: u32 = 0,
    pub const Msg = enum { new_note };

    pub fn update(app: *App, msg: Msg) void {
        switch (msg) {
            .new_note => app.notes += 1,
        }
    }

    fn screen(_: *const App, ui: *Ui) void {
        _ = ui.root().set(.padding, .all(.xl)).set(.gap, .lg).mount(.{
            ui.picture("logo").set(.label, "Acme Notes").set(.width, .fixed(64)).set(.height, .fixed(64)),
            ui.label("Welcome to Acme Notes").set(.role, .title),
            ui.button("New Note").set(.kind, .primary).on(.click, .new_note),
        });
    }

    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        f.title = "Acme Notes";
        try zui.builder.render(f, app, screen);
    }
};

const Ui = zui.builder.Ui(App);

pub fn main(init: std.process.Init) !void {
    var ui = zui.Ui.init(init.gpa);
    defer ui.deinit();
    // Every file of assets/, by name: logo.png is "logo".
    try ui.assets.addEmbedded(@import("assets"));

    var window = try zui.Window.openFromEnv(init.gpa, init.environ_map, "org.example.Notes", null);
    defer window.close();
    var app: App = .{};
    try ui.run(init.io, &window, &app, App.build);
}
```

Only the files in the folder are built in, and only what `addEmbedded` registers is kept. A picture is fitted in its
rect (`.fit`: `contain`, `cover` or `fill`), and its fit size is the media's own. An SVG is drawn from its paths,
sharp at any size and zoom. An animated GIF, PNG or WebP plays.

`pub const assets` in the `App` is optional: with it, a [screen file](/guide/building-screens#screens-as-files)
names a picture as `.{ .picture = .{ .asset = .logo } }`, and a name the set lacks doesn't load.

Other ways in:

| Call | Takes |
|---|---|
| `ui.assets.addEmbedded(set)` | Every file of an `assetSet` module. |
| `ui.assets.addBytes(name, bytes)` | Bytes the app has, borrowed: they outlive the asset. |
| `ui.assets.addCopy(name, bytes)` | Bytes copied (a download, a picture from the network). |
| `ui.assets.addFile(name, path)` | A file, read when first shown and again when it changes. |
| `ui.assets.remove(name)` | Forgets it; a frame still drawing it keeps it until it ends. |

## From a path or a web address

A picture, a sound or a video comes from a file path or an `http`/`https` address the same way
([#1130](https://github.com/forinda/z-ui/issues/1130)):

```zig
ui.picture(.{ .src = "https://example.org/cover.png" }).set(.fit, .cover).set(.aspect, 4),
ui.picture(.{ .src = "art/cover.png" }).set(.label, "Cover"),
ui.mediaPlayer(.{ .src = "https://example.org/talk.webm" }, .player).set(.label, "Talk"),
```

`Frame.assetAt(src)` adds the source under its own name the first time a frame asks for it. A URL is fetched off
the frame's thread (at most 6 at once, the rest queued), tried again twice when a failure may pass, then decoded
like any asset: loading, then ready, or failed with the reason in words ("not found (404)", "can't reach the
server"). Set `ui.assets.cache_dir` and what was fetched is kept there: the next launch shows the kept copy at once
and asks the server whether it changed (`If-None-Match`, `If-Modified-Since`), offline too. A URL named in a frame this way is
`public_only`: hosts on the local network, `127.0.0.1` and `localhost` included, are refused, as a URL may come from
content the user opened (a document's images). For a server you trust there (a local dev server), register it first
with `ui.assets.addUrl(name, url, .{})` and name it by `name`. Logs never show a URL's user, password, query or fragment.

`widgets.mediaPlayer` ([#1131](https://github.com/forinda/z-ui/issues/1131),
[#1132](https://github.com/forinda/z-ui/issues/1132)) plays whatever the asset turned out to be: a video in the
video player (with its sound), a sound in the audio player. Its state is the app's `?zui.widgets.MediaPlayer`, made
with `App.gpa`. It plays sound through the app's `audio: ?*zui.Audio` field, a started `zui.Audio`
([Sound](/guide/sound)); without one a sound can't play and a video plays silent. A whole file is downloaded before it plays.

## A user's file

`f.openMedia` opens the desktop's file dialog, filtered to the formats zui reads. The file chosen becomes an asset
under the name given, before the frame that hears the answer. `f.dropMedia` makes a rect a drop target for a file or
an image dragged from another app. `f.pasteMedia` takes a copied file, else a copied image. Here they feed a preview
pane:

```zig
const std = @import("std");
const zui = @import("zui");

pub const App = struct {
    gpa: std.mem.Allocator,
    /// The previewer's state: a PDF's pages, an image's zoom.
    preview: ?zui.widgets.Preview = null,
    /// The file dialog waiting for an answer.
    dialog: ?u32 = null,
    has_file: bool = false,

    pub const Msg = union(enum) { action: []const u8 };

    const actions = [_]zui.Action{
        .{ .name = "open", .label = "Open…", .shortcut = .ctrl(.o) },
        .{ .name = "paste", .label = "Paste", .shortcut = .ctrl(.v) },
    };

    pub fn update(app: *App, f: *zui.Ui.Frame, msg: Msg) !void {
        const name = msg.action;
        if (std.mem.eql(u8, name, "open")) {
            // The file chosen becomes the asset "file", filtered to
            // what zui reads.
            app.dialog = f.openMedia("file", .{ .title = "Open File" }) catch |e| {
                std.log.info("no file dialog: {t}", .{e});
                return;
            };
        }
        if (std.mem.eql(u8, name, "paste")) {
            if (try f.pasteMedia("file")) app.has_file = true;
        }
    }

    fn screen(app: *const App, ui: *Ui) void {
        ui.actions(&actions);
        _ = ui.root().set(.padding, .all(.lg)).set(.gap, .md).mount(.{
            ui.button("Open…").on(.click, .{ .action = "open" }),
            if (app.has_file)
                ui.preview("file", .preview).set(.label, "Preview").set(.width, .grow).set(.height, .grow).node()
            else
                ui.label("Open a file, or drop or paste one here.").node(),
        });
    }

    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        f.title = "Viewer";
        for (f.chosen) |c| if (c.id == app.dialog) {
            app.dialog = null;
            if (c.result == .chosen) app.has_file = true;
        };
        // The whole window takes a dropped file or picture.
        if (try f.dropMedia(f.client, "file")) |d| {
            if (d.dropped) app.has_file = true;
        }
        try zui.builder.render(f, app, screen);
    }

    pub fn deinit(app: *App) void {
        if (app.preview) |*p| p.deinit();
    }
};

const Ui = zui.builder.Ui(App);

pub fn main(init: std.process.Init) !void {
    var ui = zui.Ui.init(init.gpa);
    defer ui.deinit();
    // The file dialog goes through the desktop's portal.
    try ui.connectDesktop(init.environ_map);
    var window = try zui.Window.openFromEnv(init.gpa, init.environ_map, "org.example.Viewer", null);
    defer window.close();
    var app: App = .{ .gpa = init.gpa };
    defer app.deinit();
    try ui.run(init.io, &window, &app, App.build);
}
```

- **The file dialog** is the desktop's: on Linux through the FileChooser portal, on Windows Windows' own. Either way
  it needs `ui.connectDesktop`; without it (or, on Linux, without a portal), `openMedia` returns `error.NoPortal`.
- **A dropped file** is read from its path. A picture dragged from another app (PNG or JPEG data, no file) is copied.
  A drop of nothing zui can use adds nothing.
- **A paste** of a file manager's copied file reads the file; a copied image is copied. While another app's data is
  still being read, `pasteMedia` returns false and a `paste` event says when it's in.
- **One name, replaced.** Each new file replaces the asset `"file"`. The old one stays drawn until the new one is
  ready.

The preview chooses the viewer for what the file turned out to be: an image, animation or SVG in an image view
(zoom, pan, pixel grid), a PDF, XPS, DjVu or PostScript document in a PDF view (pages, zoom, text selection, find), anything else
a quiet "Can't Preview This File" with its type and size. A file renamed to the wrong extension still works: formats are known by
their bytes, never their names.

To show one kind yourself, use `picture`, `imageView` or `pdfView` with the same name.

## Formats

| Format | Reads | Doesn't |
|---|---|---|
| PNG | Every color type and depth, transparency, interlacing, color profiles, gamma; animated PNG (APNG) | |
| JPEG | Baseline and progressive, any subsampling, Exif orientation, color profiles | Arithmetic coding, 12-bit, lossless, CMYK |
| GIF | Animation with delays, transparency, disposal, loops | |
| WebP | Lossy, lossless, alpha, animation, color profiles | |
| BMP | 1 to 32 bits, RLE, bit masks, color profiles | JPEG or PNG inside, 64-bit |
| ICO, CUR | PNG and bitmap entries; the size nearest `icon_size` | A cursor's hotspot |
| JPEG 2000 | JP2 and codestreams: every progression and code-block style, palettes, transparency, color profiles | CMYK, HTJ2K, Part 2 |
| TIFF | Strips and tiles, chunky or planar, 1 to 16 bits; none, PackBits, LZW, Deflate, CCITT fax, JPEG; gray, palette, RGB, CMYK, YCbCr; alpha, color profiles, orientation | Pages past the first, old-style JPEG, Lab, float samples, CMYK profiles |
| QOI | Everything | |
| Netpbm | PBM, PGM, PPM and PAM, plain and binary, up to 16 bits | Images past the first in a file |
| TGA | True color, color-mapped and gray, run-length or not, alpha; without its footer, known by its `.tga` name | Interleaved rows |
| XPM, XBM | XPM 3 with X11's color names, XBM and X10 bitmaps | |
| PSD, PSB | The merged image Photoshop keeps: bitmap at 1 bit, indexed at 8, gray, RGB and CMYK at 8 and 16, gray and RGB floats at 32; raw or PackBits; transparency; color profiles | Layers; files saved without "Maximize Compatibility" (no merged image); ZIP, Lab, multichannel, duotone |
| DDS | The top mip of a texture, a cube map's first face: uncompressed by masks, BC1 to BC5, BC6H (high dynamic range), BC7, their DX10 formats | Volumes, arrays, palettes, float and 16-bit-per-channel uncompressed formats |
| OpenEXR | Scanline and tiled files; half, float and uint channels (R, G, B or Y, A); none, RLE, ZIPS, ZIP, PIZ, PXR24; the data window in the display window | Multipart and deep files, B44 and DWA, subsampled channels, mipmap levels past the first |
| Radiance HDR | RGBE and XYZE, run-length and flat scanlines, every orientation, exposure | Primaries and color correction lines |
| ICNS | The entry nearest `icon_size`: PNG or JPEG 2000 inside, ARGB, the run-length coded icons and their masks | The pre-8.5 icons |
| HEIF, HEIC | JPEG-, AV1- and HEVC-coded images (HEVC Main and Main 10, 4:2:0): grids, alpha, color profiles, crops, turns and mirrors | Sequences, HEVC 4:2:2 and 4:4:4 |
| AVIF | AV1 stills: 8 to 12 bits, every chroma layout and gray, every intra tool and in-loop filter, the file's color matrix and range, alpha, grids | Film grain, animation, color primaries and transfer |
| JPEG XL | Lossless Modular (8 to 16 bits, sRGB or gray) and lossy VarDCT images, bare or in the container | Lossless files from libjxl's effort 9, lossy Modular, color profiles, animation, Brotli-coded boxes |
| SVG | Paths, shapes, gradients, clip paths, masks, filters, text, CSS | Images, patterns, markers, animation |
| PDF | Pages as vectors, fonts, images, annotations; files encrypted with no password | Password-protected files, filling in forms, JavaScript |
| XPS, OpenXPS | Pages as vectors, as a PDF's: paths, strokes, clips, opacity masks, gradient and image brushes, embedded and obfuscated fonts | Visual and tiled brushes, JPEG XR images, signatures |
| DjVu | Single pages and bundled documents, as a PDF's: the bilevel mask (JB2, shared dictionaries), IW44 and JPEG backgrounds, foreground colors, the text layer for search | Indirect documents (pages in other files), MMR masks, JPEG foregrounds, annotations |
| PostScript, EPS | An EPS's preview (a DOS EPS's TIFF, an EPSI's), else the program's first page run by zui's own interpreter: paths, strokes, clips, images and masks, gradients, embedded Type 1, Type 42 and Type 3 fonts, the standard fonts drawn with zui's | Pages past the first, Level 3 shadings past axial and radial, patterns (gray), CID fonts, WMF previews |

High dynamic range pictures (OpenEXR, Radiance HDR, BC6H textures, 32-bit PSD) hold light brighter than white. They
are shown through one fixed tone curve, Narkowicz's fit of the ACES filmic curve at exposure 0, so the same scene
looks the same whatever file it came in; `zui.media.exr.decodeLinear`, `hdr.decodeLinear` and `dds.decodeLinear`
give the light itself.

## Playing a video

`widgets.videoPlayer` plays a `media.Video` in a rect: the poster until it starts, then its frames as the clock
runs, with a bar of controls over the bottom (play and pause, the time, a seek bar, captions, fullscreen). The app
keeps a `VideoView` beside the video, which must outlive it.

```zig
// Once, after opening the file:
var film = try zui.media.Video.open(gpa, bytes, .{});
var view = try zui.widgets.VideoView.init(gpa, &film, .{});

// Each frame:
const r = try zui.widgets.videoPlayer(f, @src(), rect, &view, .{
    .label = "Trailer",
    .captions = &.{.{ .label = "English", .track = &track }},
});
if (r.fullscreen) |on| app.video_fills_window = on;
```

The controls show while the video is paused, while it holds the focus, while the pointer is over the bar, and for
three seconds after the pointer moves over it. A focused video takes the keys common players use: Space or K play
and pause, J and L go back and on 10 seconds, Left and Right 5, Home and End go to the start and the end, F asks
the window for fullscreen, C turns captions on and off. `.autoplay = true` starts it at once, except when the
desktop asks for reduced motion. Screen readers hear one node, named by `label`, saying the state and the time
("Playing, 0:12 of 1:30").

### Its sound

A video's own sound plays with it once the view is given an `Audio` to play it through: `withSound` decodes its
first audio track zui reads (Opus, FLAC, Vorbis or AAC) and returns false when it has none.

```zig
var sound_out: zui.Audio = .init(gpa, .{ .name = "Films", .app_id = "org.example.Films" });
sound_out.start();
_ = try view.withSound(gpa, &sound_out);
```

The sound is then the clock: each frame the picture is drawn toward the time being heard, holding or dropping a
frame at a time, and a jump (a stall, a seek) is taken at once. Pausing, seeking and the end go to both, and
`view.setRate(2, now)` plays both faster (the sound's pitch moves with it). M mutes, Up and Down change the volume,
and the bar gains a mute button.

## Subtitles and captions

`zui.media.subtitles` reads WebVTT and SubRip (`.srt`) files, and a video's own text tracks: Matroska's and WebM's
S_TEXT/UTF8 and WebVTT tracks, through `video.subtitles(gpa, track, .{})`. `widgets.captions` draws the cues
showing at the player's time over the video, where the file places them, each line on a backdrop in the theme's
colours, and screen readers hear each cue as it shows.

```zig
const bytes = try std.Io.Dir.cwd().readFileAlloc(io, "film.en.vtt", gpa, .limited(8 << 20));
defer gpa.free(bytes);
var track = try zui.media.subtitles.parse(gpa, bytes, .{});
defer track.deinit();

// Each frame, over the video's rect, at the time it shows:
try zui.widgets.captions(f, @src(), video_rect, &track, player.clock.at(now_ns), .{});
```

A file next to the video is found by its name: `zui.media.subtitles.sideFile("film.mkv", name)` gives the language
of `film.vtt`, `film.srt`, `film.en.vtt` or `film.en.srt` (`""` when none is named), null for anything else.
WebVTT's cue settings place a cue: `line` (a line number, or a percentage of the height), `position`, `size` and
`align` across; cues without a line stack up from the bottom. Bold and italic show; classes, regions, vertical text,
ruby and underline don't yet.

## Thumbnails

An asset grid or a project list shows pictures small. `zui.media.thumbnail(gpa, image, max_side)` gives an image
within a side, its longer side `max_side` and the other in proportion: drawn by the software renderer, so it's the
same pixels the image shows at that size on screen (every covered pixel averaged in linear light, transparency
kept). An image that fits already is copied.

A screen is drawn small the same way: build a frame with a `Ui` of its own, draw it into a bitmap of its size, then
shrink it or save it.

```zig
var ui: zui.Ui = .init(gpa);
defer ui.deinit();
var f = try ui.begin(1280, 800, 1);
try zui.builder.render(&f, &app, Screen.screen);
const shot = try ui.toBitmap(&f, gpa); // ends the frame, the theme's background behind
defer gpa.free(shot.pixels);
const png = try zui.png.encode(gpa, shot);
```

Long work (many thumbnails, screens of a whole project) goes on a [`zui.Task`](/guide/app-state#task): a `Ui` builds
on one thread, so the task makes its own.

## Budgets and errors

Every file is untrusted: a broken or hostile file is an error, never a crash. The limits are `media.load`'s
`Options`, set for every asset in `ui.assets.opts`:

| Limit | Default | Past it |
|---|---|---|
| `max_pixels` | 2²⁶ pixels (about 67 megapixels) an image; an animation's frames twice that | `TooLarge` |
| `max_bytes` | 256 MiB read | `TooLarge` |
| `max_kept` | 256 MiB a PDF keeps decoded | `TooLarge` |
| `ui.assets.budget` | 64 MiB of decoded pixels kept for all assets | The least recently drawn are dropped, and decoded again when shown |

`f.asset(name)` says where an asset is: `.loading`, `.ready` (the `Media`, valid until the frame ends) or
`.failed` with an `Assets.Failure`. A failure names its error (`Unsupported`, `Malformed`, `TooLarge`, `Unreadable`,
`UnknownAsset`) and the format its bytes claim, and `{f}` says it in words for the person who opened it:

```zig
switch (f.asset("file")) {
    .loading => {},
    .ready => |media| app.size = media.size(),
    .failed => |why| app.problem = try std.fmt.allocPrint(f.arena, "{f}", .{why}),
}
```

## Large files

Readers take a file's bytes through `zui.media.Source`: bytes at an offset, from wherever they are. `.memory` is a
slice (an embedded asset, a file read whole). `.file` is a local file opened with `media.source.File.open`: it is
read as needed into a cache of fixed size (4 MiB by default, in 64 KiB blocks, the least recently used block dropped
first), so a file of any size costs the same memory. Read end to end, a 3 GiB file peaked at about 6 MB.

```zig
const file = try zui.media.source.File.open(gpa, io, std.Io.Dir.cwd(), path, .{ .budget = 8 << 20 });
defer file.close();
var media = try zui.media.loadSource(gpa, .{ .file = file }, .{}); // read whole within max_bytes
defer media.deinit(gpa);
```

A file is opened only if it's a regular file, so a FIFO never makes it wait. Its length is its size when opened. If
another program cuts it shorter while it's read, a read past what's left answers `error.Changed`; a file that grows
is read to its old size.

`.map = true` maps the file instead of reading it. Only do this for the app's own files. If another program cuts a
mapped file shorter, the app crashes (SIGBUS) when it reads there, so a file the user chose is always read.

Most formats still need the whole file: `loadSource` reads it whole while it fits `max_bytes`, and refuses it past
that. Long Ogg Opus sounds stream ([Sound](/guide/sound#a-long-sound-streamed)); videos, documents and huge images
follow.

## While a file loads

No frame waits for a file. Decoding runs on `run`'s `Io`, and a frame is built when it lands. Until then a picture
draws nothing and is described as busy, and a preview shows a spinner. A file asset is looked at again when shown, at
most every `recheck_ms` (a second): if it changed, it loads again and the old one shows until the new one is ready.

## Where an app keeps its files

`zui.paths.dirs` gives an app's folders from the XDG Base Directory spec, by its app id: `config`, `data`, `cache`
and `state` (`~/.local/share/org.example.Notes` for data). A picture the app keeps there is an asset like any
other:

```zig
var dirs = try zui.paths.dirs(init.gpa, init.environ_map, "org.example.Notes");
defer dirs.deinit(init.gpa);
const avatar = try std.fs.path.join(init.gpa, &.{ dirs.data, "avatar.png" });
defer init.gpa.free(avatar);
try ui.assets.addFile("avatar", avatar);
```

`zui.paths.create` makes a folder (0700) when the app first writes to it.

## Screen readers

- A `picture` with a `.label` is an image to screen readers, named by its label. One without a label is decoration
  and isn't read: a logo beside the app's name, a background.
- While loading, its node is busy. When it fails, its node's description says why.
- `imageView` and `preview` are focusable, one Tab stop each. A preview is named by what it shows and described by its
  kind and size: "Image, 1920 × 1080", "PDF, 12 pages".
- A PDF view's pages are `document` nodes ("Page 2 of 9") whose value is their text, so a screen reader reads the
  document.

## Limits

- Video is VP8, VP9, AV1, H.264 and HEVC, in WebM, Matroska or MP4, with its sound: `media.load` gives a video (its poster
  in a `picture` or a preview), and `zui.media.video`'s `Player` plays it, decoding in a task on `run`'s `Io`
  (`Player.useIo`, which the video player calls) or, without one, in `Player.update` ([#982](https://github.com/forinda/z-ui/issues/982), [#983](https://github.com/forinda/z-ui/issues/983),
  [#984](https://github.com/forinda/z-ui/issues/984), [#985](https://github.com/forinda/z-ui/issues/985),
  [#986](https://github.com/forinda/z-ui/issues/986), [#987](https://github.com/forinda/z-ui/issues/987),
  [#988](https://github.com/forinda/z-ui/issues/988), [#989](https://github.com/forinda/z-ui/issues/989), [#993](https://github.com/forinda/z-ui/issues/993)). VP9's profiles 1 and 3 (4:2:2, 4:4:4) and RGB aren't
  decoded, and a reference of another size is scaled as the
  [specification's section 8.5.2.3](https://storage.googleapis.com/downloads.webmproject.org/docs/vp9/vp9-bitstream-specification-v0.6-20160331-draft.pdf)
  says (motion vector scaling) but unchecked against libvpx. H.264 is progressive 4:2:0 at 8 bits: interlaced,
  4:2:2, 4:4:4 and high bit depths say `Unsupported`, and a stream that skips frame numbers isn't concealed. HEVC
  is Main and Main 10 at 4:2:0 ([#989](https://github.com/forinda/z-ui/issues/989)); a picture's missing
  references aren't made up (8.3.3), so a stream cut at a CRA starts at the next one. H.264 and HEVC are covered by patent pools; whether an app may ship them is its maker's call.
- Ogg files are read (`zui.media.ogg`: streams, packets, Opus, Vorbis, FLAC and Theora headers); those holding Opus
  load as sounds ([Sound](/guide/sound), [#990](https://github.com/forinda/z-ui/issues/990)), the rest not yet.
- The video player has no `zui.builder` node yet; no buffering
  spinner: while decoding catches up the last frame stays ([#994](https://github.com/forinda/z-ui/issues/994)).
- Captions: WebVTT's STYLE blocks and cue classes, regions, vertical cues, ruby text and underline aren't applied;
  MP4's text tracks aren't read; character references are the common named ones and numeric ones
  ([#995](https://github.com/forinda/z-ui/issues/995)).
- A file dialog needs the desktop's portal on Linux; Windows has its own; macOS not yet.
- A preview can't show a file zui doesn't read (a ZIP, an office document); it shows its empty state.

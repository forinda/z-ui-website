---
title: "Fonts"
description: "How a zui app's text looks: the bundled Inter by default, an app's own font with its weights, the user's system fonts, fallbacks for emoji and other scripts, mono for code, sizes, variable fonts and font licenses."
group: "Start"
order: 10
---

# Fonts

zui draws text with its own font engine: it parses OpenType and TrueType files, shapes text and rasterizes glyphs,
with no FreeType or HarfBuzz. Widgets draw with `ui.faces`, a list of faces tried in order. This guide covers what's
in that list and how to change it.

## The default

An app that sets no `ui.faces` gets zui's bundled [Inter](https://rsms.me/inter/) in three weights: Regular for body
text, SemiBold for headings, Bold for titles. `ui.run` sets it up on its first frame; there's nothing to write.

An app that brings its own font can leave Inter out of its binary, about 1.2 MB, with `zui_options` in its root file:

```zig
pub const zui_options: zui.Options = .{ .bundled_sans = false };
```

Without Inter and without `ui.faces`, text draws nothing and zui logs a warning once.

## A font shipped with the app

Embed the files, parse them and register each face in the glyph cache. A `text.Face` is one font. Its `styles` are
the family's other weights and slants, which bold, italic and the type scale's headings use:

```zig
const std = @import("std");
const zui = @import("zui");

/// The app brings its own font: zui's Inter stays out of the binary.
pub const zui_options: zui.Options = .{ .bundled_sans = false };

/// The app's family, embedded: a face per weight it has. Parsed fonts
/// borrow these bytes, and the `Ui` draws with them until it's freed.
const Brand = struct {
    regular: zui.Font,
    semibold: zui.Font,
    bold: zui.Font,
    italic: zui.Font,
    styles: zui.text.Styles,
    faces: [1]zui.text.Face,

    /// Registers the four faces in the glyph cache and makes them the
    /// widgets' font. `b` must stay put while `ui` draws.
    fn init(b: *Brand, ui: *zui.Ui) !void {
        b.regular = try .parse(@embedFile("fonts/Brand-Regular.ttf"));
        b.semibold = try .parse(@embedFile("fonts/Brand-SemiBold.ttf"));
        b.bold = try .parse(@embedFile("fonts/Brand-Bold.ttf"));
        b.italic = try .parse(@embedFile("fonts/Brand-Italic.ttf"));
        b.styles = .{
            .semibold = .{ .font = &b.semibold, .id = try ui.glyphs.addFont(b.semibold) },
            .bold = .{ .font = &b.bold, .id = try ui.glyphs.addFont(b.bold) },
            .italic = .{ .font = &b.italic, .id = try ui.glyphs.addFont(b.italic) },
            // No bold italic: drawn from the italic, made bold.
        };
        b.faces = .{.{ .font = &b.regular, .id = try ui.glyphs.addFont(b.regular), .styles = &b.styles }};
        ui.faces = &b.faces;
    }
};

pub const App = struct {
    pub const Msg = enum { save };
    saved: bool = false,

    pub fn update(app: *App, msg: Msg) void {
        switch (msg) {
            .save => app.saved = true,
        }
    }

    fn screen(_: *const App, ui: *Ui) void {
        _ = ui.root().set(.padding, .all(.xl)).set(.gap, .md).mount(.{
            ui.label("Settings").set(.role, .title), // Bold
            ui.label("Appearance").set(.role, .heading), // SemiBold
            ui.label("Body text is Regular."),
            ui.button("Save").set(.kind, .primary).on(.click, .save),
        });
    }

    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        try zui.builder.render(f, app, screen);
    }
};

const Ui = zui.builder.Ui(App);

pub fn main(init: std.process.Init) !void {
    var ui = zui.Ui.init(init.gpa);
    defer ui.deinit();
    var brand: Brand = undefined;
    try brand.init(&ui);

    var window = try zui.Window.openFromEnv(init.gpa, init.environ_map, "org.example.Brand", null);
    defer window.close();
    var app: App = .{};
    try ui.run(init.io, &window, &app, App.build);
}
```

The font files go in `src/fonts/` beside `main.zig`, as `@embedFile` reads them relative to the file. Faces must stay
at one address while the `Ui` draws: keep them in `main`, as here, or in something that outlives `ui.run`. An
[asset set](/guide/images-files-and-assets) holds media, not fonts.

When the family lacks a weight or slant, zui makes it up, as FreeType does:

| Asked for | Without its face |
|---|---|
| SemiBold (headings) | The bold face, else the regular made bold |
| Bold | The regular face, its ink widened by an em/24 |
| Italic | The regular face, slanted 12° |
| Bold italic | The italic made bold, else the bold slanted |

`zui.fonts.Sans` is the same setup for Inter: `var sans: zui.fonts.Sans = undefined; try sans.init(&ui);`.

## The user's system fonts

`zui.fonts.discovery` finds installed fonts as fontconfig does, without fontconfig. It scans the XDG font folders
(`~/.local/share/fonts`, `/usr/share/fonts`...), resolves a font setting into a fallback list and maps the chosen
files into memory:

```zig
const discovery = zui.fonts.discovery;

/// The fonts a setting names, loaded and registered, as the widgets'
/// fallback chain: the first face that has a character draws it.
const SystemFonts = struct {
    loaded: discovery.Loaded,
    faces: []zui.text.Face,

    fn init(gpa: std.mem.Allocator, io: std.Io, env: *const std.process.Environ.Map, ui: *zui.Ui, setting: []const u8) !SystemFonts {
        var arena: std.heap.ArenaAllocator = .init(gpa);
        defer arena.deinit();
        // The catalog of installed fonts, kept in the app's cache folder:
        // scanned again only when a font folder changed.
        const dirs = try discovery.linuxDirs(arena.allocator(), .{
            .home = env.get("HOME"),
            .xdg_data_home = env.get("XDG_DATA_HOME"),
            .xdg_data_dirs = env.get("XDG_DATA_DIRS"),
        });
        var app_dirs = try zui.paths.dirs(gpa, env, "org.example.Reader");
        defer app_dirs.deinit(gpa);
        var catalog = try discovery.scanCached(gpa, io, dirs, app_dirs.cache);
        defer catalog.deinit();
        // Families tried left to right, then zui's sans for what none has.
        var sources: std.ArrayList(discovery.Source) = .empty;
        try discovery.resolve(arena.allocator(), &catalog, setting, .bundled_sans, &sources);
        var loaded = try discovery.load(gpa, io, sources.items, env.get("HOME"));
        errdefer loaded.deinit();
        const faces = try gpa.alloc(zui.text.Face, loaded.fonts.items.len);
        for (loaded.fonts.items, faces) |*font, *face| face.* = .{ .font = font, .id = try ui.glyphs.addFont(font.*) };
        ui.faces = faces;
        return .{ .loaded = loaded, .faces = faces };
    }

    fn deinit(s: *SystemFonts, gpa: std.mem.Allocator) void {
        gpa.free(s.faces);
        s.loaded.deinit();
    }
};
```

And in `main`, before `ui.run`:

```zig
var fonts = try SystemFonts.init(init.gpa, init.io, init.environ_map, &ui, "Inter, Noto Sans Arabic, Noto Sans Devanagari, emoji");
defer fonts.deinit(init.gpa);
```

- **The setting** is what an editor's font setting takes: comma-separated entries tried left to right. Each is a
  family name ("JetBrains Mono"), a file path ("/opt/fonts/My.ttf", "~/fonts/My.otf") or a generic name: `sans-serif`
  and `monospace` are zui's bundled fonts, and `emoji` is the system's color emoji font. Families not installed are
  skipped.
- **The scan** reads only each file's header and name tables. `scanCached` keeps the catalog in the app's cache
  folder and checks it with a `stat` per folder and file, so it scans again only when fonts changed.
- **Loading** maps the files: a 20 MB CJK font costs only the pages of it that are drawn.
- Malformed or unreadable fonts are skipped, never fatal. A setting of only paths and generic names needs no scan
  (`discovery.wantsCatalog`).

## Fonts loaded while the app runs

In zui v0.20.0 ([#1026](https://github.com/forinda/z-ui/issues/1026)). A font the app only meets at run time (one the user imports, a design project's
fonts) loads from bytes or a file:

```zig
const brand = try zui.fonts.loadFile(&ui, gpa, io, "Brand-Regular.ttf", .{ .fallbacks = ui.faces });
std.log.info("{s} {s}", .{ brand.family(), brand.style() }); // "Brand Sans Regular"
ui.faces = brand.faces(); // the font, then the app's fallbacks
```

- **From bytes or a file.** `zui.fonts.load(&ui, gpa, bytes, opts)` copies the bytes; `loadFile` reads a regular file
  (at most 32 MiB). A TrueType or OpenType font, or one face of a collection (`.index`).
- **Untrusted.** The bytes go through the same parser as every font: a truncated file or one whose tables lie is an
  error (`InvalidFont`), never a crash.
- **Names.** `family()` and `style()` from its `name` table, for a font list.
- **Faces.** `face()` is the font alone; `faces()` is it followed by `.fallbacks` (up to 8), what `ui.faces` or
  `f.faces` takes. A family's other files load the same way and go in `styles` (`brand.styles.bold =
  brand_bold.face()`), so bold and italic text uses them.
- **Unloading.** `brand.unload(&ui)` takes it out of the glyph cache and frees it, once no frame still to be drawn uses
  it. A draw list that still names it draws another font's glyphs, never freed memory. The only font registered can't
  be unloaded (`error.LastFont`), nor one another loaded font holds among its fallbacks (`error.InUse`): unload that
  one first.
- **Embedded fonts.** A face on bytes the app keeps (the bundled fonts, embedded and shared by every face set) is
  never unloaded or dropped (`ui.glyphs.dropFont`): its bytes aren't freed, and dropping moves every font on them to
  another, a new face set's copy too. Dropping is only for bytes about to be freed.

## Fallbacks

`ui.faces` is a fallback chain. Each character is drawn by the first face that has it, so a list of a Latin font,
then an Arabic one, then an Indic one, then an emoji font draws all four scripts:

```
Inter, Noto Sans Arabic, Noto Sans Devanagari, emoji
```

- **Emoji** come from the first face that has them in color (COLR or CBDT): put the emoji font after the text fonts,
  so digits and symbols the text font has stay in it. A variation selector picks: U+FE0F asks for the color emoji,
  U+FE0E for the text glyph.
- **Clusters stay whole.** A character inside a grapheme cluster keeps the cluster's face if it has it, so skin
  tones, flags, keycaps and joined emoji reach the font's ligatures.
- **Shaping follows the face.** Arabic joins, Indic scripts reorder and marks sit on their bases in whichever face
  draws them.

## Code and mono text

zui bundles JetBrains Mono (`zui.fonts.mono`, with `mono_bold` and `mono_italic`). A gutter takes its faces as an
option (`.faces`). A text area draws with the frame's faces, so swap them for the call:

```zig
/// The code in mono: the frame's faces swapped for the call.
fn editor(app: *App, f: *zui.Ui.Frame, rect: zui.DrawList.Rect) !void {
    const ui_faces = f.faces;
    f.faces = app.mono;
    defer f.faces = ui_faces;
    _ = try zui.widgets.textArea(f, @src(), rect, app.gpa, &app.code, .{ .label = "Code" });
}
```

`editor` is drawn by a [custom node](/guide/building-screens) (`ui.custom(app, editor)`), and `app.mono` is made once
in `main`:

```zig
const mono_font: zui.Font = try .parse(zui.fonts.mono);
const mono = [_]zui.text.Face{.{ .font = &mono_font, .id = try ui.glyphs.addFont(mono_font), .ligatures = false }};
```

`.ligatures = false` turns off a face's ligatures and contextual alternates. JetBrains Mono joins `->` and `!=` into
code ligatures with them on.

## Sizes and weights

Sizes come from the theme, not the face ([Themes](/guide/themes#type-scale)):

- `Theme.text_sizes`: `caption` 12, `body` 14, `code` 14, `heading` 15 and `title` 20 logical pixels.
- A label's `role` (`.title`, `.heading`, `.body`, `.caption`) picks its size, weight and color: a title is Bold, a
  heading SemiBold.
- A label's `weight` (`.regular`, `.semibold`, `.bold`) sets the weight alone.
- A [style](/guide/themes#styles-and-scoped-themes)'s `text_size` sets the body size for a region and scales the
  other sizes with it.

Sizes are logical pixels. On a 2× screen, or at 150 % zoom (`f.setZoom`), text is rasterized at that many device
pixels, never scaled up from a bitmap. Up to 20 pixels, glyphs are hinted lightly: the x-height lands on a whole
pixel, as FreeType's light hinting does.

## Variable fonts

A variable font holds many weights and widths in one file. `Font.instance` makes one of them, a font of its own that
shares the file's bytes, registered as any face:

```zig
/// A variable font at weight 450 and its optical size at 14: another
/// font sharing the file's bytes, registered as any face.
fn instanceFace(ui: *zui.Ui, base: *const zui.Font, out: *zui.Font) !zui.text.Face {
    out.* = base.instance(&.{
        .{ .tag = "wght".*, .value = 450 },
        .{ .tag = "opsz".*, .value = 14 },
    });
    return .{ .font = out, .id = try ui.glyphs.addFont(out.*) };
}
```

Values are in the axis's own units, clamped to its range. `font.axisCount()` and `font.axis(i)` list the axes (tag,
minimum, default, maximum). An instance is a face like any other: a variable font's Regular, SemiBold and Bold are
three instances in `Styles`.

## Licenses

Fonts are licensed works, and most free fonts' license, the SIL Open Font License, asks that it ship with the font.

- **zui's fonts.** Inter and JetBrains Mono are under the OFL. zui gathers their notices, with the rest of what it
  compiles in, as the named path `licenses`. Install it with your app, as
  [Getting started](/guide/getting-started#shipping-your-app) shows.
- **Your own fonts.** Ship each font's license file beside zui's: an `installFile` of `OFL.txt` into
  `share/licenses/<app>/`. Check a font's terms before embedding it; some commercial licenses don't allow it.

## Limits

- No vertical text.
- `linuxDirs` knows Linux's font folders; elsewhere, pass `scan` the folders yourself.
- No font picker widget; the catalog (`catalog.entries`: family, style, path, monospaced) holds what one would show.
- `ui.faces` is one list for the whole app; a region in another font swaps `f.faces` as above.

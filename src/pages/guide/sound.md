---
title: "Sound"
description: "Playing sounds and app-filled streams through the desktop's sound server with zui.Audio: WAV files, loops, volume, pause and stop, and what happens with no sound server."
group: "Start"
order: 24
---

# Sound

`zui.Audio` plays sounds: a chime when a timer ends, rain looping in the background, a tone the app makes as it
plays. It goes through the desktop's sound server (PipeWire or PulseAudio, on Linux) and mixes everything the app
plays into one stream. You bring the sounds, as WAV files; zui decodes, mixes and plays them.

This page starts with a whole app that rings a chime when a button is pressed, then goes through each part. The
focus example (`zig build focus`) uses everything on the page: rain loops while a session runs, pauses and stops with
it, and a chime plays at the end of each part.

## A first sound

Three pieces: a folder holding the sound, two lines in `build.zig` that build it into the app, and the code that
plays it.

**1. The sound.** Put a WAV file in a folder beside `build.zig` (any short WAV will do):

```text
chime/
├── build.zig
├── sounds/
│   └── chime.wav
└── src/main.zig
```

**2. `build.zig`.** After the executable (as [Getting started](/guide/getting-started) makes it), turn the folder
into a module the app imports as `sounds`:

```zig
const zui_dep = b.dependency("z_ui", .{ .target = target, .optimize = optimize });
const sounds = @import("z_ui").assetSet(b, zui_dep, b.path("sounds"));
exe.root_module.addImport("sounds", sounds);
```

**3. `src/main.zig`.** The hello app's shape ([Getting started](/guide/getting-started)), with a button that rings:

```zig
const std = @import("std");
const zui = @import("zui");
const sounds = @import("sounds"); // the `sounds/` folder, made a module in build.zig

pub const App = struct {
    audio: *zui.Audio,
    chime: zui.audio.Sound,

    pub const Msg = enum { ring };

    pub fn update(app: *App, msg: Msg) void {
        switch (msg) {
            // No sound server: `play` says so (`error.NoAudio`) and the app goes on without sound.
            .ring => _ = app.audio.play(app.chime, .{}) catch {},
        }
    }

    fn screen(_: *const App, ui: *Ui) void {
        _ = ui.root().set(.padding, .all(.xl)).mount(.{
            ui.button("Ring").set(.kind, .primary).on(.click, .ring),
        });
    }

    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        f.title = "Chime";
        try zui.builder.render(f, app, screen);
    }
};

const Ui = zui.builder.Ui(App);

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const env = init.environ_map;

    var ui = zui.Ui.init(gpa);
    defer ui.deinit();

    // 1. Connect to the desktop's sound server, on a thread of zui's own.
    var audio: zui.Audio = .init(gpa, .{
        .name = "Chime", // what the desktop's volume control shows
        .app_id = "org.example.Chime",
        .env = .{ // where the server is: these variables say
            .xdg_runtime_dir = env.get("XDG_RUNTIME_DIR"),
            .pulse_server = env.get("PULSE_SERVER"),
            .pulse_runtime_path = env.get("PULSE_RUNTIME_PATH"),
            .pulse_cookie = env.get("PULSE_COOKIE"),
            .xdg_config_home = env.get("XDG_CONFIG_HOME"),
            .home = env.get("HOME"),
        },
    });
    audio.start(); // returns at once; `audio` must stay where it is from here on (the thread holds it)
    defer audio.deinit(); // before `ui` goes

    // 2. Decode the WAV and hand it to the mixer, which keeps its own copy.
    var pcm = try zui.media.wav.decode(gpa, sounds.chime.bytes, .{});
    defer pcm.deinit(gpa);
    const chime = try audio.load(pcm);

    // 3. The app holds the `Audio` and the sound; `update` plays it.
    var window = try zui.Window.openFromEnv(gpa, env, "Chime", null);
    defer window.close();
    var app: App = .{ .audio = &audio, .chime = chime };
    try ui.run(init.io, &window, &app, App.build);
}
```

What each part does:

- **`@import("sounds")`** is the module `build.zig` made: `sounds.chime` is `sounds/chime.wav`, its bytes built
  into the binary ([Where sounds come from](#where-sounds-come-from)).
- **`zui.Audio`** is the connection to the sound server. `start` returns at once and connects on a thread of its
  own, so the window opens without waiting for it. That thread keeps a pointer to `audio`, so it stays a local of
  `main` (it must not be moved or copied once started), and the app holds a pointer to it.
- **`wav.decode` then `load`**: the WAV's bytes become samples, and the mixer takes its own copy of them (the
  `pcm` can go right after). `load` gives a `Sound`, a handle the app keeps.
- **`play`** in `update`, as any other reaction to a message. It returns a `Voice` (one playing of the sound), unused
  here: a chime ends by itself.
- **No sound server** (a container, a minimal session): `play` returns `error.NoAudio`. The app catches it and
  carries on silently.
- **Order:** the `Ui` is made first and the `Audio` let go (`deinit`) before it, as the `defer`s here do.

## Where sounds come from

zui doesn't come with sounds, and nothing in std plays them: the app brings its own files. There are two ways in.

**Built into the app**, as in [A first sound](#a-first-sound). `assetSet` turns a folder into a module, the same
call that builds in pictures ([Images, files and assets](/guide/images-files-and-assets#the-apps-own-pictures)), and
`addImport` gives it to the app under a name of your choosing (`sounds` here).

`@import("sounds")` is then that module: one declaration per file, named after it without its extension (`-` and
`.` as `_`), so `sounds/chime.wav` is `@import("sounds").chime`. Each is a `zui.media.Embedded`: its `name`, its
`kind` (`.wav`) and its `bytes`, the file built into the binary. Every file is checked when the app builds: one
zui can't read fails the build and names it. A new file in the folder is picked up by the next build.

**Read at run time.** A sound the user picks, or one next to the app, is a file like any other: read its bytes, then
decode them the same way.

```zig
const bytes = (try zui.Assets.readWhole(gpa, io, "/usr/share/my-app/bell.wav", 16 << 20)) orelse
    return error.FileNotFound;
defer gpa.free(bytes);
var pcm = try zui.media.wav.decode(gpa, bytes, .{});
```

`io` is `main`'s `init.io`. `readWhole` reads a regular file whole (at most the limit given; it never waits on a pipe) and returns null when it
can't be read. Its bytes are untrusted: `wav.decode` checks them and returns an error for a file that isn't a WAV it
can read.

## Playing and controlling

A sound is loaded once and played as often as needed, whichever way its bytes came. Each sound is loaded the same
way, here a chime and a rain loop:

```zig
const chime = try loadSound(gpa, &audio, @import("sounds").chime.bytes);
const rain = try loadSound(gpa, &audio, @import("sounds").rain.bytes);

_ = try audio.play(chime, .{}); // once
app.rain_voice = try audio.play(rain, .{ .loop = true, .volume = 0.6 }); // kept, to pause or stop it later
```

A `Voice` worth keeping goes in the app's state (a field of `App`, `rain_voice: ?zui.audio.Voice = null`), so a later
message can pause or stop it.

```zig
/// A WAV decoded and handed to `audio`, which keeps its own copy.
fn loadSound(gpa: std.mem.Allocator, audio: *zui.Audio, bytes: []const u8) !zui.audio.Sound {
    var pcm = try zui.media.wav.decode(gpa, bytes, .{});
    defer pcm.deinit(gpa);
    return audio.load(pcm);
}
```

`zui.media.wav` reads WAV files ([RIFF WAVE](https://learn.microsoft.com/en-us/windows/win32/xaudio2/resource-interchange-file-format--riff-),
with [`WAVEFORMATEXTENSIBLE`](https://learn.microsoft.com/en-us/windows/win32/api/mmreg/ns-mmreg-waveformatextensible)
headers): PCM at 8, 16, 24 and 32 bits, 32- and 64-bit floats, any rate up to 384 kHz and up
to 8 channels. A file cut short keeps its whole frames. A WAV in an `assetSet` folder is checked when the app
builds, like a picture, and `zui.media.load` gives it as `.sound`. `load` keeps its own copy of the samples, so the
app can free or reload its copy straight away. `unload` stops the sound's voices and frees it.

Each `play` returns a `Voice`:

- `audio.pause(v, true)` silences it where it is; `pause(v, false)` goes on from there.
- `audio.stop(v)` ends it.
- `audio.setVolume(v, 0.5)` sets its volume, from 0 to 2 (1 as recorded).
- `audio.setMasterVolume(x)` scales every voice.
- `audio.playing(v)` is false once the voice has ended or been stopped. After that the voice is stale: calls with it
  do nothing, even when another sound has taken its place.

A sound that ends by itself plays out to its last sample. When you pause or stop the last voice playing, it goes
quiet at once: what the server still holds is dropped. While another voice still plays, the server's buffer can't
be cut for one alone, so the paused or stopped voice is heard for up to the latency (`latency_ms`, 100 ms) before it
stops.

Up to 32 voices play at once and 64 sounds can be loaded. A sound at another rate than 48 kHz is resampled
linearly. That is fine for chimes and ambience, but can be heard on music far from 48 kHz.

## Following the sound server

`start` returns at once; the thread connects in the background. `audio.status()` is `starting` while it connects,
`ready` once the stream is made, and `unavailable` when there is no sound server. If the server goes away (it
restarts, the user logs out of it) the thread connects again after `retry_ms` (5 s).

An app that shows sound controls draws them from `status`: a Sound switch disabled while it's `unavailable`, with a
line saying why. The window is drawn again only when something happens, so to have it follow a change of status at
once (not at the next click), give `init` an `on_status`. The audio thread calls it at each change; `Ui.wake` (a
frame, from any thread) is the usual choice. It goes in `init`'s options, beside `.name`:

```zig
var audio: zui.Audio = .init(gpa, .{
    .name = "Chime",
    // ... as in A first sound
    .on_status = .{ .ctx = &ui, .call = struct {
        fn wake(ctx: *anyopaque) void {
            zui.Ui.wake(@ptrCast(@alignCast(ctx)));
        }
    }.wake },
});
```

The `Ui` has to exist before the `Audio` (it's what `on_status` wakes), and the `Audio` is let go first, so its
thread never wakes a `Ui` that's gone.

## Streams

For sound the app makes as it plays (a tone, a synthesizer), `stream` takes a callback. zui calls it on the audio
thread to fill 48 kHz stereo frames, interleaved:

```zig
const Tone = struct {
    phase: f32 = 0,
    fn fill(ctx: *anyopaque, out: []f32) usize {
        const t: *@This() = @ptrCast(@alignCast(ctx));
        var i: usize = 0;
        while (i < out.len) : (i += 2) {
            const x = 0.2 * @sin(t.phase);
            out[i] = x;
            out[i + 1] = x;
            t.phase += 2 * std.math.pi * 440 / @as(f32, zui.audio.rate);
            // Kept within one cycle: a phase that grows loses precision, and the pitch drifts.
            if (t.phase >= 2 * std.math.pi) t.phase -= 2 * std.math.pi;
        }
        return out.len / 2; // fewer frames than asked: it has ended
    }
};

// The mixer keeps `&tone` and calls it until the stream ends: `tone` must live that long (an app's field, not a
// local of a frame). Keep the voice to stop it.
app.tone = .{};
app.tone_voice = try audio.stream(.{ .ctx = &app.tone, .fill = Tone.fill }, .{});
```

The callback runs on the audio thread, with the `Audio`'s lock held. It must not call that `Audio`'s methods
(`play`, `stop`, `playing`...): they'd wait for the lock it holds, for ever. What it shares with the app's frames it
must guard itself.

## No sound server

With no server (a minimal session, a container) `play` and `stream` return `error.NoAudio`. An app keeps working
without sound: the focus example disables its Sound switch and Volume slider, and a caption under them says why.

## Testing

`.backend = .manual` starts no thread and connects to nothing. `audio.render(out)` pulls the mix, so a test can
check what would be heard:

```zig
var audio: zui.Audio = .init(testing.allocator, .{ .backend = .manual });
audio.start();
defer audio.deinit();
const v = try audio.play(try audio.load(pcm), .{ .loop = true });
var out: [960 * 2]f32 = undefined;
audio.render(&out); // 20 ms of the mix
```

## How it works

zui speaks the sound server's protocol itself, with no libpulse: PulseAudio's
[native protocol](https://gitlab.freedesktop.org/pulseaudio/pulseaudio/-/blob/master/src/pulsecore/native-common.h),
which PipeWire (through pipewire-pulse) speaks too. It has no written spec; its source is the reference. Every sound
is mixed into one stream at 48 kHz stereo on the audio thread, and everything that waits on the server happens
there. The frame thread only asks for things (play, pause, stop, set a volume), each taking the mixer's lock for a
moment. The audio thread holds that lock while it mixes, so a stream's callback must be short: a slow one makes those
calls wait too.

## Limits

- Linux only. On other systems `status` is `unavailable`.
- One stream for the whole app: the desktop's volume control shows the app, not each sound.
- No recording, no shared memory with the server, no TCP servers.
- Linear resampling, no filter.
- WAV only: compressed formats (MP3, Ogg, FLAC) are not read.

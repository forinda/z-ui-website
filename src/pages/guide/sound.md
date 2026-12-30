---
title: "Sound"
description: "Playing sounds and app-filled streams through the desktop's sound server with zui.Audio: WAV files, loops, volume, pause and stop, and what happens with no sound server."
group: "Start"
order: 24
---

# Sound

`zui.Audio` plays sounds through the desktop's sound server: PipeWire (through pipewire-pulse) or PulseAudio, over
PulseAudio's [native protocol](https://gitlab.freedesktop.org/pulseaudio/pulseaudio/-/blob/master/src/pulsecore/native-common.h)
that both speak (it has no written spec: its source is the reference). zui writes that protocol itself, with no
libpulse. It mixes every sound into one stream at 48 kHz stereo, on an audio thread of its own. Everything that waits
on the server happens there: the frame thread only asks for things (play, pause, stop, set a volume), each taking
the mixer's lock for a moment. The audio thread holds that lock while it mixes, so keep a stream's callback short
(see [Streams](#streams)): a slow one makes those calls wait too.

The focus example (`zig build focus`) uses everything on this page: rain loops while a session runs, pauses and stops
with it, and a chime plays at the end of each part.

## Starting

```zig
var audio: zui.Audio = .init(gpa, .{
    .name = "Focus", // what the desktop's volume control shows
    .app_id = "org.example.Focus",
    .env = .{
        .xdg_runtime_dir = env.get("XDG_RUNTIME_DIR"),
        .pulse_server = env.get("PULSE_SERVER"),
        .pulse_runtime_path = env.get("PULSE_RUNTIME_PATH"),
        .pulse_cookie = env.get("PULSE_COOKIE"),
        .xdg_config_home = env.get("XDG_CONFIG_HOME"),
        .home = env.get("HOME"),
    },
});
audio.start(); // `audio` must not move from here on
defer audio.deinit();
```

`start` returns at once; the thread connects in the background. `audio.status()` is `starting` while it connects,
`ready` once the stream is made, and `unavailable` when there is no sound server. If the server goes away (it
restarts, the user logs out of it) the thread connects again after `retry_ms` (5 s).

To redraw when the status changes (so sound controls switch off and on at once, not at the next click), give it
`on_status`. The audio thread calls it at each change; `Ui.wake` is the usual choice:

```zig
.on_status = .{ .ctx = &ui, .call = struct {
    fn wake(ctx: *anyopaque) void {
        zui.Ui.wake(@ptrCast(@alignCast(ctx)));
    }
}.wake },
```

Make the `Ui` first, and stop the `Audio` (`deinit`) before the `Ui` goes.

## Where sounds come from

zui doesn't come with sounds, and nothing in std plays them: the app brings its own files. There are two ways in.

**Built into the app.** Put the WAV files in a folder beside `build.zig`, say `sounds/`:

```text
my-app/
├── build.zig
├── sounds/
│   ├── chime.wav
│   └── rain.wav
└── src/main.zig
```

Turn the folder into a module with `assetSet`, the same call that builds in pictures
([Images, files and assets](/guide/images-files-and-assets#the-apps-own-pictures)), and give it to the app under a name
of your choosing:

```zig
// build.zig, after the executable (Getting started's)
const zui_dep = b.dependency("z_ui", .{ .target = target, .optimize = optimize });
const sounds = @import("z_ui").assetSet(b, zui_dep, b.path("sounds"));
exe.root_module.addImport("sounds", sounds);
```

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

`readWhole` reads a regular file whole (at most the limit given; it never waits on a pipe) and returns null when it
can't be read. Its bytes are untrusted: `wav.decode` checks them and returns an error for a file that isn't a WAV it
can read.

## Sounds

A sound is loaded once and played as often as needed, whichever way its bytes came:

```zig
var pcm = try zui.media.wav.decode(gpa, @import("sounds").chime.bytes, .{});
defer pcm.deinit(gpa); // `load` copies it
const chime = try audio.load(pcm);

_ = try audio.play(chime, .{}); // once
const rain_voice = try audio.play(rain, .{ .loop = true, .volume = 0.6 });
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

## Limits

- Linux only. On other systems `status` is `unavailable`.
- One stream for the whole app: the desktop's volume control shows the app, not each sound.
- No recording, no shared memory with the server, no TCP servers.
- Linear resampling, no filter.
- WAV only: compressed formats (MP3, Ogg, FLAC) are not read.

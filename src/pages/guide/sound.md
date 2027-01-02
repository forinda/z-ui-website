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

This page starts with a whole program, a small WAV player, then goes through each part. The focus example
(`zig build focus`) uses everything on the page too: rain loops while a session runs, pauses and stops with it, and a
chime plays at the end of each part.

## A complete player

Open… picks a WAV file in the desktop's file dialog; Play and Pause, Stop, Loop and Volume act on it. It's the hello
app's shape ([Getting started](/guide/getting-started)): one `src/main.zig`, the `build.zig` Getting started makes,
nothing else.

```zig
//! A WAV player: Open… picks a file, Play and Pause, Stop, Loop, Volume.
const std = @import("std");
const zui = @import("zui");

pub const App = struct {
    gpa: std.mem.Allocator,
    io: std.Io,
    audio: *zui.Audio,
    /// The file loaded, if any: its sound in the mixer, its name and length for the screen.
    sound: ?zui.audio.Sound = null,
    name_buf: [256]u8 = undefined,
    name: []const u8 = "",
    seconds: u64 = 0,
    /// What's playing now (one voice at a time here).
    voice: ?zui.audio.Voice = null,
    paused: bool = false,
    loop: bool = false,
    volume: f32 = 0.8,
    /// The open dialog's id while it's up; its answer comes in a later frame's `f.chosen`.
    dialog: ?u32 = null,
    problem: []const u8 = "",

    pub const Msg = enum { open, play, stop, volume };

    pub fn update(app: *App, f: *zui.Ui.Frame, msg: Msg) !void {
        switch (msg) {
            .open => app.dialog = f.chooseFile(.open, .{
                .title = "Open a sound",
                .filters = &.{.{ .name = "WAV sound", .globs = &.{"*.wav"}, .mimes = &.{"audio/wav"} }},
            }) catch |err| blk: {
                app.problem = if (err == error.NoPortal) "No file dialog on this desktop." else "The file dialog didn't open.";
                break :blk null;
            },
            .play => app.playOrPause(),
            .stop => app.stop(),
            .volume => if (app.voice) |v| app.audio.setVolume(v, app.volume),
        }
    }

    fn playOrPause(app: *App) void {
        if (app.voice) |v| if (app.audio.playing(v)) {
            app.paused = !app.paused;
            return app.audio.pause(v, app.paused);
        };
        const s = app.sound orelse return;
        app.voice = app.audio.play(s, .{ .loop = app.loop, .volume = app.volume }) catch {
            app.problem = "No sound server: nothing can play.";
            return;
        };
        app.paused = false;
    }

    fn stop(app: *App) void {
        if (app.voice) |v| app.audio.stop(v);
        app.voice = null;
        app.paused = false;
    }

    /// Reads, decodes and loads the file the dialog gave, in place of the last one.
    fn load(app: *App, path: []const u8) void {
        app.problem = "";
        const z = app.gpa.dupeSentinel(u8, path, 0) catch return;
        defer app.gpa.free(z);
        const bytes = (zui.Assets.readWhole(app.gpa, app.io, z, 64 << 20) catch null) orelse {
            app.problem = "That file can't be read.";
            return;
        };
        defer app.gpa.free(bytes);
        var pcm = zui.media.wav.decode(app.gpa, bytes, .{}) catch {
            app.problem = "That isn't a WAV file zui can play.";
            return;
        };
        defer pcm.deinit(app.gpa); // the mixer keeps its own copy
        const sound = app.audio.load(pcm) catch {
            app.problem = "No room for another sound.";
            return;
        };
        app.stop();
        if (app.sound) |old| app.audio.unload(old);
        app.sound = sound;
        app.seconds = pcm.durationMs() / 1000;
        const base = std.fs.path.basename(path);
        const n = @min(base.len, app.name_buf.len);
        @memcpy(app.name_buf[0..n], base[0..n]);
        app.name = app.name_buf[0..n];
    }

    fn screen(app: *const App, ui: *Ui) void {
        const quiet = app.audio.status() == .unavailable;
        const playing = if (app.voice) |v| app.audio.playing(v) and !app.paused else false;
        const title = if (app.sound == null) "No sound open" else ui.fmt("{s} ({d}:{d:0>2})", .{ app.name, app.seconds / 60, app.seconds % 60 });
        _ = ui.root().set(.padding, .all(.xl)).set(.gap, .lg).mount(.{
            ui.label(title).set(.role, .heading),
            ui.row().set(.gap, .sm).mount(.{
                ui.button("Open…").on(.click, .open),
                ui.button(if (playing) "Pause" else "Play").set(.kind, .primary).set(.disabled, app.sound == null or quiet).on(.click, .play),
                ui.button("Stop").set(.disabled, app.voice == null).on(.click, .stop),
            }),
            ui.switch_("Loop", .loop), // read at the next Play
            ui.slider("Volume", .volume).set(.min, 0).set(.max, 1).on(.change, .volume),
            ui.label(if (quiet) "No sound server: sound is off." else app.problem).set(.role, .caption),
        });
    }

    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        f.title = "Player";
        // The dialog answered: the file chosen, or nothing (cancelled).
        for (f.chosen) |c| if (app.dialog != null and c.id == app.dialog.?) {
            app.dialog = null;
            if (c.result == .chosen and c.paths.len > 0) app.load(c.paths[0]);
        };
        // A sound that ended by itself (not looping): back to Play.
        if (app.voice) |v| if (!app.audio.playing(v)) {
            app.voice = null;
        };
        try zui.builder.render(f, app, screen);
        // While a sound plays, look again soon, so the button turns back to Play when it ends.
        if (app.voice != null) f.redrawIn(250);
    }
};

const Ui = zui.builder.Ui(App);

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const env = init.environ_map;

    var ui = zui.Ui.init(gpa);
    defer ui.deinit();
    try ui.connectDesktop(env); // the file dialog is the desktop's

    var audio: zui.Audio = .init(gpa, .{
        .name = "Player", // what the desktop's volume control shows
        .app_id = "org.example.Player",
        .env = .{ // where the sound server is: these variables say
            .xdg_runtime_dir = env.get("XDG_RUNTIME_DIR"),
            .pulse_server = env.get("PULSE_SERVER"),
            .pulse_runtime_path = env.get("PULSE_RUNTIME_PATH"),
            .pulse_cookie = env.get("PULSE_COOKIE"),
            .xdg_config_home = env.get("XDG_CONFIG_HOME"),
            .home = env.get("HOME"),
        },
        // The window follows the sound server coming and going (the Play button's state).
        .on_status = .{ .ctx = &ui, .call = struct {
            fn wake(ctx: *anyopaque) void {
                zui.Ui.wake(@ptrCast(@alignCast(ctx)));
            }
        }.wake },
    });
    audio.start(); // connects on a thread of its own; `audio` stays here from now on
    defer audio.deinit(); // before `ui` goes

    var window = try zui.Window.openFromEnv(gpa, env, "Player", null);
    defer window.close();
    var app: App = .{ .gpa = gpa, .io = init.io, .audio = &audio };
    try ui.run(init.io, &window, &app, App.build);
}
```

What each part does:

- **`main` makes three things, in order.**
  - The `Ui`, with `connectDesktop`: the file dialog is the desktop's.
  - The `Audio`, the connection to the sound server. `start` returns at once and connects on a thread of its own,
    so the window opens without waiting. That thread keeps a pointer to `audio`, so it stays a local of `main`
    (never moved or copied once started), and the app holds a pointer to it. `on_status` wakes the window when the
    server comes or goes, so the buttons follow at once.
  - The window, then `run`. The `defer`s let go of the `Audio` before the `Ui`.
- **Open…** sends `.open`; `update` asks for the dialog (`f.chooseFile`) and keeps its id. The answer comes in a later
  frame's `f.chosen`, which `build` looks for by that id. The dialog stays up as long as the user likes while frames
  go on.
- **`load`** reads the file (`zui.Assets.readWhole`: a regular file whole, up to 64 MiB, null when it can't be read),
  decodes it (`zui.media.wav.decode`, which checks the bytes: another app's file is untrusted) and hands the samples
  to the mixer (`audio.load`, which keeps its own copy, so the decoded `pcm` goes at once). It gives a `Sound`, a
  handle the app keeps. A new file stops what played and `unload`s the old sound.
- **Play** starts a `Voice` (one playing of the sound) with the Loop and Volume set now; pressed again while it
  plays, it pauses or goes on. **Stop** ends the voice. **Volume** moves the voice playing (`setVolume`); Loop is read
  at the next Play.
- **A sound ending by itself:** `audio.playing(v)` turns false, and `build` forgets the voice, so the button says
  Play again. Nothing tells the frame loop the moment it ends, so while a voice plays the frame asks to be drawn again
  in 250 ms (`redrawIn`).
- **No sound server** (a container, a minimal session): `status` is `unavailable` and `play` returns
  `error.NoAudio`. Play is disabled and a caption says why; the rest of the app works.

To build a sound into the app instead of opening one, see [Where sounds come from](#where-sounds-come-from).

## Where sounds come from

zui doesn't come with sounds, and nothing in std plays them: the app brings its own files. There are two ways in.

**Built into the app.** Put the WAV files in a folder beside `build.zig`, say `sounds/`, and turn the folder into a
module with `assetSet`, the same call that builds in pictures
([Images, files and assets](/guide/images-files-and-assets#the-apps-own-pictures)). `addImport` gives it to the app
under a name of your choosing:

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

**Read at run time**, as the player does: a sound the user picks, or one next to the app, is a file like any other.
Read its bytes, then decode them the same way.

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
way, here a chime and a rain loop built in from a `sounds/` folder holding `chime.wav` and `rain.wav`
([Where sounds come from](#where-sounds-come-from)):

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

Opus files play the same way. `zui.media.opus.file.decode` reads an Ogg Opus file (`.opus`, `.ogg`), or a WebM,
Matroska or MP4 file holding Opus and no picture, and gives the same `Pcm`, at 48 kHz:

```zig
var pcm = try zui.media.opus.file.decode(gpa, @import("sounds").theme.bytes, .{});
defer pcm.deinit(gpa);
const theme = try audio.load(pcm);
```

`zui.media.load` gives these as `.sound` too, so an Opus file in an `assetSet` folder is checked when the app builds
and its kind is `.ogg` (or `.webm`, `.matroska`, `.mp4`). The decoder is [RFC 6716](https://www.rfc-editor.org/rfc/rfc6716)'s
(with [RFC 8251](https://www.rfc-editor.org/rfc/rfc8251)'s fixes), all three of its layers: SILK for speech, CELT
for music, and the two together. The file's header ([RFC 7845](https://www.rfc-editor.org/rfc/rfc7845)) says what to
skip at the start, how loud to play it and how its channels are laid out, mono and stereo or up to 8 channels in
the surround order; the end is cut where the file says the sound ends. A packet that reaches the decoder but doesn't parse is
filled in from the ones before it, as a dropped packet on a call is; an Ogg page that fails its checksum is
dropped with its packets, and nothing fills that gap. The whole file is decoded when it loads, at most 2^25 samples (about
five minutes of stereo) by default: `.{ .max_samples = ... }` takes more.

FLAC files too: `zui.media.flac.decode` reads a `.flac` file and `decodeContainer` FLAC in Ogg, WebM, Matroska or
MP4, each giving the same `Pcm` at the file's own rate, the samples exactly as they were recorded
([RFC 9639](https://www.rfc-editor.org/rfc/rfc9639)); `zui.Audio` resamples them to its 48 kHz. Through
`zui.media.load` its kind is `.flac` (or the container's). Each frame carries two checksums; a frame that fails
them is passed over, the rest still play. Its budget is `max_samples` too.

MP3 files the same way: `zui.media.mp3.decode` gives the `Pcm`, its kind through `load` `.mp3`. Tags before
and after the audio are stepped over, and when the encoder left its delay and padding in the first frame (LAME
does), they're trimmed, so a loop made of an MP3 starts and ends on the samples that were encoded.
`zui.media.mp3.probe` reads the first frame alone (rate, channels, frame count) and `seekOffset` turns a share of
the time into where in the file to look.

Vorbis too: `zui.media.vorbis.file.decode` reads Ogg Vorbis, WebM and Matroska holding Vorbis, and `load` gives
them as sounds of the container's kind. An Ogg stream ends where its last page says, so a loop is the samples
encoded. Vorbis lays out 5.1 as front left, centre, front right, rear left, rear right, LFE, and the samples come in
that order.

AAC as well: `zui.media.aac.decode` reads ADTS streams (`.aac`, their kind through `load` `.aac`), and MP4,
QuickTime, WebM and Matroska files holding AAC. In MP4 the encoder's priming is dropped as the edit list says,
and the sound ends at the movie's duration. AAC's 5.1 comes centre first: centre, front left, front right, rear
left, rear right, LFE. Only AAC-LC is decoded. AAC's core patents have largely expired, but patent pools still
license AAC: an app shipping it should check what applies to it.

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

## A player for a sound

`widgets.audioPlayer` plays a sound in a rect, as the video player plays a video: play and pause, the time, a seek
bar over an overview of the sound's levels, mute and a volume slider. The view keeps its own copy of the samples
in the `Audio` it plays through.

```zig
// Once, after decoding the file:
var memo = try zui.widgets.AudioView.init(&app.sound, pcm);
defer memo.deinit();

// Each frame:
try zui.widgets.audioPlayer(f, @src(), rect, &memo, .{ .label = "Voice memo" });
```

The time shown is what's being heard (`Audio.position`: the mixer's place less what the sound server holds
queued), not the wall clock. A focused player takes Space or K to play and pause, J and L to go back and on 10
seconds, Left and Right 5, Home and End, Up and Down for the volume, and M to mute. Nothing plays until asked
(`.autoplay = true` plays at once, except under reduced motion). With no sound server the play button is off and
the player says why; the length and the overview still show. Screen readers hear one node, named by `label`,
saying the state and the time ("Playing, 0:12 of 3:30", "Ended").

`AudioView`'s `play`, `pause`, `seek` and `setVolume` drive it from code too.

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
    // ... as in the player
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

## A long sound, streamed

An hour of music or an internet radio stream shouldn't be decoded whole before it plays. `zui.Streamed` plays an Ogg
Opus file as it decodes it: a `media.opus.Stream` reads it a page at a time from a
[`media.Source`](/guide/images-files-and-assets#large-files), and a task on `run`'s `Io` decodes about 2 seconds
ahead into a ring that the mixer takes from. A `widgets.AudioView` made with `initStreamed` plays it in the audio
player, as any other sound:

```zig
// Kept for as long as the sound plays: the file, its stream and its player.
app.file = try zui.media.source.File.open(gpa, io, std.Io.Dir.cwd(), "concert.opus", .{});
app.stream = try zui.media.opus.Stream.open(gpa, .{ .file = app.file });
app.streamed = try zui.Streamed.init(gpa, &app.audio, app.stream, .{});
app.view = zui.widgets.AudioView.initStreamed(&app.audio, app.streamed);

// In a frame: decoded off the frame's thread from now on.
if (f.io) |io| app.streamed.useIo(io);
try zui.widgets.audioPlayer(f, @src(), rect, &app.view, .{ .label = "Concert" });
```

Seeking doesn't read the file from the start. It halves its way to the page 80 ms before the time asked
([RFC 7845 §4.6](https://www.rfc-editor.org/rfc/rfc7845#section-4.6)), decodes from there, and drops what comes
before the time. A chained file, where each song is a stream of its own (an internet radio recording), plays on from
one to the next. Each song's `OpusTags` are in `stream.tags` (`tags.get("TITLE")`), and `stream.chain` counts the
songs. Both belong to the decoding: while a task decodes (`useIo`), they change on its thread and aren't safe to read
from the frame, and they may already be the next song's. The decoding runs up to 2 seconds ahead of what's heard, so `streamed.chain()`, `position()` and `length()`
are the song being heard, and a seek goes into that song, even when the decoding has reached the next one.
`stream.seekIn(chain, frame)` goes back to an earlier song.

If the decoding falls behind, the player plays silence until it catches up; it never stops early. When it's paused,
the sound server may still hold what was sent ahead of it. If another voice keeps playing, that plays out, and the
position moves on with it. If the server drops it instead (nothing else playing), playing on decodes it again from
exactly what was heard. Close them in the reverse order: the view, `streamed.deinit()`, `stream.close()`, then `file.close()`.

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
- WAV, Opus, FLAC, MP3, Vorbis and AAC-LC only. A file is decoded whole, except an Ogg Opus file played through
  `zui.Streamed`, which plays at normal speed; its `stream.tags` are the decoding's, not the song heard (up to 2
  seconds ahead), and no call gives the heard song's tags yet. A FLAC stream's MD5 isn't
  checked. Vorbis streams using floor 0 (none written since libvorbis 1.0) are refused. HE-AAC plays its AAC core
  alone (half the rate, no high band); Main, LTP and other AAC object types, 960-sample frames, and streams
  laid out by a program config element are refused.
- A sound of more than two channels plays its first two channels. For Opus those are front left and front
  centre with 3, 5, 6, 7 or 8 channels, and front left and right with 4
  ([RFC 7845](https://www.rfc-editor.org/rfc/rfc7845), section 5.1.1.2).
- Opus and FLAC decoded whole (`media.load`): of a chained Ogg file, the first stream only; `zui.Streamed` plays a
  chained Ogg Opus file through. In an MP4 file an edit list's trim isn't read: the end is the
  movie's duration. A lost packet of speech (SILK) is filled in exactly as RFC 6716's own decoder fills it in. For
  music (CELT), that decoder repeats the last pitch for the first five lost frames and fills in noise after them;
  zui always fills in noise shaped like what came before, which sounds rougher on short losses.

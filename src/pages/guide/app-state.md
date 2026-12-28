---
title: "App state"
description: "Values that rebuild only the windows reading them (State, Derived), data loaded from a server by key (Resource), the app's state saved to a file that survives new versions (Persisted), and pollers the frame loop runs."
group: "Start"
order: 18
---

# App state

A zui app owns its data and builds its windows from it each frame. Changes made by the app's own widgets are seen
at once, because they happen in a frame. Changes that come from elsewhere (a worker thread, a timer, a server's
answer) need the frame loop to notice them. zui has four pieces for that:

- `zui.State(T)` and `zui.Derived(T)`: values that, when they change, rebuild only the windows that read them;
- `zui.Resource(T)`: data loaded from a server by key, with loading, stale and failed views;
- `zui.Persisted(T, spec)`: the app's state in a file, typed and versioned;
- `zui.History(Ctx, Change)`: undo and redo of the app's own changes;
- pollers: anything the frame loop should look at each turn.

## State and Derived

A `State` holds a value and a version. A frame that reads it with `get(f)` records the read in its window. `set`
from any thread bumps the version and wakes the loop, which then builds again only the windows whose last frame read
a value that changed. Nothing else runs on `set`: no callbacks, only a counter and a wake. This is the model of
signals libraries (Solid, Preact).

```zig
const App = struct {
    progress: zui.State(u32),
    // ...
};

var ui = zui.Ui.init(gpa);
var app: App = .{ .progress = .init(&ui, 0) };
defer app.progress.deinit();

// In a frame: the window that shows it is rebuilt when it changes.
const done = app.progress.get(f);

// On a worker thread: no allocation, a spin lock and a wake.
fn bump(_: void, n: *u32) void {
    n.* += 1;
}
app.progress.update({}, bump);
```

- `get(f)` reads in a frame; `peek()` reads without recording (any thread).
- `set(v)` replaces the value; `update(ctx, f)` changes it in place under its lock, so no other `set` comes between
  the read and the write. A change made from the value before (a count going up) is an `update`: a `set` of a
  value read earlier loses what another thread did meanwhile.
- Keep a `State` at one address while frames read it (a field of the app, not a copy), and `deinit` it before it
  goes, which drops the windows' reads of it.
- A window that read nothing that changed isn't built. A value no frame read builds nothing when set.

A `Derived` is a value computed from `State`s and other `Derived`s. It computes again only when one of the values it
read changed, and a frame reading it records those inputs, so its window follows them too:

```zig
total: zui.Derived(u64) = .{},

fn sum(app: *App, deps: *zui.state.Deps) u64 {
    return app.done.get(deps) + app.failed.get(deps);
}

// In a frame:
const n = app.total.get(f, app, sum);
```

Read the inputs with the `deps` you're given, not with the frame, so the `Derived` knows what it depends on.
`Derived` is read on the loop's thread only, and the values it reads must outlive it.

One `State` read by several windows builds each of them again when it's set; each window keeps its own widget
state (scrolling, focus). `app.count.expose("count")` shows it in the [debug console](/how-it-works/debug-server#console):
listed, read and set from `zui get count`, `zui set count 7` or an agent, the windows reading it built again.

## Undo and redo

`zui.History(Ctx, Change)` keeps the app's own changes as commands: each `Change` knows how to `apply` itself (do,
redo) and `revert` itself (undo), and frees what it owns in `deinit`. Changes made between `begin` and `end` are one
step; at most `max_steps` steps are kept (100), the oldest dropped.

```zig
const Edit = union(enum) {
    rename: struct { index: usize, old: []u8, new: []u8 },
    pub fn apply(e: *const Edit, doc: *Doc) !void { ... }
    pub fn revert(e: *const Edit, doc: *Doc) !void { ... }
    pub fn deinit(e: *Edit, gpa: std.mem.Allocator) void { ... }
};
var history: zui.History(*Doc, Edit) = .init(gpa, .{});

try history.do(&doc, .{ .rename = ... }); // applied and kept
history.begin(); // several changes, one undo
try history.do(&doc, a);
try history.do(&doc, b);
history.end();
```

`do` reserves its room first: out of memory, or `apply` failing, leaves the state and the history as they were. A
`revert` failing halfway puts back what it had reverted and returns its error; a change after an undo drops what
could be redone. `apply` and `revert` must be all or nothing. If putting a failed step back fails too, `undo` or
`redo` returns `error.Inconsistent` and the history keeps where the step was cut: the next `undo` or `redo` goes on
from there, nothing done twice, and `do` waits until then.

The Edit menu and Ctrl+Z go to the focused text widget first, else to the history. `history.actions(f)` gives Undo
(Ctrl+Z) and Redo (Ctrl+Shift+Z) for the app's action list, enabled when either has something to undo; when one is
heard, `history.edit(f, &doc, op)` sends it on (`zui.History`'s `opOf` names the op). A focused text field keeps
its own Ctrl+Z.

## Resource

`zui.Resource(T)` loads data from a server by key, as frames read it. The key is the URL, fetched with GET; the app
gives the function that parses a 2xx body into a `T`.

```zig
const Users = zui.Resource(UserList);

fn parseUsers(gpa: std.mem.Allocator, body: []const u8) !UserList { ... }

const users = try Users.init(&ui, gpa, parseUsers, .{ .fresh_ms = 60_000 });
defer users.deinit();

// In a frame:
const view = try users.get(f, "https://api.example.org/users");
switch (view.status) {
    .loading => try w.spinner(f, rect, .{}),
    .loaded, .stale => |list| showUsers(f, list),
    .failed => |why| showError(f, why),
}
```

- **Views.** `loading` until the first answer; `loaded` with the value; `stale` with the value while it's fetched
  again; `failed` with a `zui.ResourceFailure`: the request couldn't start (`start`, tried again at the next read),
  the network (`net`), a status that isn't 2xx (`status`), or the parse function's error (`parse`). `View.last` is
  the value shown, whatever the status.
- **Staleness.** A value older than `Options.fresh_ms` (30 s by default) shows as `stale` and is fetched again when
  it's read. `refresh(f, key)` fetches again now, unless a fetch is already on its way (then it does nothing: a
  change on the server during that fetch may not be in its answer) or no frame has read the key. During a mutation
  it fetches once the mutation is done.
- **Retries.** Each fetch is tried again with backoff after a connection that failed or timed out connecting, or a 408, 429 or 5xx answer
  (`Options.retry`, the [network](/guide/network) layer's retries). Bodies are held to 1 MiB unless
  `Options.limits` says otherwise.
- **Only readers rebuild.** An answer landing rebuilds only the windows that read that key, as a `State` does.
  Answers are parsed and swapped in by the loop between frames, so a `*const T` a frame was given stays valid for
  that frame.
- **Unread keys go.** After frames are built, a key no window's last frame read is dropped and its request
  cancelled. A key with a mutation on its way is kept until the mutation ends: the mutation isn't cancelled and can
  still reach the server after no window reads the key.
- **Mutations.** `mutate(f, key, value, request)` shows `value` at once and sends the app's request. A 2xx answer
  fetches the key again. Anything else puts back the value from before and keeps why in `View.refused`, until
  `clearRefusal(key)` or the next mutation. `View.mutating` is true while one is on its way. One mutation a key at a
  time: another returns `error.Busy`. A fetch that lands during a mutation is dropped, and the key is fetched again
  after it. A streamed request (`.stream` set) is refused with `error.InvalidRequest`: the answer's body
  isn't read.

`Resource` is the pattern of SWR and TanStack Query (stale-while-revalidate). It needs `ui.run`'s `Io`: outside the
loop, a fetch fails to start.

## Persisted

`zui.Persisted(T, spec)` keeps the app's state, a plain struct, in a JSON file, and reads it back at the next launch.
Every field of `T` needs a default; fields are text (`std.ArrayList(u8)`), lists of rows, nested structs, bools,
numbers, enums and optionals of those.

```zig
const State = struct {
    recent: std.ArrayList(std.ArrayList(u8)) = .empty,
    zoom: f64 = 1,
    sort: enum { name, date } = .name,
};
const Saved = zui.Persisted(State, .{});

var dirs = try zui.paths.dirs(gpa, init.environ_map, "org.example.App");
var saved = try Saved.load(gpa, init.io, dirs.state, "state.json", .{});
defer saved.deinit(); // saves a change still owed
try saved.attach(&ui);

// In a frame, after changing saved.value:
saved.value.zoom = 1.25;
saved.changed(f.time_ms);
```

- **Batched saves.** `changed` asks for a save `Options.save_delay_ms` (1 s) after the first change since the last
  save; later changes don't move it. `attach` lets the frame loop make it on time. The state is written as JSON on
  the loop's thread, and the file (written, synced, renamed) in a task on `run`'s `Io`, one at a time, so frames
  don't wait for the disk. When no task can be started, the save is written on the loop's thread, and that frame
  waits. Without `attach`, call `poll(now_ms)` yourself, or `save()`.
- **Crash-safe.** A save writes a temporary file beside the old one, syncs it, renames it over the old one and syncs
  the folder: a crash leaves the old file or the new one, never half of one. A failed save leaves the file as it was,
  keeps the error in `save_error` and tries again at the next change.
- **Versions and upgrades.** The file holds a version number. List the older shapes, oldest first, in
  `.{ .versions = &.{ V1, V2 } }`; `T` is then version 3. Each newer shape (and `T`) has
  `pub fn upgrade(gpa: std.mem.Allocator, old: *Prev) !Next`, a compile error naming it if missing. An older file
  is read as its shape and upgraded step by step (`upgraded_from` says from which). Its bytes are kept as
  `state.json.v1` by the first save, never over an earlier copy.
- **Files that don't read are kept aside.** A file past `Options.max_bytes` (1 MiB), that isn't JSON, is the wrong
  shape, is nested past 64 or holds more than 65,536 values, or whose upgrade fails, is renamed to
  `state.json.broken` (then `.broken-2`, up to 9, never over an earlier one), and the state starts from the defaults.
  `problem` says what happened (`kept_aside` with the name it went to).
- **Read only.** A file that can't be kept aside or read at all (a FIFO, a folder, no permission), or that a newer
  version of the app wrote (`too_new`), makes the state `read_only`: it's never written over, and `save` returns
  `error.ReadOnly`.
- No file is the first launch: the defaults.
- **In a folder you opened.** `loadIn(gpa, io, dir, name, opts)` takes a `std.Io.Dir` the app opened and keeps open
  (zui never closes it): every read, keep-aside rename, temporary file and rename goes through it. An app that keeps
  state inside a folder it doesn't own (a project's `.zui-studio`) checks the folder isn't a link once, as it opens
  it, and that check holds for every save after (#1033).

## Task

`zui.Task(T)` runs the app's own work off the frame thread: scanning fonts, reading recent files, opening a project.
The function reports progress from its thread; frames read it, and the result once it's done. A startup splash:

```zig
const Startup = struct { dirs: []const []const u8 };

fn scan(s: Startup, p: *const zui.task.Progress) !Catalog {
    var cat: Catalog = .{};
    for (s.dirs, 0..) |dir, i| {
        if (p.cancelled()) return error.Canceled;
        p.report(@as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(s.dirs.len)), dir);
        try cat.scan(dir);
    }
    return cat;
}

var startup: zui.Task(Catalog) = .init(&ui); // where it stays, as a State
defer startup.deinit();

// In a frame:
if (startup.get(f).status == .idle) try startup.start(f, Startup{ .dirs = dirs }, scan);
const s = startup.get(f);
switch (s.status) {
    .running, .idle => {
        try w.progress(f, bar, s.fraction, .{ .label = "Loading" });
        try w.label(f, line, s.text(), .{ .color = f.theme.colors.text_muted });
    },
    .done => if (startup.take()) |cat| app.catalog = cat,
    .failed => try showError(f, s.err.?),
    .cancelled => {},
}
```

- **Where it runs.** On `ui.run`'s `Io` (`f.io`), in a group of the task's own. Outside the loop there's no `Io`:
  `start` runs the function there and then, on the frame's thread, as zui's other jobs do.
- **Progress.** `report(fraction, text)` from any thread: a fraction from 0 to 1 (null when it isn't known, for an
  indeterminate bar) and a line, kept to 160 bytes, cut on a character. Only the windows that read the task
  (`get`) are built again as it moves.
- **The end.** `get(f).status` is `done` with the result for `take` (once), `failed` with the function's error in
  `err`, or `cancelled` after `cancel` (a result made anyway is freed through `T.deinit` when `T` has one).
- **One at a time.** A second `start` while it runs is `error.Busy`. `deinit` cancels it and waits for the function
  to return.
- **Tests.** A headless window's turn waits for running tasks, so a test sees each one land.

## Pollers

`Resource` and `Persisted.attach` use one hook, open to any app: `ui.addPoller(.{ .ctx, .poll, .sweep })`. The loop
calls `poll(ctx, now_ms)` each turn on its own thread, at the frame clock, and it returns when it wants to be polled
again (null: next turn). The optional `sweep(ctx, mark)` runs after frames are built and is told the mark every value
the windows' last frames read now carries, so a poller can drop what no window shows. `ui.removePoller(ctx)` stops
it.

## Limits

- `State` copies `T` under a spin lock: keep it plain data. Memory a value owns is the app's to keep alive.
- A `Derived` remembers at most 16 inputs (`zui.state.max_inputs`). Past that it computes on every read, which is
  logged once.
- No builder binding to a `State` yet: read it in a `custom` node or in `update`. `expose` shows no text values.
- `History` doesn't merge like changes (typing joined into one step is `TextHistory`'s).
- `Resource` parses bodies on the loop's thread, whole. Stale keys are fetched again when read, not on a timer. The
  key is the URL, with the same `Options.headers` for every fetch, and no cache is shared between resources.
- `Persisted` saves on the caller's thread unless attached inside `run`. Two processes writing one file aren't
  guarded. `ui.singleInstance` keeps one instance a session (it's the session bus's), not one a file: two sessions
  sharing the state folder need a lock of their own. No maps or unions in `T`.

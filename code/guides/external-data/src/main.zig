//! Shelf: a reading list kept in a JSON file the app doesn't own. The
//! External data guide (https://zui.forinda.org/guide/external-data)
//! walks through it: the file read off the frame thread (`zui.Task`),
//! looked at again every half second and read again when it changed
//! (its size and mtime, `zui.Assets.fileStamp`), and an edit made to
//! the file as it is then, written back whole, atomically.
//!
//! `zig build run -- books.json` runs it on that file.

const std = @import("std");
const zui = @import("zui");

pub const std_options: std.Options = .{ .log_level = .info };

// #region data
/// A book as the file has it.
pub const Book = struct {
    title: []const u8,
    author: []const u8 = "",
};

/// What a read gave: the books, in an arena of their own. A `Task`'s
/// result is plain data the frame takes; one left behind is freed by
/// `deinit`.
pub const Shelf = struct {
    arena: std.heap.ArenaAllocator,
    books: []const Book,

    pub fn deinit(s: *Shelf) void {
        s.arena.deinit();
    }
};

/// The most the app reads: a file past it is refused, not read.
const max_bytes = 1 << 20;
// #endregion data

// #region read
/// Where a read reads from: copied into the task, so it outlives nothing.
const Source = struct {
    gpa: std.mem.Allocator,
    io: std.Io,
    path: []const u8,
};

/// The file read and parsed, off the frame thread. Its errors are the
/// task's: a frame sees them as `failed`.
fn readShelf(src: Source, progress: *const zui.task.Progress) !Shelf {
    progress.report(null, "Reading");
    var arena: std.heap.ArenaAllocator = .init(src.gpa);
    errdefer arena.deinit();
    const a = arena.allocator();
    const bytes = try std.Io.Dir.cwd().readFileAlloc(src.io, src.path, a, .limited(max_bytes));
    const books = try std.json.parseFromSliceLeaky([]const Book, a, bytes, .{
        .ignore_unknown_fields = true,
        .allocate = .alloc_always, // the strings outlive `bytes`' reuse
    });
    return .{ .arena = arena, .books = books };
}
// #endregion read

pub const App = struct {
    gpa: std.mem.Allocator,
    io: std.Io,
    path: []const u8,
    /// The last read that worked; null before the first.
    shelf: ?Shelf = null,
    read: zui.Task(Shelf),
    /// The file as last read, and when to look at it next.
    stamp: ?zui.Assets.Stamp = null,
    looked: bool = false,
    next_look_ms: i64 = 0,
    /// Why the last read failed, until one works: read again at each look
    /// meanwhile (a file missing, or not readable, for now).
    read_error: ?anyerror = null,
    /// Why the last write failed, until one works.
    write_error: ?anyerror = null,
    /// The read as this frame saw it, for the screen.
    reading: zui.task.Snapshot = .{},
    selected: usize = 0,

    pub const Msg = enum { add };

    /// How often the file is looked at: a stat, cheap, never a read
    /// unless it changed.
    const look_ms = 500;

    pub fn init(ui: *zui.Ui, gpa: std.mem.Allocator, io: std.Io, path: []const u8) App {
        return .{ .gpa = gpa, .io = io, .path = path, .read = .init(ui) };
    }

    pub fn deinit(app: *App) void {
        app.read.deinit();
        if (app.shelf) |*s| s.deinit();
    }

    fn books(app: *const App) []const Book {
        return if (app.shelf) |s| s.books else &.{};
    }

    // #region watch
    /// Each frame, before the screen: a finished read taken, and the
    /// file looked at when it's time.
    fn watch(app: *App, f: *zui.Ui.Frame) void {
        if (app.read.take()) |s| {
            if (app.shelf) |*old| old.deinit();
            app.shelf = s;
            app.selected = @min(app.selected, s.books.len -| 1);
            app.read_error = null;
        }
        const was = app.read.state.peek();
        if (was.status == .failed) app.read_error = was.err;
        const running = was.status == .running;
        if (f.time_ms >= app.next_look_ms) {
            app.next_look_ms = f.time_ms + look_ms;
            var buf: [std.fs.max_path_bytes]u8 = undefined;
            const path = std.fmt.bufPrintSentinel(&buf, "{s}", .{app.path}, 0) catch return;
            const stamp = zui.Assets.fileStamp(app.io, path);
            const due = !app.looked or app.read_error != null or !std.meta.eql(stamp, app.stamp);
            if (due and !running) {
                app.looked = true;
                app.stamp = stamp;
                app.read.start(f, Source{ .gpa = app.gpa, .io = app.io, .path = app.path }, readShelf) catch {};
            }
        }
        // Read in the frame, after any start: a read finishing builds it again.
        app.reading = app.read.get(f);
        if (app.reading.status != .running) f.redrawIn(@intCast(@max(0, app.next_look_ms - f.time_ms)));
    }
    // #endregion watch

    // #region write
    /// One more book added to the file as it is now, not as the screen last
    /// showed it (another program, or an add not yet read back, may have
    /// changed it), every field kept, even those the app doesn't read.
    /// Written whole to a file beside the real one, then renamed over it: a
    /// reader never sees half a file. A file that's there but can't be read
    /// or isn't a list, or that would grow past what a read takes, is left
    /// alone.
    fn add(app: *App, title: []const u8) !void {
        var arena: std.heap.ArenaAllocator = .init(app.gpa);
        defer arena.deinit();
        const a = arena.allocator();
        const dir = std.Io.Dir.cwd();
        // ponytail: read on the frame thread, as small as the write.
        const bytes = dir.readFileAlloc(app.io, app.path, a, .limited(max_bytes)) catch |err| switch (err) {
            error.FileNotFound => "[]",
            else => return err,
        };
        // Numbers kept as written, so a decimal a float can't hold goes back as it came.
        var file = try std.json.parseFromSliceLeaky(std.json.Value, a, bytes, .{ .parse_numbers = false });
        if (file != .array) return error.NotAList;
        var book: std.json.ObjectMap = .empty;
        try book.put(a, "title", .{ .string = title });
        try file.array.append(.{ .object = book });
        const json = try std.json.Stringify.valueAlloc(a, file, .{ .whitespace = .indent_2 });
        // One no read would take back isn't written: the file stays as it was.
        if (json.len >= max_bytes) return error.TooLarge;
        const tmp = try std.fmt.allocPrint(a, "{s}.tmp", .{app.path});
        try dir.writeFile(app.io, .{ .sub_path = tmp, .data = json });
        try std.Io.Dir.rename(dir, tmp, dir, app.path, app.io);
        // The next look sees the new file and reads it back.
        app.next_look_ms = 0;
    }
    // #endregion write

    pub fn update(app: *App, _: *zui.Ui.Frame, msg: Msg) void {
        switch (msg) {
            .add => app.write_error = if (app.add("Untitled")) null else |err| err,
        }
    }

    // #region screen
    fn screen(app: *const App, ui: *Ui) void {
        _ = ui.root().set(.padding, .all(.xl)).set(.gap, .md).mount(.{
            ui.label("Shelf").set(.role, .title),
            ui.label(app.status(ui)).set(.role, .caption),
            ui.list(app.books().len, .selected, row).set(.height, .grow),
            ui.button("Add Book").on(.click, .add),
        });
    }

    fn row(app: *const App, ui: *Ui, i: usize) Ui.Node {
        const b = app.books()[i];
        return ui.label(if (b.author.len > 0) ui.fmt("{s}, {s}", .{ b.title, b.author }) else b.title).node();
    }

    /// What the line under the title says: the read, the last failure.
    fn status(app: *const App, ui: *Ui) []const u8 {
        if (app.write_error) |err| return ui.fmt("Couldn't save: {t}", .{err});
        if (app.read_error) |err| return ui.fmt("Couldn't read {s}: {t}", .{ app.path, err });
        const now = app.reading;
        const n = app.books().len;
        return switch (now.status) {
            .running => if (app.shelf == null) "Reading…" else ui.fmt("{d} {s}", .{ n, if (n == 1) "book" else "books" }),
            else => ui.fmt("{d} {s}", .{ n, if (n == 1) "book" else "books" }),
        };
    }
    // #endregion screen

    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        f.title = "Shelf";
        app.watch(f);
        try zui.builder.render(f, app, screen);
    }
};

const Ui = zui.builder.Ui(App);

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const path = if (args.len > 1) args[1] else "books.json";

    var ui = zui.Ui.init(gpa);
    defer ui.deinit();
    var app: App = .init(&ui, gpa, init.io, path);
    defer app.deinit();

    var window = try zui.Window.openFromEnv(gpa, init.environ_map, "Shelf", null);
    defer window.close();
    try ui.run(init.io, &window, &app, App.build);
}

// #region test
const testing = std.testing;

test "shelf: the file's books shown, read again when another program changes it, an added one written back" {
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    var buf: [256]u8 = undefined;
    const path = try std.fmt.bufPrint(&buf, ".zig-cache/tmp/{s}/books.json", .{tmp.sub_path});
    try tmp.dir.writeFile(testing.io, .{ .sub_path = "books.json", .data =
        \\[{"title": "Middlemarch", "author": "George Eliot"}]
    });

    var ui = zui.Ui.init(testing.allocator);
    defer ui.deinit();
    var sans: zui.fonts.Sans = undefined;
    try sans.init(&ui);
    var app: App = .init(&ui, testing.allocator, testing.io, path);
    defer app.deinit();

    var w: zui.headless.Window = try .open(testing.allocator, 480, 360, 1);
    defer w.close();
    try ui.run(testing.io, &w, &app, App.build);
    const find: zui.testing.Finder = .of(&ui);
    _ = try find.one(.{ .role = .list_item, .label = "Middlemarch, George Eliot" });
    _ = try find.one(.{ .label = "1 book" });

    // Another program writes the file: the next look reads it again.
    try tmp.dir.writeFile(testing.io, .{ .sub_path = "books.json", .data =
        \\[{"title": "Middlemarch", "author": "George Eliot"}, {"title": "Beloved", "author": "Toni Morrison"}]
    });
    var w2: zui.headless.Window = try .open(testing.allocator, 480, 360, 1);
    defer w2.close();
    // Past the next look, with time for its read to land.
    w2.advance(App.look_ms + 100);
    try ui.run(testing.io, &w2, &app, App.build);
    _ = try zui.testing.Finder.of(&ui).one(.{ .role = .list_item, .label = "Beloved, Toni Morrison" });

    // Add Book writes the file; the shelf read back from it shows the book.
    const add = try zui.testing.Finder.of(&ui).one(.{ .role = .button, .label = "Add Book" });
    var w3: zui.headless.Window = try .open(testing.allocator, 480, 360, 1);
    defer w3.close();
    zui.testing.click(&w3, add);
    try ui.run(testing.io, &w3, &app, App.build);
    _ = try zui.testing.Finder.of(&ui).one(.{ .role = .list_item, .label = "Untitled" });
    const written = try tmp.dir.readFileAlloc(testing.io, "books.json", testing.allocator, .limited(max_bytes));
    defer testing.allocator.free(written);
    try testing.expect(std.mem.indexOf(u8, written, "\"Untitled\"") != null);
}

test "shelf: a file that isn't a list of books says so, and the last good shelf stays" {
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    var buf: [256]u8 = undefined;
    const path = try std.fmt.bufPrint(&buf, ".zig-cache/tmp/{s}/books.json", .{tmp.sub_path});
    try tmp.dir.writeFile(testing.io, .{ .sub_path = "books.json", .data = "[{\"title\": \"Beloved\"}]" });

    var ui = zui.Ui.init(testing.allocator);
    defer ui.deinit();
    var sans: zui.fonts.Sans = undefined;
    try sans.init(&ui);
    var app: App = .init(&ui, testing.allocator, testing.io, path);
    defer app.deinit();
    var w: zui.headless.Window = try .open(testing.allocator, 480, 360, 1);
    defer w.close();
    try ui.run(testing.io, &w, &app, App.build);
    _ = try zui.testing.Finder.of(&ui).one(.{ .role = .list_item, .label = "Beloved" });

    try tmp.dir.writeFile(testing.io, .{ .sub_path = "books.json", .data = "{\"not\": \"a list\"}" });
    var w2: zui.headless.Window = try .open(testing.allocator, 480, 360, 1);
    defer w2.close();
    // Past the next look, with time for its read to land.
    w2.advance(App.look_ms + 100);
    try ui.run(testing.io, &w2, &app, App.build);
    const find: zui.testing.Finder = .of(&ui);
    _ = try find.one(.{ .label_contains = "Couldn't read" });
    _ = try find.one(.{ .role = .list_item, .label = "Beloved" });
}
test "shelf: a file missing at the start says so, and is read once it's there" {
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    var buf: [256]u8 = undefined;
    const path = try std.fmt.bufPrint(&buf, ".zig-cache/tmp/{s}/books.json", .{tmp.sub_path});

    var ui = zui.Ui.init(testing.allocator);
    defer ui.deinit();
    var sans: zui.fonts.Sans = undefined;
    try sans.init(&ui);
    var app: App = .init(&ui, testing.allocator, testing.io, path);
    defer app.deinit();
    var w: zui.headless.Window = try .open(testing.allocator, 480, 360, 1);
    defer w.close();
    try ui.run(testing.io, &w, &app, App.build);
    _ = try zui.testing.Finder.of(&ui).one(.{ .label_contains = "FileNotFound" });

    try tmp.dir.writeFile(testing.io, .{ .sub_path = "books.json", .data = "[{\"title\": \"Beloved\"}]" });
    var w2: zui.headless.Window = try .open(testing.allocator, 480, 360, 1);
    defer w2.close();
    w2.advance(App.look_ms + 100);
    try ui.run(testing.io, &w2, &app, App.build);
    _ = try zui.testing.Finder.of(&ui).one(.{ .role = .list_item, .label = "Beloved" });
    _ = try zui.testing.Finder.of(&ui).one(.{ .label = "1 book" });
}

test "shelf: an add keeps the fields the app doesn't read, and two adds before a read both land" {
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    var buf: [256]u8 = undefined;
    const path = try std.fmt.bufPrint(&buf, ".zig-cache/tmp/{s}/books.json", .{tmp.sub_path});
    try tmp.dir.writeFile(testing.io, .{ .sub_path = "books.json", .data = "[{\"title\": \"Beloved\", \"rating\": 5, \"price\": 12.3456789012345678901}]" });

    var ui = zui.Ui.init(testing.allocator);
    defer ui.deinit();
    var sans: zui.fonts.Sans = undefined;
    try sans.init(&ui);
    var app: App = .init(&ui, testing.allocator, testing.io, path);
    defer app.deinit();
    var w: zui.headless.Window = try .open(testing.allocator, 480, 360, 1);
    defer w.close();
    try ui.run(testing.io, &w, &app, App.build);
    // Two adds in turn, without a read between them: the second adds to the first's file.
    try app.add("One");
    try app.add("Two");
    const written = try tmp.dir.readFileAlloc(testing.io, "books.json", testing.allocator, .limited(max_bytes));
    defer testing.allocator.free(written);
    const parsed = try std.json.parseFromSlice(std.json.Value, testing.allocator, written, .{});
    defer parsed.deinit();
    const books = parsed.value.array.items;
    try testing.expectEqual(3, books.len);
    try testing.expectEqual(5, books[0].object.get("rating").?.integer);
    // A decimal past an f64's digits written back as it was.
    try testing.expect(std.mem.indexOf(u8, written, "12.3456789012345678901") != null);
    try testing.expectEqualStrings("One", books[1].object.get("title").?.string);
    try testing.expectEqualStrings("Two", books[2].object.get("title").?.string);
    // A file that isn't a list is left alone.
    try tmp.dir.writeFile(testing.io, .{ .sub_path = "books.json", .data = "{}" });
    try testing.expectError(error.NotAList, app.add("Three"));
    // One that would grow past what a read takes isn't written: the file stays as it was.
    const near = try testing.allocator.alloc(u8, max_bytes - 16);
    defer testing.allocator.free(near);
    @memset(near, 'a');
    const big = try std.fmt.allocPrint(testing.allocator, "[\"{s}\"]", .{near});
    defer testing.allocator.free(big);
    try tmp.dir.writeFile(testing.io, .{ .sub_path = "books.json", .data = big });
    try testing.expectError(error.TooLarge, app.add("Four"));
    const kept = try tmp.dir.readFileAlloc(testing.io, "books.json", testing.allocator, .limited(max_bytes));
    defer testing.allocator.free(kept);
    try testing.expectEqualStrings(big, kept);
}
// #endregion test

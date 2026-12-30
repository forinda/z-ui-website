//! The External data guide's second example: orders from a database
//! through the app's own client library, made reactive. zui ships no
//! database driver; `Driver` here stands in for one (SQLite's C library,
//! a MySQL or Postgres client), shaped as they are: a connection, a
//! prepared statement with bound parameters, rows stepped one at a time
//! whose text belongs to the driver until the next step.
//!
//! The pattern: queries in a `zui.Task`, off the frame thread, each on a
//! connection of its own; their rows copied out of the driver's memory
//! into the result; a cheap check of a version the database keeps (a
//! table a trigger bumps), polled on the frame clock, so the screen reads
//! again only when something changed.

const std = @import("std");
const zui = @import("zui");

// #region driver
/// Stands in for a real client library so this compiles and tests
/// without a database. A real app calls its driver here instead.
pub const Driver = struct {
    pub const Order = struct { id: i64, customer: []const u8, total_cents: i64 };

    /// The "database": its rows and the version a trigger bumps on every
    /// write. Shared by every connection, behind a lock, as a server is.
    pub const Database = struct {
        mutex: std.Io.Mutex = .init,
        orders: std.ArrayList(Order) = .empty,
        version: u64 = 1,
        /// How often each was asked: what a test counts.
        version_asks: usize = 0,
        page_reads: usize = 0,
    };

    pub const Conn = struct {
        db: *Database,
        io: std.Io,

        pub fn open(db: *Database, io: std.Io) !Conn {
            return .{ .db = db, .io = io };
        }
        pub fn close(_: *Conn) void {}

        /// `SELECT value FROM meta WHERE key = 'version'`.
        pub fn version(c: *Conn) !u64 {
            try c.db.mutex.lock(c.io);
            defer c.db.mutex.unlock(c.io);
            c.db.version_asks += 1;
            return c.db.version;
        }

        /// `SELECT id, customer, total_cents FROM orders WHERE id > ?1 ORDER BY id LIMIT ?2`,
        /// its parameters bound, never spliced into the text.
        pub fn ordersAfter(c: *Conn, after: i64, limit: usize) !Rows {
            try c.db.mutex.lock(c.io);
            c.db.page_reads += 1;
            return .{ .c = c, .after = after, .left = limit };
        }
    };

    /// Rows stepped one at a time; a row's text is the driver's until the
    /// next `step` (as sqlite3_column_text's is).
    pub const Rows = struct {
        c: *Conn,
        after: i64,
        left: usize,
        at: usize = 0,

        pub fn step(r: *Rows) ?Order {
            if (r.left == 0) return null;
            while (r.at < r.c.db.orders.items.len) {
                const o = r.c.db.orders.items[r.at];
                r.at += 1;
                if (o.id > r.after) {
                    r.left -= 1;
                    return o;
                }
            }
            return null;
        }
        pub fn finish(r: *Rows) void {
            r.c.db.mutex.unlock(r.c.io);
        }
    };
};
// #endregion driver

// #region page
/// A page of orders, copied out of the driver into an arena of its own.
pub const Page = struct {
    arena: std.heap.ArenaAllocator,
    orders: []const Driver.Order,
    /// The database's version when it was read.
    version: u64,

    pub fn deinit(p: *Page) void {
        p.arena.deinit();
    }
};

/// What a read gave: a page, or null when the version hadn't moved.
/// The task frees one it's left with (`deinit`).
pub const Fresh = struct {
    page: ?Page,

    pub fn deinit(r: *Fresh) void {
        if (r.page) |*p| p.deinit();
    }
};

/// What a read needs, copied into its task.
const Query = struct {
    gpa: std.mem.Allocator,
    io: std.Io,
    db: *Driver.Database,
    /// Keyset paging: the rows after this id, not an OFFSET the database
    /// counts through every time.
    after: i64,
    limit: usize,
    /// The version the screen shows: nothing read again when it's the same.
    seen: u64,
};

/// Off the frame thread: a connection of the task's own, the version
/// checked, and only if it moved the page read and copied.
fn readPage(q: Query, _: *const zui.task.Progress) !Fresh {
    var conn = try Driver.Conn.open(q.db, q.io);
    defer conn.close();
    const version = try conn.version();
    if (version == q.seen) return .{ .page = null }; // unchanged: nothing to show anew
    var arena: std.heap.ArenaAllocator = .init(q.gpa);
    errdefer arena.deinit();
    const a = arena.allocator();
    var out: std.ArrayList(Driver.Order) = .empty;
    var rows = try conn.ordersAfter(q.after, q.limit);
    defer rows.finish();
    while (rows.step()) |o| {
        // The driver's text is gone at the next step: copied.
        try out.append(a, .{ .id = o.id, .customer = try a.dupe(u8, o.customer), .total_cents = o.total_cents });
    }
    return .{ .page = .{ .arena = arena, .orders = out.items, .version = version } };
}
// #endregion page

// #region app
pub const App = struct {
    gpa: std.mem.Allocator,
    io: std.Io,
    db: *Driver.Database,
    page: ?Page = null,
    read: zui.Task(Fresh),
    next_poll_ms: i64 = 0,
    /// The read as this frame saw it, for the screen.
    reading: zui.task.Snapshot = .{},
    selected: usize = 0,

    /// How often the version is asked: one cheap query, not the page.
    const poll_ms = 2000;
    const page_size = 50;

    pub const Msg = enum { refresh };

    pub fn init(ui: *zui.Ui, gpa: std.mem.Allocator, io: std.Io, db: *Driver.Database) App {
        return .{ .gpa = gpa, .io = io, .db = db, .read = .init(ui) };
    }

    pub fn deinit(app: *App) void {
        app.read.deinit();
        if (app.page) |*p| p.deinit();
    }

    fn orders(app: *const App) []const Driver.Order {
        return if (app.page) |p| p.orders else &.{};
    }

    fn watch(app: *App, f: *zui.Ui.Frame) void {
        if (app.read.take()) |result| if (result.page) |fresh| {
            if (app.page) |*old| old.deinit();
            app.page = fresh;
        };
        const running = app.read.state.peek().status == .running;
        if (f.time_ms >= app.next_poll_ms and !running) {
            app.next_poll_ms = f.time_ms + poll_ms;
            app.read.start(f, Query{
                .gpa = app.gpa,
                .io = app.io,
                .db = app.db,
                .after = 0,
                .limit = page_size,
                .seen = if (app.page) |p| p.version else 0,
            }, readPage) catch {};
        }
        // Read in the frame, after any start: a read finishing builds it again.
        app.reading = app.read.get(f);
        // A frame at the next poll; while a read runs its end brings one.
        if (app.reading.status != .running) f.redrawIn(@intCast(@max(0, app.next_poll_ms - f.time_ms)));
    }

    pub fn update(app: *App, _: *zui.Ui.Frame, msg: Msg) void {
        switch (msg) {
            // Asked now, not at the next poll.
            .refresh => app.next_poll_ms = 0,
        }
    }

    fn screen(app: *const App, ui: *Ui) void {
        const now = app.reading;
        _ = ui.root().set(.padding, .all(.xl)).set(.gap, .md).mount(.{
            ui.label("Orders").set(.role, .title),
            ui.label(if (now.status == .failed) ui.fmt("Couldn't read the orders: {t}", .{now.err.?}) else ui.fmt("{d} shown", .{app.orders().len})).set(.role, .caption),
            ui.list(app.orders().len, .selected, row).set(.height, .grow),
            ui.button("Refresh").on(.click, .refresh),
        });
    }

    fn row(app: *const App, ui: *Ui, i: usize) Ui.Node {
        const o = app.orders()[i];
        return ui.label(ui.fmt("#{d} {s}: {d}.{d:0>2}", .{ o.id, o.customer, @divTrunc(o.total_cents, 100), @as(u64, @intCast(@mod(o.total_cents, 100))) })).node();
    }

    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        f.title = "Orders";
        app.watch(f);
        try zui.builder.render(f, app, screen);
    }
};

const Ui = zui.builder.Ui(App);
// #endregion app

const testing = std.testing;

test "orders: a page read off the frame thread, read again only once the database's version moves" {
    var db: Driver.Database = .{};
    defer db.orders.deinit(testing.allocator);
    try db.orders.append(testing.allocator, .{ .id = 1, .customer = "Ada", .total_cents = 1250 });

    var ui = zui.Ui.init(testing.allocator);
    defer ui.deinit();
    var sans: zui.fonts.Sans = undefined;
    try sans.init(&ui);
    var app: App = .init(&ui, testing.allocator, testing.io, &db);
    defer app.deinit();

    var w: zui.headless.Window = try .open(testing.allocator, 480, 360, 1);
    defer w.close();
    try ui.run(testing.io, &w, &app, App.build);
    _ = try zui.testing.Finder.of(&ui).one(.{ .role = .list_item, .label = "#1 Ada: 12.50" });
    const first = app.page.?.version;

    // Another client writes a row; its trigger bumps the version.
    try db.mutex.lock(testing.io);
    try db.orders.append(testing.allocator, .{ .id = 2, .customer = "Grace", .total_cents = 900 });
    db.version += 1;
    db.mutex.unlock(testing.io);
    var w2: zui.headless.Window = try .open(testing.allocator, 480, 360, 1);
    defer w2.close();
    w2.advance(App.poll_ms + 100);
    try ui.run(testing.io, &w2, &app, App.build);
    _ = try zui.testing.Finder.of(&ui).one(.{ .role = .list_item, .label = "#2 Grace: 9.00" });
    try testing.expect(app.page.?.version > first);

    // Nothing written: the next poll asks the version alone and keeps the page.
    const asks = db.version_asks;
    const reads = db.page_reads;
    var w3: zui.headless.Window = try .open(testing.allocator, 480, 360, 1);
    defer w3.close();
    // Each window's clock starts at 0: past the poll the last one set.
    w3.advance(@intCast(app.next_poll_ms + 100));
    try ui.run(testing.io, &w3, &app, App.build);
    try testing.expect(db.version_asks > asks);
    try testing.expectEqual(reads, db.page_reads);
}

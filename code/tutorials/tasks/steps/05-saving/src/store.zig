//! The issues and the file they're kept in: JSON in the app's data
//! directory, written to a new file and renamed over the old, so a
//! crash leaves one or the other; a file that doesn't read is kept
//! aside, not overwritten.

const std = @import("std");
const builtin = @import("builtin");
const zui = @import("zui");

/// The issues' file, in the data directory.
pub const issues_name = "issues.json";

/// A description's limit, in characters: room for notes, steps and
/// links.
pub const max_description = 10_000;

pub const Status = enum { todo, in_progress, done };
pub const status_names = [_][]const u8{ "To do", "In progress", "Done" };
pub const Priority = enum { low, medium, high };
pub const priority_names = [_][]const u8{ "Low", "Medium", "High" };

// ---------------------------------------------------------------------
// The data: issues, and the file they're kept in.

/// One issue, as kept and saved.
pub const Issue = struct {
    number: u32,
    title: []const u8,
    description: []const u8 = "",
    status: Status = .todo,
    priority: Priority = .medium,
    /// The due date as ISO 8601 ("2026-12-18"), empty for none.
    due: []const u8 = "",
    /// When it was made and last changed, in seconds since 1970.
    created: i64,
    updated: i64,
};

/// What the file holds.
const Saved = struct {
    version: u32 = 1,
    next_number: u32 = 1,
    issues: []const Issue = &.{},
};

/// The issues, each one's text owned (allocated with `gpa`).
pub const Store = struct {
    gpa: std.mem.Allocator,
    issues: std.ArrayList(Issue) = .empty,
    next_number: u32 = 1,

    /// The most a file may be: far past any one person's issues.
    const max_bytes = 16 << 20;

    pub fn deinit(s: *Store) void {
        for (s.issues.items) |*it| free(s.gpa, it);
        s.issues.deinit(s.gpa);
    }

    pub fn free(gpa: std.mem.Allocator, it: *Issue) void {
        gpa.free(it.title);
        gpa.free(it.description);
        gpa.free(it.due);
    }

    /// `it` with its text copied into `gpa`.
    pub fn dupe(gpa: std.mem.Allocator, it: Issue) !Issue {
        var out = it;
        out.title = try gpa.dupe(u8, it.title);
        errdefer gpa.free(out.title);
        out.description = try gpa.dupe(u8, it.description);
        errdefer gpa.free(out.description);
        out.due = try gpa.dupe(u8, it.due);
        return out;
    }

    // #region load
    /// The issues in `dir`/`issues_name`: none when there's no file.
    /// A file that doesn't read, or names an issue twice, is
    /// `error.Malformed`.
    pub fn load(gpa: std.mem.Allocator, io: std.Io, dir: []const u8) !Store {
        var s: Store = .{ .gpa = gpa };
        errdefer s.deinit();
        var d = std.Io.Dir.cwd().openDir(io, dir, .{}) catch |e| switch (e) {
            error.FileNotFound => return s,
            else => return e,
        };
        defer d.close(io);
        const bytes = d.readFileAlloc(io, issues_name, gpa, .limited(max_bytes)) catch |e| switch (e) {
            error.FileNotFound => return s,
            error.StreamTooLong => return error.Malformed,
            else => return e,
        };
        defer gpa.free(bytes);
        // Untrusted: std.json checks it against `Saved`, any field
        // missing or of the wrong type an error.
        const parsed = std.json.parseFromSlice(Saved, gpa, bytes, .{ .ignore_unknown_fields = true }) catch |e| switch (e) {
            error.OutOfMemory => return error.OutOfMemory,
            else => return error.Malformed,
        };
        defer parsed.deinit();
        try s.issues.ensureTotalCapacity(gpa, parsed.value.issues.len);
        // Two of one number: a row's issue couldn't be told apart.
        var seen: std.AutoHashMapUnmanaged(u32, void) = .empty;
        defer seen.deinit(gpa);
        for (parsed.value.issues) |it| {
            if ((try seen.getOrPut(gpa, it.number)).found_existing) return error.Malformed;
            s.issues.appendAssumeCapacity(try dupe(gpa, it));
            s.next_number = @max(s.next_number, it.number +| 1);
        }
        s.next_number = @max(s.next_number, parsed.value.next_number);
        return s;
    }
    // #endregion load

    // #region save
    /// Writes the issues to `dir`/`issues_name`: a new file, synced, then
    /// renamed over the old one, so a crash leaves one or the other.
    /// More than `load` reads back is `error.TooLarge`, the file left.
    pub fn save(s: *const Store, io: std.Io, dir: []const u8) !void {
        const json = try std.json.Stringify.valueAlloc(s.gpa, Saved{ .next_number = s.next_number, .issues = s.issues.items }, .{ .whitespace = .indent_2 });
        defer s.gpa.free(json);
        if (json.len > max_bytes) return error.TooLarge;
        var d = try std.Io.Dir.cwd().createDirPathOpen(io, dir, .{ .permissions = zui.paths.private_dir });
        defer d.close(io);
        var file = try d.createFileAtomic(io, issues_name, .{ .replace = true });
        defer file.deinit(io);
        try file.file.writeStreamingAll(io, json);
        try file.file.sync(io);
        try file.replace(io);
        // The rename lasts once the directory is synced too (POSIX: a
        // file's sync doesn't cover its name). Windows can't sync one.
        // ponytail: a data directory made by this save isn't synced in
        // its parent; a crash then may lose the first save.
        if (builtin.os.tag != .windows) {
            // A handle that can be synced (`d`'s may be a path only).
            var sd = d.openDir(io, ".", .{ .iterate = true }) catch return;
            defer sd.close(io);
            (std.Io.File{ .handle = sd.handle, .flags = .{ .nonblocking = false } }).sync(io) catch {};
        }
    }
    // #endregion save

    /// The index of issue `number`.
    pub fn find(s: *const Store, number: u32) ?usize {
        for (s.issues.items, 0..) |it, k| if (it.number == number) return k;
        return null;
    }

    /// Takes issue `number` out, if it's there.
    pub fn remove(s: *Store, number: u32) void {
        var it = s.issues.orderedRemove(s.find(number) orelse return);
        free(s.gpa, &it);
    }

    /// Puts `it` in (its text copied), replacing the issue of its number.
    pub fn put(s: *Store, it: Issue) !void {
        const copy = try dupe(s.gpa, it);
        if (s.find(it.number)) |k| {
            free(s.gpa, &s.issues.items[k]);
            s.issues.items[k] = copy;
        } else {
            var c = copy;
            errdefer free(s.gpa, &c);
            try s.issues.append(s.gpa, c);
        }
    }
};

// #region keep-aside
/// How many files that didn't read are kept, each under a name of its
/// own: `issues.json.broken`, then `.broken-2`...
pub const max_kept_aside = 9;

/// Renames `name` in `dir`, a file that doesn't read, to the first of
/// its `.broken` names not taken (never over an earlier one): that name,
/// in `buf`. Every name taken is `error.PathAlreadyExists`.
pub fn keepAside(io: std.Io, dir: []const u8, name: []const u8, buf: []u8) ![]const u8 {
    var d = try std.Io.Dir.cwd().openDir(io, dir, .{});
    defer d.close(io);
    for (1..max_kept_aside + 1) |k| {
        const to = if (k == 1) try std.fmt.bufPrint(buf, "{s}.broken", .{name}) else try std.fmt.bufPrint(buf, "{s}.broken-{d}", .{ name, k });
        std.Io.Dir.renamePreserve(d, name, d, to, io) catch |e| switch (e) {
            error.PathAlreadyExists => continue,
            else => return e,
        };
        return to;
    }
    return error.PathAlreadyExists;
}
// #endregion keep-aside

const testing = std.testing;

/// A tmp dir's path from where the tests run.
fn tmpPath(buf: []u8, tmp: *const testing.TmpDir, sub: []const u8) ![]const u8 {
    return std.fmt.bufPrint(buf, ".zig-cache/tmp/{s}/{s}", .{ tmp.sub_path, sub });
}

test "an issues file that isn't the shape the app saves is refused" {
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    try tmp.dir.createDirPath(testing.io, "data");
    var buf: [256]u8 = undefined;
    const data = try std.fmt.bufPrint(&buf, ".zig-cache/tmp/{s}/data", .{tmp.sub_path});
    const bad = [_][]const u8{
        "",
        "[]",
        "{\"issues\": [{\"number\": 1}]}",
        "{\"issues\": [{\"number\": -1, \"title\": \"x\", \"created\": 0, \"updated\": 0}]}",
        "{\"issues\": [{\"number\": 1, \"title\": \"x\", \"status\": \"lost\", \"created\": 0, \"updated\": 0}]}",
        // Two issues of one number: neither row could be told apart.
        "{\"issues\": [{\"number\": 1, \"title\": \"x\", \"created\": 0, \"updated\": 0}, {\"number\": 1, \"title\": \"y\", \"created\": 0, \"updated\": 0}]}",
    };
    for (bad) |bytes| {
        try tmp.dir.writeFile(testing.io, .{ .sub_path = "data/" ++ issues_name, .data = bytes });
        try testing.expectError(error.Malformed, Store.load(testing.allocator, testing.io, data));
    }
}

test "issues too big to read back aren't saved over the file" {
    const gpa = testing.allocator;
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    var buf: [256]u8 = undefined;
    const data = try tmpPath(&buf, &tmp, "data");
    try tmp.dir.createDirPath(testing.io, "data");
    try tmp.dir.writeFile(testing.io, .{ .sub_path = "data/" ++ issues_name, .data = "{\"issues\": []}" });
    const long: [max_description]u8 = @splat('a');
    var s: Store = .{ .gpa = gpa };
    defer s.issues.deinit(gpa); // the text is borrowed
    for (0..Store.max_bytes / max_description + 1) |k|
        try s.issues.append(gpa, .{ .number = @intCast(k + 1), .title = "t", .description = &long, .created = 0, .updated = 0 });
    try testing.expectError(error.TooLarge, s.save(testing.io, data));
    const kept = try tmp.dir.readFileAlloc(testing.io, "data/" ++ issues_name, gpa, .limited(100));
    defer gpa.free(kept);
    try testing.expectEqualStrings("{\"issues\": []}", kept);
}

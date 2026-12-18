//! The issues and the file they're kept in: JSON in the app's data
//! directory, written to a new file and renamed over the old, so a
//! crash leaves one or the other; a file that doesn't read is kept
//! aside, not overwritten.

const std = @import("std");
const zui = @import("zui");

/// The issues' file, in the data directory.
pub const issues_name = "issues.json";

pub const Status = enum { todo, in_progress, done };
pub const status_names = [_][]const u8{ "To do", "In progress", "Done" };
pub const Priority = enum { low, medium, high };
pub const priority_names = [_][]const u8{ "Low", "Medium", "High" };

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
    fn dupe(gpa: std.mem.Allocator, it: Issue) !Issue {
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
    /// A file that doesn't read is `error.Malformed`.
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
        for (parsed.value.issues) |it| {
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
    pub fn save(s: *const Store, io: std.Io, dir: []const u8) !void {
        const json = try std.json.Stringify.valueAlloc(s.gpa, Saved{ .next_number = s.next_number, .issues = s.issues.items }, .{ .whitespace = .indent_2 });
        defer s.gpa.free(json);
        var d = try std.Io.Dir.cwd().createDirPathOpen(io, dir, .{ .permissions = zui.paths.private_dir });
        defer d.close(io);
        var file = try d.createFileAtomic(io, issues_name, .{ .replace = true });
        defer file.deinit(io);
        try file.file.writeStreamingAll(io, json);
        try file.file.sync(io);
        try file.replace(io);
    }
    // #endregion save

    /// The index of issue `number`.
    pub fn find(s: *const Store, number: u32) ?usize {
        for (s.issues.items, 0..) |it, k| if (it.number == number) return k;
        return null;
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
/// Renames a file that doesn't read to `issues.json.broken`.
pub fn keepAside(io: std.Io, dir: []const u8) !void {
    var d = try std.Io.Dir.cwd().openDir(io, dir, .{});
    defer d.close(io);
    try std.Io.Dir.rename(d, issues_name, d, issues_name ++ ".broken", io);
}
// #endregion keep-aside

const testing = std.testing;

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
    };
    for (bad) |bytes| {
        try tmp.dir.writeFile(testing.io, .{ .sub_path = "data/" ++ issues_name, .data = bytes });
        try testing.expectError(error.Malformed, Store.load(testing.allocator, testing.io, data));
    }
}

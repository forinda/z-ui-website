//! The issues, kept in memory while the app runs.

const std = @import("std");

/// A description's limit, in characters: room for notes, steps and
/// links.
pub const max_description = 10_000;

pub const Status = enum { todo, in_progress, done };
pub const status_names = [_][]const u8{ "To do", "In progress", "Done" };
pub const Priority = enum { low, medium, high };
pub const priority_names = [_][]const u8{ "Low", "Medium", "High" };

// ---------------------------------------------------------------------
// The data: issues, and the file they're kept in.

/// One issue.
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

/// The issues, each one's text owned (allocated with `gpa`).
pub const Store = struct {
    gpa: std.mem.Allocator,
    issues: std.ArrayList(Issue) = .empty,
    next_number: u32 = 1,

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

const testing = std.testing;

test "put copies an issue's text and replaces the issue of its number" {
    var s: Store = .{ .gpa = testing.allocator };
    defer s.deinit();
    var title = "First".*;
    try s.put(.{ .number = 1, .title = &title, .created = 0, .updated = 0 });
    title[0] = 'X'; // the store kept its own copy
    try s.put(.{ .number = 2, .title = "Second", .created = 0, .updated = 0 });
    try s.put(.{ .number = 1, .title = "First, edited", .created = 0, .updated = 1 });
    try testing.expectEqual(2, s.issues.items.len);
    try testing.expectEqualStrings("First, edited", s.issues.items[s.find(1).?].title);
    try testing.expect(s.find(3) == null);
}

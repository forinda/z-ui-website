// SPDX-License-Identifier: MIT

//! Tasks, an issue tracker for one person, on zui: step 4 of the Tasks
//! tutorial (https://zui.forinda.org/tutorials/tasks/04-dates).
//!
//! - A sidebar (the mark, the pages) beside the issues as cards
//!   (`widgets.beginList`): status pills, priority, when each is due
//!   and was updated ("2 hours ago": `widgets.timeLabel`), newest first.
//! - An issue's form in a drawer sliding in beside them: title, a long
//!   description, status, priority and a due date typed as words ("next
//!   fri") or picked (`widgets.dateField`); rules per field and a check
//!   across fields (the due date can't come before the issue was made:
//!   `zui.time`).
//!
//! `zig build run` runs it (Linux, Wayland); `zig build test` tests it.

const std = @import("std");
const zui = @import("zui");
const time = zui.time;

/// zui logs every Wayland message at `debug`; keep the terminal quiet.
pub const std_options: std.Options = .{ .log_level = .info };

/// The app's id: its directories' name and the desktop's name for it.
const app_id = "org.zui.Tasks";

const db = @import("store.zig");
const Issue = db.Issue;
const Store = db.Store;
const Status = db.Status;
const Priority = db.Priority;
const status_names = db.status_names;
const priority_names = db.priority_names;
const max_description = db.max_description;

const Text = std.ArrayList(u8);

// ---------------------------------------------------------------------
// The form: an issue being edited.

/// An issue as its form edits it.
pub const Draft = struct {
    title: Text = .empty,
    description: Text = .empty,
    status: Status = .todo,
    priority: Priority = .medium,
    /// ISO 8601, empty for none: what the date field reads and writes.
    due: Text = .empty,
    /// The day it was made (days since 1970), for the check below.
    created_day: i32 = 0,
};
const D = zui.Form(Draft);

/// The rules count characters; the fields hold bytes: room for each
/// character's UTF-8, so text past a limit is refused, not cut.
// ponytail: a character (a grapheme) of more than 4 bytes counts as more.
const max_utf8 = 4;

const draft_rules = [_]D.PathRules{
    D.rule("title", &.{ .required, .minLen(3), .maxLen(120) }),
    D.rule("description", &.{.maxLen(max_description)}),
    D.rule("due", &.{.date(null, null)}),
};

// #region check
/// A check across fields: the due date can't come before the issue was
/// made.
fn dueAfterCreated(v: *const Draft, issues: *D.Issues) void {
    const due = time.iso.parseDate(v.due.items) catch return; // the rule speaks
    if (due.epochDays() < v.created_day) issues.fail("due", .{}, "Can't be before the issue was made.");
}
// #endregion check

// ---------------------------------------------------------------------
// The app.

/// The sidebar's pages: Issues, for now.
const nav_names = [_][]const u8{"Issues"};
const nav_icons = [_]zui.icons.Icon{zui.icons.lucide.list_todo};

const Rect = zui.DrawList.Rect;

/// A control's height: 36 logical pixels, as web forms have them, over
/// zui's denser default (the text's line and a little).
// ponytail: widgets that size themselves (the date field) keep zui's;
// a theme token for it is #841.
fn controlH(f: *const zui.Ui.Frame) f32 {
    return @max(zui.widgets.controlHeight(f), @round(36 * f.scale));
}

/// A status's color: the dot in its pill (a mark, not text).
fn statusColor(f: *const zui.Ui.Frame, st: Status) zui.Color {
    const c = f.theme.colors;
    return switch (st) {
        .todo => c.text_muted,
        .in_progress => c.accent,
        // GNOME's green.
        .done => if (f.theme.scheme == .dark) .hex(0x57e389) else .hex(0x26a269),
    };
}

/// A pill: a dot of `color` and `text`, on the background tinted by it.
fn pill(f: *zui.Ui.Frame, rect: Rect, color: zui.Color, text: []const u8) !void {
    const s = f.scale;
    // Tinted over the surface, not over what's behind (a selected
    // row's fill): the text reads the same on any row.
    try f.add(.{ .rect = .{ .rect = rect, .color = f.theme.colors.surface, .radius = .all(rect.h / 2) } });
    try f.add(.{ .rect = .{ .rect = rect, .color = color.fade(0.16), .radius = .all(rect.h / 2) } });
    const d = @round(8 * s);
    const pad = @round(10 * s);
    try f.add(.{ .rect = .{ .rect = .{ .x = rect.x + pad, .y = @round(rect.y + (rect.h - d) / 2), .w = d, .h = d }, .color = color, .radius = .all(d / 2) } });
    const x = rect.x + pad + d + @round(6 * s);
    try zui.widgets.label(f, .{ .x = x, .y = rect.y, .w = @max(0, rect.x + rect.w - x - pad), .h = rect.h }, text, .{ .role = .caption, .color = f.theme.colors.text });
}

/// The app's mark: a checklist on an accent tile `size` logical pixels
/// a side.
fn logo(f: *zui.Ui.Frame, rect: Rect) !void {
    const c = f.theme.colors;
    try f.add(.{ .rect = .{ .rect = rect, .color = c.accent, .radius = .all(@round(rect.w * 0.24)) } });
    const inset = @round(rect.w * 0.22);
    try zui.widgets.icon(f, .{ .x = rect.x + inset, .y = rect.y + inset, .w = rect.w - 2 * inset, .h = rect.h - 2 * inset }, zui.icons.lucide.list_checks, .{ .color = c.on_accent, .size = rect.w - 2 * inset });
}

/// A card: a soft shadow, the surface, a hairline edge.
fn card(f: *zui.Ui.Frame, rect: Rect) !void {
    const c = f.theme.colors;
    const r = f.theme.radii.lg * f.scale;
    try f.add(.{ .shadow = .{ .rect = .{ .x = rect.x, .y = rect.y + @round(4 * f.scale), .w = rect.w, .h = rect.h }, .color = zui.Color.hexa(0x00000030), .blur = @round(16 * f.scale), .radius = .all(r) } });
    try f.add(.{ .rect = .{ .rect = rect, .color = c.surface, .radius = .all(r) } });
    try f.add(.{ .border = .{ .rect = rect, .color = c.border.fade(0.6), .width = @max(1, @round(f.scale)), .radius = .all(r) } });
}

/// The app's state; `build` draws a frame from it.
pub const App = struct {
    gpa: std.mem.Allocator,
    store: Store,
    draft: D,
    /// The issue being edited: none, a new one, or one by its number.
    editing: union(enum) { none, new, issue: u32 } = .none,

    /// The issue selected in the list, by number (0: none).
    selected: u32 = 0,
    /// The sidebar's selected page.
    nav: usize = 0,

    /// A new issue's title takes the focus in its first frame.
    focus_title: bool = false,

    toasts: zui.widgets.Toasts = .{},
    /// The issue last deleted, for Undo, and its toast.
    deleted: ?Issue = null,
    undo_toast: u32 = 0,

    pub fn init(gpa: std.mem.Allocator) !App {
        const draft: D = try .init(gpa, .{}, .{ .rules = &draft_rules, .checks = &.{dueAfterCreated} });

        return .{
            .gpa = gpa,
            .store = .{ .gpa = gpa },
            .draft = draft,
        };
    }

    pub fn deinit(app: *App) void {
        if (app.deleted) |*it| Store.free(app.gpa, it);
        app.draft.deinit();
        app.store.deinit();
    }

    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        f.title = "Tasks";
        // Roomier than zui's dense default, as web apps are: every
        // spacing token half again.
        try f.pushStyle(.{ .padding = 12 });
        defer f.popTheme();
        // zui draws only what's built: the window's background first.
        try f.add(.{ .rect = .{ .rect = .{ .x = 0, .y = 0, .w = f.width, .h = f.height }, .color = f.theme.colors.background } });

        const actions = [_]zui.Action{
            .{ .name = "new", .label = "New Issue", .shortcut = .ctrl(.n) },
            .{ .name = "save", .label = "Save Issue", .shortcut = .ctrl(.s), .enabled = app.editing != .none },
        };
        var save_now = false;
        var new_now = false;
        for (try zui.action.dispatch(f, &actions)) |i| switch (i) {
            0 => new_now = true,
            1 => save_now = true,
            else => {},
        };
        // Saved first: a new draft replaces this one only once it is.
        if (new_now and !save_now) try app.startNew(f);

        const w = zui.widgets;
        const L = zui.layout;
        const s = f.scale;
        const pad = @round(f.theme.spacing.xl * s);
        const gap = @round(f.theme.spacing.sm * s);
        const h = controlH(f);

        var open: usize = 0;
        for (app.store.issues.items) |it| open += @intFromBool(it.status != .done);
        const counts = try std.fmt.allocPrint(f.arena, "{d} open · {d} done", .{ open, app.store.issues.items.len - open });

        // The issue's form slides in from the right while one is edited.
        const drawer_t: f32 = if (app.editing == .none) 0 else try f.animateFrom(f.id(@src(), 0), 0, 1, zui.animate.transition);

        // A sidebar; beside it a header, and the issues with the form's
        // drawer.
        var l: L.Layout = .init(f.arena);
        const window = try l.node(.none, .{ .width = .grow, .height = .grow });
        const side = try l.node(window, .{ .width = .fixed(@round(232 * s)), .height = .grow });
        const page = try l.node(window, .{ .dir = .column, .width = .grow, .height = .grow, .padding = .all(pad), .gap = @round(f.theme.spacing.lg * s) });
        const header = try l.node(page, .{ .width = .grow, .gap = gap, .cross_align = .center });
        const heading = try l.node(header, .{ .dir = .column, .width = .grow });
        const title = try l.node(heading, .{ .content = try w.labelContent(f, "Issues", .{ .role = .title }) });
        const sub = try l.node(heading, .{ .content = try w.labelContent(f, counts, .{ .role = .caption }) });
        const new = try l.node(header, .{ .width = .fixed(@round(120 * s)), .height = .fixed(h) });
        const body = try l.node(page, .{ .width = .grow, .height = .{ .kind = .grow, .min = 0 }, .gap = if (drawer_t > 0) pad else 0 });
        const list = try l.node(body, .{ .width = .grow, .height = .grow });
        const drawer = if (drawer_t > 0) try l.node(body, .{ .width = .fixed(@round(drawer_w * s * drawer_t)), .height = .grow }) else null;
        l.solve(f.content);

        try app.sidebar(f, l.rect(side), open);
        try w.label(f, l.rect(title), "Issues", .{ .role = .title });
        try w.label(f, l.rect(sub), counts, .{ .role = .caption });
        if (try w.button(f, @src(), l.rect(new), "New Issue", .{ .kind = .primary })) try app.startNew(f);

        try app.issueList(f, l.rect(list));
        if (drawer) |d| {
            // Laid out at its full width from its left edge, cut to what
            // has slid in.
            const r = l.rect(d);
            try f.add(.{ .push_clip = .{ .x = r.x, .y = r.y - pad, .w = r.w + pad, .h = r.h + 2 * pad } });
            try app.issueForm(f, .{ .x = r.x, .y = r.y, .w = @round(drawer_w * s), .h = r.h }, save_now);
            try f.add(.pop_clip);
        }
        if (new_now and save_now and app.editing == .none) try app.startNew(f);

        if (try w.toasts(f, @src(), &app.toasts)) |id| if (id == app.undo_toast) try app.undoDelete();
    }

    /// The form's drawer, in logical pixels.
    const drawer_w = 420;

    /// The sidebar: the app's mark and its pages.
    fn sidebar(app: *App, f: *zui.Ui.Frame, rect: Rect, open: usize) !void {
        const w = zui.widgets;
        const L = zui.layout;
        const c = f.theme.colors;
        const s = f.scale;
        const pad = @round(f.theme.spacing.lg * s);
        try f.add(.{ .rect = .{ .rect = rect, .color = c.surface } });
        try f.add(.{ .rect = .{ .rect = .{ .x = rect.x + rect.w - @max(1, @round(s)), .y = rect.y, .w = @max(1, @round(s)), .h = rect.h }, .color = c.border.fade(0.5) } });

        var l: L.Layout = .init(f.arena);
        const col = try l.node(.none, .{ .dir = .column, .width = .grow, .height = .grow, .padding = .all(pad), .gap = pad });
        const brand = try l.node(col, .{ .width = .grow, .gap = @round(f.theme.spacing.md * s), .cross_align = .center });
        const mark = try l.node(brand, .{ .width = .fixed(@round(32 * s)), .height = .fixed(@round(32 * s)) });
        const app_name = try l.node(brand, .{ .content = try w.labelContent(f, "Tasks", .{ .role = .heading }) });
        const nav = try l.node(col, .{ .width = .grow, .height = .fixed(@round(nav_names.len * 40 * s)) });
        l.solve(rect);

        try logo(f, l.rect(mark));
        try w.label(f, l.rect(app_name), "Tasks", .{ .role = .heading });

        // The pages; the selection stays on Issues.
        var list = try w.beginList(f, @src(), l.rect(nav), nav_names.len, &app.nav, .{ .label = "Pages", .row_h = 40 });
        while (try list.next()) |row| {
            const r = row.inner();
            const ip = @round(10 * s);
            const isz = @round(18 * s);
            const ic: Rect = .{ .x = r.x + ip, .y = @round(r.y + (r.h - isz) / 2), .w = isz, .h = isz };
            try w.icon(f, ic, nav_icons[row.index], .{ .size = isz });
            const tx = ic.x + isz + ip;
            try w.label(f, .{ .x = tx, .y = r.y, .w = r.x + r.w - tx - ip, .h = r.h }, nav_names[row.index], .{});
            if (row.index == 0) try w.label(f, .{ .x = tx, .y = r.y, .w = r.x + r.w - tx - ip, .h = r.h }, try std.fmt.allocPrint(f.arena, "{d}", .{open}), .{ .role = .caption, .@"align" = .end });
        }
        _ = try list.end();
    }

    // -- The issues. ----------------------------------------------------

    /// The issues newest first: indexes into the store.
    fn newestFirst(app: *const App, arena: std.mem.Allocator) ![]usize {
        const out = try arena.alloc(usize, app.store.issues.items.len);
        for (out, 0..) |*k, i| k.* = i;
        const By = struct {
            fn newer(issues: []const Issue, a: usize, b: usize) bool {
                return issues[a].number > issues[b].number;
            }
        };
        std.sort.pdq(usize, out, app.store.issues.items, By.newer);
        return out;
    }

    /// The issues as cards: key and title, the description's first line,
    /// status, priority, when it's due and when it last changed.
    fn issueList(app: *App, f: *zui.Ui.Frame, rect: Rect) !void {
        const w = zui.widgets;
        const c = f.theme.colors;
        const s = f.scale;
        const rows = try app.newestFirst(f.arena);
        if (rows.len == 0) return app.empty(f, rect);
        // The selected issue's row; none when it isn't shown.
        const shown = for (rows, 0..) |k, i| {
            if (app.store.issues.items[k].number == app.selected) break i;
        } else null;
        var index = shown orelse 0;
        const today = f.today();
        const pad = @round(f.theme.spacing.lg * s);
        const line = @round(f.theme.text.body * s * 1.5);
        var list = try w.beginList(f, @src(), rect, rows.len, &index, .{ .label = "Issues", .row_h = 76, .none_selected = shown == null });
        while (try list.next()) |row| {
            const it = app.store.issues.items[rows[row.index]];
            const r = row.inner();
            // Quiet text, but full strength on the selected row's fill.
            const muted = if (row.selected) c.text else c.text_muted;
            // A hairline between cards.
            try f.add(.{ .rect = .{ .rect = .{ .x = r.x + pad, .y = r.y + r.h - @max(1, @round(s)), .w = @max(0, r.w - 2 * pad), .h = @max(1, @round(s)) }, .color = c.border.fade(0.4) } });
            const top = @round(r.y + (r.h - 2 * line) / 2);
            // Right: status and priority, then due and updated.
            const right_w = @round(250 * s);
            const rx = r.x + r.w - pad - right_w;
            const pill_w = @round(118 * s);
            try pill(f, .{ .x = rx, .y = top + @round(2 * s), .w = pill_w, .h = line - @round(4 * s) }, statusColor(f, it.status), status_names[@backingInt(it.status)]);
            const pr: Rect = .{ .x = rx + pill_w + @round(12 * s), .y = top, .w = right_w - pill_w - @round(12 * s), .h = line };
            const isz = @round(16 * s);
            try w.icon(f, .{ .x = pr.x, .y = @round(pr.y + (line - isz) / 2), .w = isz, .h = isz }, switch (it.priority) {
                .high => zui.icons.lucide.chevrons_up,
                .medium => zui.icons.lucide.equal,
                .low => zui.icons.lucide.chevron_down,
            }, .{ .size = isz, .color = if (it.priority == .high) c.invalid else c.text_muted });
            try w.label(f, .{ .x = pr.x + isz + @round(6 * s), .y = pr.y, .w = @max(0, pr.w - isz - @round(6 * s)), .h = line }, priority_names[@backingInt(it.priority)], .{ .role = .caption, .color = c.text });
            const second: Rect = .{ .x = rx, .y = top + line, .w = pill_w, .h = line };
            // #region cells
            if (time.iso.parseDate(it.due)) |due| {
                // Overdue, unless done: in the error color.
                const late = it.status != .done and due.epochDays() < today.epochDays();
                var buf: [64]u8 = undefined;
                var out: std.Io.Writer = .fixed(&buf);
                try out.writeAll("Due ");
                try time.format(&out, due, .{ .date = .medium });
                try w.label(f, second, try f.arena.dupe(u8, out.buffered()), .{ .role = .caption, .color = if (late and !row.selected) c.invalid else muted });
                // Turning late at midnight: a frame then.
                if (it.status != .done and !late) f.redrawAt(f.nextLocalMidnight());
            } else |_| {}
            try w.timeLabel(f, @src(), .{ .x = pr.x, .y = second.y, .w = pr.w, .h = line }, time.Instant.fromEpochSeconds(it.updated) catch .{ .ns = 0 }, .{ .key = it.number, .size = f.theme.text.small, .color = muted });
            // #endregion cells

            // Left: key and title, the description's first line.
            const lx = r.x + pad;
            const lw = @max(0, rx - lx - pad);
            const key_w = @round(64 * s);
            try w.label(f, .{ .x = lx, .y = top, .w = key_w, .h = line }, try std.fmt.allocPrint(f.arena, "#{d}", .{it.number}), .{ .role = .caption, .color = muted });
            try w.label(f, .{ .x = lx + key_w, .y = top, .w = @max(0, lw - key_w), .h = line }, it.title, .{ .weight = .semibold });
            const first = std.mem.sliceTo(it.description, '\n');
            if (first.len > 0) try w.label(f, .{ .x = lx + key_w, .y = top + line, .w = @max(0, lw - key_w), .h = line }, first, .{ .role = .caption, .color = muted });
        }
        const res = try list.end();
        if (shown != null or index != 0) app.selected = app.store.issues.items[rows[@min(index, rows.len - 1)]].number;
        if (res.pressed orelse res.activated) |k| if (k < rows.len) try app.openIssue(f, app.store.issues.items[rows[k]].number);
    }

    /// No issues yet.
    fn empty(app: *App, f: *zui.Ui.Frame, rect: Rect) !void {
        const w = zui.widgets;
        const L = zui.layout;
        const s = f.scale;
        const head = "No issues yet";
        const text = "Track what needs doing: New Issue (Ctrl+N) makes one.";
        var l: L.Layout = .init(f.arena);
        const col = try l.node(.none, .{ .dir = .column, .width = .grow, .height = .grow, .main_align = .center, .cross_align = .center, .gap = @round(f.theme.spacing.md * s) });
        const ic = try l.node(col, .{ .width = .fixed(@round(48 * s)), .height = .fixed(@round(48 * s)) });
        const a = try l.node(col, .{ .content = try w.labelContent(f, head, .{ .role = .heading }) });
        const b = try l.node(col, .{ .content = try w.labelContent(f, text, .{}) });
        const btn = try l.node(col, .{ .width = .fixed(@round(140 * s)), .height = .fixed(controlH(f)) });
        l.solve(rect);
        try w.icon(f, l.rect(ic), zui.icons.lucide.inbox, .{ .size = @round(48 * s), .color = f.theme.colors.text_muted });
        try w.label(f, l.rect(a), head, .{ .role = .heading, .@"align" = .center });
        try w.label(f, l.rect(b), text, .{ .color = f.theme.colors.text_muted, .@"align" = .center });
        if (try w.button(f, @src(), l.rect(btn), "New Issue", .{ .key = 1 })) try app.startNew(f);
    }

    // -- An issue's form. -----------------------------------------------

    fn startNew(app: *App, f: *zui.Ui.Frame) !void {
        try app.draft.reset(.{ .created_day = f.today().epochDays() });
        app.editing = .new;
        app.focus_title = true;
    }

    fn openIssue(app: *App, f: *zui.Ui.Frame, number: u32) !void {
        const k = app.store.find(number) orelse return;
        const it = app.store.issues.items[k];
        app.selected = number;
        // Built in the frame's arena: `reset` keeps a copy of its own.
        var v: Draft = .{ .status = it.status, .priority = it.priority, .created_day = dayOf(f, it.created) };
        try v.title.appendSlice(f.arena, it.title);
        try v.description.appendSlice(f.arena, it.description);
        try v.due.appendSlice(f.arena, it.due);
        try app.draft.reset(v);
        app.editing = .{ .issue = number };
    }

    /// The issue's form on a card: a header with its actions, then its
    /// details and planning, scrolling when the drawer is too short.
    fn issueForm(app: *App, f: *zui.Ui.Frame, rect: Rect, save_now: bool) !void {
        const w = zui.widgets;
        const L = zui.layout;
        const form = &app.draft;
        const c = f.theme.colors;
        const s = f.scale;
        const h = controlH(f);
        const gap = @round(f.theme.spacing.md * s);
        const pad = @round(f.theme.spacing.xl * s);
        const heading = switch (app.editing) {
            .issue => |n| try std.fmt.allocPrint(f.arena, "Edit #{d}", .{n}),
            else => "New Issue",
        };
        // Ctrl+S from a field: as Save's click would, it leaves the
        // field, so a date typed is taken (or refused) before saving.
        if (save_now) f.focus(.none);

        // The header: its title, then the actions, at the top, where a
        // toast in the window's corner never covers them.
        var hl: L.Layout = .init(f.arena);
        const head = try hl.node(.none, .{ .width = .grow, .cross_align = .center, .gap = gap });
        const head_label = try hl.node(head, .{ .width = .grow, .content = try w.labelContent(f, heading, .{ .role = .heading }) });
        const delete = if (app.editing == .issue) try hl.node(head, .{ .width = .fixed(@round(80 * s)), .height = .fixed(h) }) else null;
        const save = try hl.node(head, .{ .width = .fixed(@round(80 * s)), .height = .fixed(h) });
        const close = try hl.node(head, .{ .width = .fixed(h), .height = .fixed(h) });
        hl.solve(.{ .x = rect.x + pad, .y = rect.y + pad, .w = rect.w - 2 * pad, .h = h });

        // The fields, laid out from the top of a view under the header.
        const ctl = try w.fixedContent(f, 0, h);
        // Five lines, scrolling past them.
        const desc_content = try D.fieldContent(f, "Description", try w.fixedContent(f, 0, @round(f.theme.text.body * s * 1.5 * 5) + h / 2), .{});
        var l: L.Layout = .init(f.arena);
        const col = try l.node(.none, .{ .dir = .column, .width = .grow, .padding = .{ .left = pad, .right = pad, .bottom = pad }, .gap = gap });
        const details = try l.node(col, .{ .content = try w.labelContent(f, "Details", .{ .role = .caption, .weight = .semibold }) });
        const title = try l.node(col, .{ .width = .grow, .content = try D.fieldContent(f, "Title", ctl, .{}) });
        const desc = try l.node(col, .{ .width = .grow, .content = desc_content });
        const planning = try l.node(col, .{ .content = try w.labelContent(f, "Planning", .{ .role = .caption, .weight = .semibold }) });
        const pair = try l.node(col, .{ .width = .grow, .gap = gap });
        const status = try l.node(pair, .{ .width = .grow, .content = try D.fieldContent(f, "Status", ctl, .{}) });
        const priority = try l.node(pair, .{ .width = .grow, .content = try D.fieldContent(f, "Priority", ctl, .{}) });
        const due = try l.node(col, .{ .width = .grow, .content = try D.fieldContent(f, "Due", try w.dateFieldContent(f, .{}), .{ .hint = w.date_field_hint }) });
        l.solve(.{ .x = rect.x, .y = 0, .w = rect.w, .h = 0 });
        const content_h = l.rect(col).h;
        const top = rect.y + pad + h + gap;
        const view: Rect = .{ .x = rect.x, .y = top, .w = rect.w, .h = @max(0, @min(content_h, rect.y + rect.h - top)) };
        // As tall as it is, from the top: the window's bottom corner,
        // where toasts show, stays clear while it fits.
        const box: Rect = .{ .x = rect.x, .y = rect.y, .w = rect.w, .h = view.y + view.h - rect.y };
        try card(f, box);
        try f.beginNode(.{ .role = .group, .label = heading, .bounds = box });
        defer f.endNode();

        try w.label(f, hl.rect(head_label), heading, .{ .role = .heading });
        // Delete: a destructive action, an outline in the error color.
        if (delete) |d| if (try w.button(f, @src(), hl.rect(d), "Delete", .{ .kind = .primary, .variant = .outline, .style = .{ .colors = .{ .accent = c.invalid } } })) {
            try app.deleteIssue();
            return;
        };
        const save_pressed = try w.button(f, @src(), hl.rect(save), "Save", .{ .kind = .primary });
        if (try w.iconButton(f, @src(), hl.rect(close), zui.icons.lucide.x, "Close", .{ .variant = .flat })) {
            app.editing = .none;
            return;
        }

        const sid = f.id(@src(), 0);
        const sc = try f.state(zui.Scroll, sid);
        const bar = @round(8 * s);
        const bounds: zui.Scroll.Bounds = .{ .hit = view, .view = view, .content_w = view.w, .content_h = content_h, .step = 3 * h, .bar = bar };
        try sc.update(f, sid, bounds);
        const dy: f32 = view.y - @as(f32, @floatCast(sc.y));
        const at = struct {
            fn at(lay: *const L.Layout, n: L.Node, by: f32) Rect {
                const r = lay.rect(n);
                return .{ .x = r.x, .y = r.y + by, .w = r.w, .h = r.h };
            }
        }.at;
        const regions = if (f.input) |inp| inp.next.items.len else 0;
        try sc.begin(f, view);
        try w.label(f, at(&l, details, dy), "Details", .{ .role = .caption, .weight = .semibold });
        {
            const fld = try form.field(f, "title", .{}, at(&l, title, dy), "Title", .{});
            const typed = try w.textInput(f, @src(), fld.control, form.gpa, fld.value, .{ .max_len = 120 * max_utf8, .placeholder = "What needs doing?" });
            try form.endField(f, fld);
            if (app.focus_title) {
                f.focus(typed.id);
                app.focus_title = false;
            }
        }
        {
            const fld = try form.field(f, "description", .{}, at(&l, desc, dy), "Description", .{});
            _ = try w.textArea(f, @src(), fld.control, form.gpa, fld.value, .{ .label = "Description", .max_len = max_description * max_utf8, .placeholder = "Steps, links, what done looks like…" });
            try form.endField(f, fld);
        }
        // A line between the issue and its planning.
        const pl = at(&l, planning, dy);
        try f.add(.{ .rect = .{ .rect = .{ .x = pl.x, .y = pl.y - @round(gap / 2), .w = rect.w - 2 * pad, .h = @max(1, @round(s)) }, .color = c.border.fade(0.5) } });
        try w.label(f, pl, "Planning", .{ .role = .caption, .weight = .semibold });
        {
            const fld = try form.field(f, "status", .{}, at(&l, status, dy), "Status", .{});
            var k: usize = @backingInt(fld.value.*);
            if (try w.dropdown(f, @src(), fld.control, &status_names, &k, .{ .label = "Status" })) fld.value.* = @fromBackingInt(@intCast(k));
            try form.endField(f, fld);
        }
        {
            const fld = try form.field(f, "priority", .{}, at(&l, priority, dy), "Priority", .{});
            var k: usize = @backingInt(fld.value.*);
            if (try w.dropdown(f, @src(), fld.control, &priority_names, &k, .{ .label = "Priority" })) fld.value.* = @fromBackingInt(@intCast(k));
            try form.endField(f, fld);
        }
        {
            // #region date-field
            // The date field reads typed words and the calendar; the
            // form keeps the date as ISO 8601 text.
            var fld = try form.field(f, "due", .{}, at(&l, due, dy), "Due", .{ .hint = w.date_field_hint });
            var date: ?time.PlainDate = time.iso.parseDate(fld.value.items) catch null;
            if ((try w.dateField(f, @src(), fld.control, &date, .{ .label = "Due", .field = &fld.field })).changed) {
                fld.value.clearRetainingCapacity();
                if (date) |d| try fld.value.print(form.gpa, "{f}", .{d});
            }
            try form.endField(f, fld);
            // #endregion date-field
        }
        try sc.end(f);
        // What's scrolled out takes no pointer (input isn't clipped with
        // drawing); a field the focus comes to is scrolled into view.
        if (f.input) |inp| for (inp.next.items[@min(regions, inp.next.items.len)..]) |*r| {
            if (r.id == inp.focused) {
                const up: f64 = r.rect.y - view.y;
                const below: f64 = r.rect.y + r.rect.h - (view.y + view.h);
                const y = if (up < 0) sc.y + up else if (below > 0) sc.y + @min(below, up) else sc.y;
                if (y != sc.y) {
                    sc.y = std.math.clamp(y, 0, @max(0, content_h - view.h));
                    f.redraw = true;
                }
            }
            const x0 = @max(r.rect.x, view.x);
            const y0 = @max(r.rect.y, view.y);
            r.rect = .{ .x = x0, .y = y0, .w = @max(0, @min(r.rect.x + r.rect.w, view.x + view.w) - x0), .h = @max(0, @min(r.rect.y + r.rect.h, view.y + view.h) - y0) };
        };
        try sc.bars(f, sid, bounds, f.theme.scrollbar());
        // Saved once its fields have taken this frame's input.
        if (save_pressed or save_now) try app.saveIssue(f);
    }

    /// Checks the form and, when it passes, saves the issue.
    fn saveIssue(app: *App, f: *zui.Ui.Frame) !void {
        const form = &app.draft;
        const v = &form.values;
        // Checked as it will be stored: the title trimmed.
        const t = std.mem.trim(u8, v.title.items, " ");
        std.mem.copyForwards(u8, v.title.items, t);
        v.title.items.len = t.len;
        // A new issue is made the day it's saved, not opened.
        if (app.editing == .new) v.created_day = f.today().epochDays();
        // Every rule and check; the first field to fix gets the focus.
        if (!try form.submit(f)) return;
        defer form.finish();
        const now = f.now().epochSeconds();
        const number, const created = switch (app.editing) {
            .issue => |n| .{ n, app.store.issues.items[app.store.find(n) orelse return].created },
            else => .{ app.store.next_number, now },
        };
        try app.store.put(.{
            .number = number,
            .title = v.title.items,
            .description = v.description.items,
            .status = v.status,
            .priority = v.priority,
            .due = v.due.items,
            .created = created,
            .updated = now,
        });
        if (app.editing == .new) app.store.next_number += 1;
        // Saved: the drawer closes, the toast says so.
        app.editing = .none;
        var buf: [64]u8 = undefined;
        _ = app.toasts.show(std.fmt.bufPrint(&buf, "Saved #{d}", .{number}) catch "Saved", .{});
    }

    /// Deletes the issue being edited; a toast offers Undo (the latest
    /// delete's only).
    fn deleteIssue(app: *App) !void {
        const n = switch (app.editing) {
            .issue => |n| n,
            else => return,
        };
        const k = app.store.find(n) orelse return;
        const it = app.store.issues.orderedRemove(k);
        if (app.deleted) |*old| Store.free(app.gpa, old);
        app.toasts.dismiss(app.undo_toast);
        app.deleted = it;
        app.editing = .none;
        var buf: [64]u8 = undefined;
        app.undo_toast = app.toasts.show(std.fmt.bufPrint(&buf, "Deleted #{d}", .{n}) catch "Deleted", .{ .action = "Undo" });
    }

    /// Puts the issue last deleted back. One that couldn't be (no
    /// memory) is kept, Undo offered again.
    fn undoDelete(app: *App) !void {
        const it = app.deleted orelse return;
        app.store.put(it) catch {
            app.undo_toast = app.toasts.show("Couldn't put it back", .{ .action = "Undo" });
            return;
        };
        Store.free(app.gpa, &app.deleted.?);
        app.deleted = null;
    }
};

/// The local day (days since 1970) of a time in seconds since 1970: as
/// `today` counts it, so an issue's day doesn't move when it's edited.
fn dayOf(f: *const zui.Ui.Frame, seconds: i64) i32 {
    const at: time.ZonedDateTime = .{ .instant = time.Instant.fromEpochSeconds(seconds) catch .{ .ns = 0 }, .zone = f.zone() };
    return at.local().date.epochDays();
}

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;

    var ui = zui.Ui.init(gpa);
    defer ui.deinit();
    var app = try App.init(gpa);
    defer app.deinit();

    var sans: zui.fonts.Sans = undefined;
    try sans.init(&ui);

    var window = try zui.Window.openFromEnv(gpa, init.environ_map, "Tasks", null);
    defer window.close();
    try window.setAppId(app_id);
    // The desktop's settings: its style and accent, which zui follows.
    try ui.connectDesktop(init.environ_map);

    try ui.run(init.io, &window, &app, App.build);
}

// ---------------------------------------------------------------------
// Tests: the app on a headless window, driven through its accessibility
// tree as a person (or a screen reader) would.

const testing = std.testing;
const Headless = zui.headless.Window;
const Finder = zui.testing.Finder;

/// An app, and a window per step (a headless window's run ends once
/// nothing more is due).
const Harness = struct {
    ui: zui.Ui,
    sans: zui.fonts.Sans = undefined,
    app: App = undefined,
    w: ?Headless = null,
    /// The wall clock each step's window starts at.
    wall: i96 = noon,
    /// Each step's window's size.
    size: [2]i32 = .{ 1280, 800 },

    // #region clock
    /// 9 December 2026 at noon, UTC: the wall clock in every step.
    const noon: i96 = (@as(i96, 20796) * std.time.s_per_day + 12 * std.time.s_per_hour) * std.time.ns_per_s;
    // #endregion clock

    fn create() !*Harness {
        const h = try testing.allocator.create(Harness);
        errdefer testing.allocator.destroy(h);
        h.* = .{ .ui = zui.Ui.init(testing.allocator) };
        try h.sans.init(&h.ui);
        h.app = try .init(testing.allocator);
        return h;
    }

    fn destroy(h: *Harness) void {
        if (h.w) |*w| w.close();
        h.app.deinit();
        h.ui.deinit();
        testing.allocator.destroy(h);
    }

    /// A fresh window for the next step's input.
    fn window(h: *Harness) !*Headless {
        if (h.w) |*w| w.close();
        h.w = try .open(testing.allocator, h.size[0], h.size[1], 1);
        h.w.?.wall_ns = h.wall;
        return &h.w.?;
    }

    /// Builds frames until nothing more is due.
    fn run(h: *Harness) !void {
        if (h.w == null) _ = try h.window();
        try h.ui.run(testing.io, &h.w.?, &h.app, App.build);
        // What slides or fades in (the form's drawer, a bar) settles.
        h.w.?.advance(400);
        try h.ui.run(testing.io, &h.w.?, &h.app, App.build);
    }

    fn one(h: *Harness, q: zui.testing.Query) !zui.semantics.Node {
        return Finder.of(&h.ui).one(q);
    }

    /// Clicks the node `q` names (found in the last frame), then runs.
    fn click(h: *Harness, q: zui.testing.Query) !void {
        const n = try h.one(q);
        zui.testing.click(try h.window(), n);
        try h.run();
    }

    /// Clicks into the field `q` names, selects what's there and types
    /// `text` over it.
    fn fill(h: *Harness, q: zui.testing.Query, text: []const u8) !void {
        const n = try h.one(q);
        const w = try h.window();
        zui.testing.click(w, n);
        zui.testing.press(w, .a, .{ .ctrl = true });
        zui.testing.typeText(w, text);
        try h.run();
    }

    fn press(h: *Harness, k: zui.Key, mods: zui.Mods) !void {
        zui.testing.press(try h.window(), k, mods);
        try h.run();
    }

    fn count(h: *Harness, q: zui.testing.Query) !usize {
        const found = try Finder.of(&h.ui).all(testing.allocator, q);
        defer testing.allocator.free(found);
        return found.len;
    }

    fn has(h: *Harness, q: zui.testing.Query) bool {
        _ = h.one(q) catch return false;
        return true;
    }
};

test "an issue is checked, saved and numbered" {
    const h = try Harness.create();
    defer h.destroy();
    try h.run();
    try testing.expect(h.has(.{ .role = .label, .label_contains = "No issues yet" }));

    // Ctrl+N: a new issue's form; Save with no title says so.
    try h.press(.n, .{ .ctrl = true });
    try testing.expect(h.app.editing == .new);
    try h.click(.{ .role = .button, .label = "Save" });
    try testing.expectEqual(0, h.app.store.issues.items.len);
    try testing.expect(h.has(.{ .role = .alert, .label_contains = "required" }));

    try h.fill(.{ .role = .text_input, .label = "Title" }, "Write the tutorial");
    // #region test-due
    // A due date before the issue was made: the check across fields.
    try h.fill(.{ .role = .text_input, .label = "Due" }, "yesterday");
    try h.press(.enter, .{});
    try h.press(.s, .{ .ctrl = true });
    try testing.expectEqual(0, h.app.store.issues.items.len);
    try testing.expect(h.has(.{ .role = .alert, .label = "Can't be before the issue was made." }));

    try h.fill(.{ .role = .text_input, .label = "Due" }, "tomorrow");
    try h.press(.enter, .{});
    try h.press(.s, .{ .ctrl = true });
    try testing.expectEqual(1, h.app.store.issues.items.len);
    const it = h.app.store.issues.items[0];
    try testing.expectEqual(1, it.number);
    try testing.expectEqualStrings("Write the tutorial", it.title);
    try testing.expectEqualStrings("2026-12-10", it.due);
    // #endregion test-due
    try testing.expect(h.has(.{ .role = .label, .label = "#1" }));

    var audit = try zui.testing.audit(testing.allocator, .fromUi(&h.ui, h.w.?.bitmap()));
    defer audit.deinit();
    // ponytail: the date field's calendar button is 19 px at scale 1
    // (#840); drop this once it's 24.
    try audit.expectAccessible(.{ .exempt = &.{.{ .rule = .target_size, .label = "Choose Date" }} });
}

/// Two issues saved through the form: "Write the tutorial" (#1) and
/// "Fix the build" (#2, done).
fn twoIssues(h: *Harness) !void {
    try h.run();
    try h.press(.n, .{ .ctrl = true });
    try h.fill(.{ .role = .text_input, .label = "Title" }, "Write the tutorial");
    try h.press(.s, .{ .ctrl = true });
    try h.press(.n, .{ .ctrl = true });
    try h.fill(.{ .role = .text_input, .label = "Title" }, "Fix the build");
    try h.click(.{ .role = .combobox, .label = "Status" });
    try h.click(.{ .role = .menuitem, .label = "Done" });
    try h.press(.s, .{ .ctrl = true });
    try testing.expectEqual(2, h.app.store.issues.items.len);
}

test "a title too short is refused; an issue edited keeps its number and when it was made" {
    const h = try Harness.create();
    defer h.destroy();
    try twoIssues(h);
    const made = h.app.store.issues.items[0].created;

    try h.click(.{ .role = .label, .label = "#1" });
    try testing.expect(h.app.editing == .issue and h.app.editing.issue == 1);
    {
        // The row clicked is selected and focused: its text still reads.
        var audit = try zui.testing.audit(testing.allocator, .fromUi(&h.ui, h.w.?.bitmap()));
        defer audit.deinit();
        try audit.expectAccessible(.{ .exempt = &.{.{ .rule = .target_size, .label = "Choose Date" }} });
    }
    try h.fill(.{ .role = .text_input, .label = "Title" }, "ab");
    try h.press(.s, .{ .ctrl = true });
    try testing.expect(h.has(.{ .role = .alert, .label = "At least 3 characters." }));
    try testing.expectEqualStrings("Write the tutorial", h.app.store.issues.items[0].title);
    {
        // The drawer open, an error showing: still accessible.
        var audit = try zui.testing.audit(testing.allocator, .fromUi(&h.ui, h.w.?.bitmap()));
        defer audit.deinit();
        try audit.expectAccessible(.{ .exempt = &.{.{ .rule = .target_size, .label = "Choose Date" }} });
    }

    // The next day: edited, it keeps its number and when it was made.
    h.wall += std.time.ns_per_day;
    try h.fill(.{ .role = .text_input, .label = "Title" }, "Write the whole tutorial");
    try h.press(.s, .{ .ctrl = true });
    const it = h.app.store.issues.items[h.app.store.find(1).?];
    try testing.expectEqualStrings("Write the whole tutorial", it.title);
    try testing.expectEqual(made, it.created);
    try testing.expect(it.updated > made);
    try testing.expectEqual(2, h.app.store.issues.items.len);
}

test "a deleted issue comes back with Undo" {
    const h = try Harness.create();
    defer h.destroy();
    try twoIssues(h);
    try h.click(.{ .role = .label, .label = "#1" });
    try h.click(.{ .role = .button, .label = "Delete" });
    try testing.expect(h.app.store.find(1) == null);
    try h.click(.{ .role = .button, .label = "Undo" });
    const back = h.app.store.issues.items[h.app.store.find(1).?];
    try testing.expectEqualStrings("Write the tutorial", back.title);
    // Numbers aren't given again: the next is still 3.
    try testing.expectEqual(3, h.app.store.next_number);
}

test "Ctrl+S and Ctrl+N in one frame save the draft, then start the next" {
    const h = try Harness.create();
    defer h.destroy();
    try h.run();
    try h.press(.n, .{ .ctrl = true });
    try h.fill(.{ .role = .text_input, .label = "Title" }, "Write the tutorial");
    const w = try h.window();
    zui.testing.press(w, .s, .{ .ctrl = true });
    zui.testing.press(w, .n, .{ .ctrl = true });
    try h.run();
    try testing.expectEqual(1, h.app.store.issues.items.len);
    try testing.expectEqualStrings("Write the tutorial", h.app.store.issues.items[0].title);
    try testing.expect(h.app.editing == .new);
    try testing.expectEqual(0, h.app.draft.values.title.items.len);
}

test "every field of the form is in reach at 800 by 600" {
    const h = try Harness.create();
    defer h.destroy();
    h.size = .{ 800, 600 };
    try h.run();
    try h.press(.n, .{ .ctrl = true });
    // Below the drawer's fold: the focus (Tab, a screen reader) brings
    // it into view.
    zui.testing.focus(&h.ui, try h.one(.{ .role = .text_input, .label = "Due" }));
    _ = try h.window();
    try h.run();
    const due = try h.one(.{ .role = .text_input, .label = "Due" });
    try testing.expect(!due.state.clipped);
    try testing.expect(due.bounds.y + due.bounds.h <= 600);
}

test "a card due tomorrow turns late at midnight" {
    const h = try Harness.create();
    defer h.destroy();
    const ten_days_ago = @divFloor(Harness.noon, std.time.ns_per_s) - 10 * std.time.s_per_day;
    try h.app.store.put(.{ .number = 1, .title = "Soon", .due = "2026-12-10", .created = @intCast(ten_days_ago), .updated = @intCast(ten_days_ago) });
    h.app.store.next_number = 2;
    try h.run();
    const midnight: i96 = @as(i96, 20797) * std.time.s_per_day * std.time.ns_per_s;
    try testing.expect(h.w.?.wall_timer.? <= midnight);
}

test "an issue made late in the evening keeps its day when edited" {
    // Off Linux the local zone is UTC, whatever TZ says.
    if (@import("builtin").os.tag != .linux) return error.SkipZigTest;
    const h = try Harness.create();
    defer h.destroy();
    var env: std.process.Environ.Map = .init(testing.allocator);
    defer env.deinit();
    try env.put("TZ", "EST5");
    try h.ui.loadLocalZone(&env);
    // 23:30 on 9 December in New York: 04:30 on the 10th in UTC.
    h.wall = Harness.noon + (16 * std.time.s_per_hour + 30 * std.time.s_per_min) * std.time.ns_per_s;
    try h.run();
    try h.press(.n, .{ .ctrl = true });
    try h.fill(.{ .role = .text_input, .label = "Title" }, "Late one");
    try h.fill(.{ .role = .text_input, .label = "Due" }, "2026-12-09");
    try h.press(.enter, .{});
    try h.press(.s, .{ .ctrl = true });
    try testing.expectEqual(1, h.app.store.issues.items.len);
    try h.click(.{ .role = .label, .label = "#1" });
    try h.fill(.{ .role = .text_input, .label = "Title" }, "Late one, edited");
    try h.press(.s, .{ .ctrl = true });
    try testing.expectEqualStrings("Late one, edited", h.app.store.issues.items[0].title);
}

test "a title past its limit in characters is refused, not cut" {
    const h = try Harness.create();
    defer h.destroy();
    try h.run();
    try h.press(.n, .{ .ctrl = true });
    var lb: [121 * 2]u8 = undefined;
    for (0..121) |k| @memcpy(lb[2 * k ..][0..2], "é");
    const long: []const u8 = &lb;
    try h.fill(.{ .role = .text_input, .label = "Title" }, long);
    try testing.expectEqualStrings(long, h.app.draft.values.title.items);
    try h.press(.s, .{ .ctrl = true });
    try testing.expectEqual(0, h.app.store.issues.items.len);
    try testing.expect(h.has(.{ .role = .alert, .label = "At most 120 characters." }));
}

test "Ctrl+S takes the date typed, or refuses it, without Enter" {
    const h = try Harness.create();
    defer h.destroy();
    try h.run();
    try h.press(.n, .{ .ctrl = true });
    try h.fill(.{ .role = .text_input, .label = "Title" }, "Write the tutorial");
    try h.fill(.{ .role = .text_input, .label = "Due" }, "not a date");
    try h.press(.s, .{ .ctrl = true });
    try testing.expectEqual(0, h.app.store.issues.items.len);
    try h.fill(.{ .role = .text_input, .label = "Due" }, "tomorrow");
    try h.press(.s, .{ .ctrl = true });
    try testing.expectEqual(1, h.app.store.issues.items.len);
    try testing.expectEqualStrings("2026-12-10", h.app.store.issues.items[0].due);
}

test "a new issue saved after midnight is checked against the day it's saved" {
    const h = try Harness.create();
    defer h.destroy();
    h.wall = Harness.noon + (11 * std.time.s_per_hour + 59 * std.time.s_per_min) * std.time.ns_per_s;
    try h.run();
    try h.press(.n, .{ .ctrl = true });
    try h.fill(.{ .role = .text_input, .label = "Title" }, "Write the tutorial");
    try h.fill(.{ .role = .text_input, .label = "Due" }, "2026-12-09");
    try h.press(.enter, .{});
    h.wall += 2 * std.time.ns_per_min;
    try h.press(.s, .{ .ctrl = true });
    try testing.expectEqual(0, h.app.store.issues.items.len);
    try testing.expect(h.has(.{ .role = .alert, .label = "Can't be before the issue was made." }));
}

test "a title is checked as it will be saved, spaces trimmed" {
    const h = try Harness.create();
    defer h.destroy();
    try h.run();
    try h.press(.n, .{ .ctrl = true });
    try h.fill(.{ .role = .text_input, .label = "Title" }, " ab ");
    try h.press(.s, .{ .ctrl = true });
    try testing.expectEqual(0, h.app.store.issues.items.len);
    try testing.expect(h.has(.{ .role = .alert, .label = "At least 3 characters." }));
    try h.fill(.{ .role = .text_input, .label = "Title" }, " abc ");
    try h.press(.s, .{ .ctrl = true });
    try testing.expectEqualStrings("abc", h.app.store.issues.items[0].title);
}

test "only the latest delete offers Undo, and an Undo that fails keeps the issue to try again" {
    const h = try Harness.create();
    defer h.destroy();
    try twoIssues(h);
    try h.click(.{ .role = .label, .label = "#1" });
    try h.click(.{ .role = .button, .label = "Delete" });
    try h.click(.{ .role = .label, .label = "#2" });
    try h.click(.{ .role = .button, .label = "Delete" });
    try testing.expectEqual(1, try h.count(.{ .role = .button, .label = "Undo" }));

    var failing: testing.FailingAllocator = .init(testing.allocator, .{ .fail_index = 0 });
    h.app.store.gpa = failing.allocator();
    try h.app.undoDelete();
    h.app.store.gpa = testing.allocator;
    try testing.expect(h.app.deleted != null);
    try h.app.undoDelete();
    try testing.expect(h.app.store.find(2) != null);
}

test {
    _ = db; // store.zig's tests too
}

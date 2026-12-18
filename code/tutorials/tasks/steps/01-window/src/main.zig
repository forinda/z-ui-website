// SPDX-License-Identifier: MIT

//! Tasks, an issue tracker for one person, on zui: step 1 of the Tasks
//! tutorial (https://zui.forinda.org/tutorials/tasks/01-window).
//!
//! - A window: a sidebar with the app's mark and its pages, the issues'
//!   page beside it (a title, how many are open, a New Issue button),
//!   and what it shows while there are none.
//!
//! `zig build run` runs it (Linux, Wayland); `zig build test` tests it.

const std = @import("std");
const zui = @import("zui");

/// zui logs every Wayland message at `debug`; keep the terminal quiet.
pub const std_options: std.Options = .{ .log_level = .info };

/// The app's id: its directories' name and the desktop's name for it.
const app_id = "org.zui.Tasks";

const Rect = zui.DrawList.Rect;

/// A control's height: 36 logical pixels, as web forms have them, over
/// zui's denser default (the text's line and a little).
fn controlH(f: *const zui.Ui.Frame) f32 {
    return @max(zui.widgets.controlHeight(f), @round(36 * f.scale));
}

/// The app's mark: a checklist on an accent tile.
fn logo(f: *zui.Ui.Frame, rect: Rect) !void {
    const c = f.theme.colors;
    try f.add(.{ .rect = .{ .rect = rect, .color = c.accent, .radius = .all(@round(rect.w * 0.24)) } });
    const inset = @round(rect.w * 0.22);
    try zui.widgets.icon(f, .{ .x = rect.x + inset, .y = rect.y + inset, .w = rect.w - 2 * inset, .h = rect.h - 2 * inset }, zui.icons.lucide.list_checks, .{ .color = c.on_accent, .size = rect.w - 2 * inset });
}

/// The app's state; `build` draws a frame from it.
pub const App = struct {
    /// The sidebar's selected page.
    nav: usize = 0,

    // #region build
    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        f.title = "Tasks";
        // Roomier than zui's dense default, as web apps are: every
        // spacing token half again.
        try f.pushStyle(.{ .padding = 12 });
        defer f.popTheme();
        // zui draws only what's built: the window's background first.
        try f.add(.{ .rect = .{ .rect = .{ .x = 0, .y = 0, .w = f.width, .h = f.height }, .color = f.theme.colors.background } });

        const w = zui.widgets;
        const L = zui.layout;
        const s = f.scale;
        const pad = @round(f.theme.spacing.xl * s);
        const gap = @round(f.theme.spacing.sm * s);
        const h = controlH(f);
        const counts = "0 open · 0 done";

        // A sidebar; beside it a header over the page's body. Each node
        // says how it sizes: fixed, its content's size, or what's left.
        var l: L.Layout = .init(f.arena);
        const window = try l.node(.none, .{ .width = .grow, .height = .grow });
        const side = try l.node(window, .{ .width = .fixed(@round(232 * s)), .height = .grow });
        const page = try l.node(window, .{ .dir = .column, .width = .grow, .height = .grow, .padding = .all(pad), .gap = @round(f.theme.spacing.lg * s) });
        const header = try l.node(page, .{ .width = .grow, .gap = gap, .cross_align = .center });
        const heading = try l.node(header, .{ .dir = .column, .width = .grow });
        const title = try l.node(heading, .{ .content = try w.labelContent(f, "Issues", .{ .role = .title }) });
        const sub = try l.node(heading, .{ .content = try w.labelContent(f, counts, .{ .role = .caption }) });
        const new = try l.node(header, .{ .width = .fixed(@round(120 * s)), .height = .fixed(h) });
        const body = try l.node(page, .{ .width = .grow, .height = .{ .kind = .grow, .min = 0 } });
        l.solve(f.content);

        try app.sidebar(f, l.rect(side));
        try w.label(f, l.rect(title), "Issues", .{ .role = .title });
        try w.label(f, l.rect(sub), counts, .{ .role = .caption });
        _ = try w.button(f, @src(), l.rect(new), "New Issue", .{ .kind = .primary });
        try empty(f, l.rect(body));
    }
    // #endregion build

    /// The sidebar: the app's mark and its pages.
    fn sidebar(app: *App, f: *zui.Ui.Frame, rect: Rect) !void {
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
        const nav = try l.node(col, .{ .width = .grow, .height = .fixed(@round(40 * s)) });
        l.solve(rect);

        try logo(f, l.rect(mark));
        try w.label(f, l.rect(app_name), "Tasks", .{ .role = .heading });

        // The pages, as a list: Issues, for now.
        var list = try w.beginList(f, @src(), l.rect(nav), 1, &app.nav, .{ .label = "Pages", .row_h = 40 });
        while (try list.next()) |row| {
            const r = row.inner();
            const ip = @round(10 * s);
            const isz = @round(18 * s);
            const ic: Rect = .{ .x = r.x + ip, .y = @round(r.y + (r.h - isz) / 2), .w = isz, .h = isz };
            try w.icon(f, ic, zui.icons.lucide.list_todo, .{ .size = isz });
            const tx = ic.x + isz + ip;
            try w.label(f, .{ .x = tx, .y = r.y, .w = r.x + r.w - tx - ip, .h = r.h }, "Issues", .{});
        }
        _ = try list.end();
    }

    /// What the page shows with no issues: an icon, a heading, a line.
    fn empty(f: *zui.Ui.Frame, rect: Rect) !void {
        const w = zui.widgets;
        const L = zui.layout;
        const s = f.scale;
        const head = "No issues yet";
        const text = "Track what needs doing: New Issue makes one.";
        var l: L.Layout = .init(f.arena);
        const col = try l.node(.none, .{ .dir = .column, .width = .grow, .height = .grow, .main_align = .center, .cross_align = .center, .gap = @round(f.theme.spacing.md * s) });
        const ic = try l.node(col, .{ .width = .fixed(@round(48 * s)), .height = .fixed(@round(48 * s)) });
        const a = try l.node(col, .{ .content = try w.labelContent(f, head, .{ .role = .heading }) });
        const b = try l.node(col, .{ .content = try w.labelContent(f, text, .{}) });
        l.solve(rect);
        try w.icon(f, l.rect(ic), zui.icons.lucide.inbox, .{ .size = @round(48 * s), .color = f.theme.colors.text_muted });
        try w.label(f, l.rect(a), head, .{ .role = .heading, .@"align" = .center });
        try w.label(f, l.rect(b), text, .{ .color = f.theme.colors.text_muted, .@"align" = .center });
    }
};

// #region main
pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;

    var ui = zui.Ui.init(gpa);
    defer ui.deinit();
    var sans: zui.fonts.Sans = undefined;
    try sans.init(&ui);

    var window = try zui.Window.openFromEnv(gpa, init.environ_map, "Tasks", null);
    defer window.close();
    try window.setAppId(app_id);
    // The desktop's settings: its style and accent, which zui follows.
    try ui.connectDesktop(init.environ_map);

    var app: App = .{};
    try ui.run(init.io, &window, &app, App.build);
}
// #endregion main

// ---------------------------------------------------------------------
// Tests: the app on a headless window, read through its accessibility
// tree as a screen reader would.

const testing = std.testing;

// #region test
test "the window shows its pages, a New Issue button and an empty page" {
    var ui = zui.Ui.init(testing.allocator);
    defer ui.deinit();
    var sans: zui.fonts.Sans = undefined;
    try sans.init(&ui);
    var w = try zui.headless.Window.open(testing.allocator, 1280, 800, 1);
    defer w.close();
    var app: App = .{};
    try ui.run(testing.io, &w, &app, App.build);

    const find = zui.testing.Finder.of(&ui);
    _ = try find.one(.{ .role = .list, .label = "Pages" });
    _ = try find.one(.{ .role = .button, .label = "New Issue" });
    _ = try find.one(.{ .role = .label, .label = "No issues yet" });

    // Every control named, big enough, readable, in order.
    var audit = try zui.testing.audit(testing.allocator, .fromUi(&ui, w.bitmap()));
    defer audit.deinit();
    try audit.expectAccessible(.{});
}
// #endregion test

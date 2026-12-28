// SPDX-License-Identifier: MIT

//! Tasks, an issue tracker for one person, on zui: step 1 of the Tasks
//! tutorial (https://zui.forinda.org/tutorials/tasks/01-window).
//!
//! - A window: a sidebar (the app's mark, its pages) beside a page
//!   header and what the page shows with no issues yet.
//!
//! `zig build run` runs it (Linux); `zig build test` tests it.

const std = @import("std");
const zui = @import("zui");

/// zui logs every Wayland message at `debug`; keep the terminal quiet.
pub const std_options: std.Options = .{ .log_level = .info };

/// The app's id: the desktop's name for it.
const app_id = "org.zui.Tasks";

const Rect = zui.DrawList.Rect;

/// The app's mark: a checklist on an accent tile.
fn logo(f: *zui.Ui.Frame, rect: Rect) !void {
    const c = f.theme.colors;
    try f.draw(.{ .rect = .{ .bounds = rect, .color = c.accent, .radius = .all(@round(rect.w * 0.24)) } });
    const inset = @round(rect.w * 0.22);
    try zui.widgets.icon(f, .{ .x = rect.x + inset, .y = rect.y + inset, .w = rect.w - 2 * inset, .h = rect.h - 2 * inset }, zui.icons.lucide.list_checks, .{ .color = c.on_accent, .size = rect.w - 2 * inset });
}

// #region app
/// The app's state; `build` draws a frame from it.
pub const App = struct {
    /// The sidebar's selected page (only Issues is one).
    nav: usize = 0,

    const Ui = zui.builder.Ui(App);
    pub const Msg = union(enum) { new_issue };

    pub fn update(_: *App, _: *zui.Ui.Frame, msg: Msg) !void {
        switch (msg) {
            .new_issue => {}, // issues come in step 2
        }
    }
    // #endregion app

    // #region build
    pub fn build(app: *App, f: *zui.Ui.Frame) !void {
        f.title = "Tasks";
        // Roomier than zui's dense default, as web apps are: every
        // spacing token half again, controls 36 px high.
        try f.pushStyle(.{ .padding = 12, .control_height = 36 });
        defer f.pop();
        try zui.builder.render(f, app, screen);
    }

    /// The screen as nodes: a sidebar beside a page, the page a header
    /// over its body. Each node says how it sizes: fixed, its content's
    /// size, or what's left (`grow`).
    fn screen(shown: *const App, ui: *Ui) void {
        const app = @constCast(shown);
        const h = zui.widgets.controlHeight(ui.f) / ui.f.scale;
        _ = ui.root().mount(.{
            ui.row().set(.width, .grow).set(.height, .grow).mount(.{
                ui.custom(app, sidebar).set(.width, .fixed(232)).set(.height, .grow),
                ui.column().set(.width, .grow).set(.height, .grow).set(.padding, .all(.xl)).set(.gap, .lg).mount(.{
                    ui.row().set(.width, .grow).set(.gap, .sm).set(.cross_align, .center).mount(.{
                        ui.column().set(.width, .grow).mount(.{
                            ui.label("Issues").set(.role, .title),
                            ui.label("0 open · 0 done").set(.role, .caption),
                        }),
                        ui.button("New Issue").set(.kind, .primary).set(.width, .fixed(120)).set(.height, .fixed(h)).on(.click, .new_issue),
                    }),
                    ui.custom({}, empty).set(.width, .grow).set(.height, .grow),
                }),
            }),
        });
    }
    // #endregion build

    /// The sidebar: the app's mark and its pages.
    fn sidebar(app: *App, f: *zui.Ui.Frame, rect: Rect) !void {
        const w = zui.widgets;
        const L = zui.layout;
        const c = f.theme.colors;
        const s = f.scale;
        const pad = @round(f.theme.spacing.lg * s);
        try f.draw(.{ .rect = .{ .bounds = rect, .color = c.surface } });
        try f.draw(.{ .rect = .{ .bounds = .{ .x = rect.x + rect.w - @max(1, @round(s)), .y = rect.y, .w = @max(1, @round(s)), .h = rect.h }, .color = c.border.fade(0.5) } });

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
    fn empty(_: void, f: *zui.Ui.Frame, rect: Rect) !void {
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

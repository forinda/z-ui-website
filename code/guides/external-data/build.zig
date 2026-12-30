const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const zui = b.dependency("z_ui", .{ .target = target, .optimize = optimize }).module("zui");

    const root = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "zui", .module = zui }},
    });
    const exe = b.addExecutable(.{ .name = "shelf", .root_module = root });
    b.installArtifact(exe);
    const run = b.addRunArtifact(exe);
    // `zig build run -- other.json`: what follows `--` is the app's.
    run.addPassthruArgs();
    b.step("run", "Run the app").dependOn(&run.step);

    // The app's tests and the database snippets', on a headless window.
    const tests = b.addTest(.{ .root_module = root });
    const db = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/database.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "zui", .module = zui }},
    }) });
    const step = b.step("test", "Run the tests");
    step.dependOn(&b.addRunArtifact(tests).step);
    step.dependOn(&b.addRunArtifact(db).step);
}

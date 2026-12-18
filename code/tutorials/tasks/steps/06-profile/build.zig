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
    const exe = b.addExecutable(.{ .name = "tasks", .root_module = root });
    b.installArtifact(exe);
    const run = b.addRunArtifact(exe);
    b.step("run", "Run the app").dependOn(&run.step);

    // The tests in src/main.zig and the files it imports, on a headless
    // window: no screen needed.
    const tests = b.addTest(.{ .root_module = root });
    b.step("test", "Run the tests").dependOn(&b.addRunArtifact(tests).step);
}

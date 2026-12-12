const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const reference = b.lazyDependency("ghostty", .{
        .target = target,
        .optimize = optimize,
        .simd = false,
        .@"vt-features" = "-kitty-graphics,-glyph-protocol",
    }) orelse return;
    const probe = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    probe.addImport("ghostty-vt", reference.module("ghostty-vt"));
    b.installArtifact(b.addExecutable(.{
        .name = "ghostty-probe",
        .root_module = probe,
    }));
}

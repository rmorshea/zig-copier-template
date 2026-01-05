const std = @import("std");

const DependencyDef = @import("build/DependencyDef.zig");
const PackageModule = @import("build/PackageModule.zig");

pub fn build(b: *std.Build) !void {
    const target_query = b.standardTargetOptionsQueryOnly(.{});
    const target = b.resolveTargetQuery(target_query);
    const optimize = b.standardOptimizeOption(.{});
    const test_step = b.step("test", "Run the tests");

    const deps: std.ArrayList(DependencyDef) = .empty;

    const hello = try PackageModule.init(b, .{
        .name = "hello",
        .target = target,
        .optimize = optimize,
        .version = .{ .major = 0, .minor = 1, .patch = 0 },
        .deps = deps.items,
    });

    var world = try PackageModule.init(b, .{
        .name = "world",
        .target = target,
        .optimize = optimize,
        .version = .{ .major = 0, .minor = 1, .patch = 0 },
        .deps = deps.items,
        .imports = &.{hello.import},
    });
    _ = try world.addExecutable(b);

    test_step.dependOn(hello.test_step);
    test_step.dependOn(world.test_step);
}

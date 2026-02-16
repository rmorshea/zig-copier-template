const std = @import("std");

const DependencyDef = @import("build/DependencyDef.zig");
const PackageModule = @import("build/PackageModule.zig");

pub fn build(b: *std.Build) !void {
    const target_query = b.standardTargetOptionsQueryOnly(.{});
    const target = b.resolveTargetQuery(target_query);
    const optimize = b.standardOptimizeOption(.{});

    // Add your dependencies from `build.zig.zon` here.
    const deps: std.ArrayList(DependencyDef) = .empty;

    // Define a module located at `src/hello/root.zig`.
    const hello = try PackageModule.init(b, .{
        .name = "hello",
        // Make this module public so it can be imported by downstream projects.
        .public = true,
        .target = target,
        .optimize = optimize,
        .deps = deps.items,
    });

    var world = try PackageModule.init(b, .{
        .name = "world",
        .public = false,
        .target = target,
        .optimize = optimize,
        .deps = deps.items,
        // Allow ther World module to import the Hello module.
        .imports = &.{hello.import},
    });

    // Add an executable whose entrypoint is `src/world/main.zig` as the entry point.
    _ = try world.addExecutable(b, .{});

    const test_step = b.step("test", "Run all tests");
    // Add the tests from each package module to a common step so they can be run all at once.
    test_step.dependOn(hello.test_step);
    test_step.dependOn(world.test_step);
}

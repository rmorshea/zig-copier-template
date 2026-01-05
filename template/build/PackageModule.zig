//! A module of the Zig package

const std = @import("std");

const DependencyDef = @import("DependencyDef.zig");

const PackageModule = @This();

config: Config,
module: *std.Build.Module,
import: std.Build.Module.Import,
test_step: *std.Build.Step,

pub fn init(b: *std.Build, cfg: Config) !PackageModule {
    const name = cfg.name;
    const dir = try cfg.getPath(b);
    const root_zig = try dir.join(b.allocator, "root.zig");

    const root_module = createModule(b, cfg, root_zig);
    root_module.addImport(name, root_module);
    for (cfg.deps) |d| d.addTo(root_module);

    const test_step = b.step(b.fmt("test-{s}", .{name}), b.fmt("Run {s} tests", .{name}));
    addTestToStep(b, test_step, root_module);

    return .{
        .config = cfg,
        .module = root_module,
        .import = .{ .name = name, .module = root_module },
        .test_step = test_step,
    };
}

/// Add an executable target for this package module.
pub fn addExecutable(self: *PackageModule, b: *std.Build) !Executable {
    const cfg = self.config;
    const name = cfg.name;
    const dir = try cfg.getPath(b);

    const main_zig = try dir.join(b.allocator, "main.zig");

    var main_module = createModule(b, cfg, main_zig);
    main_module.addImport(name, self.module);
    addTestToStep(b, self.test_step, main_module);

    const exe_artifact = b.addExecutable(.{
        .name = name,
        .root_module = main_module,
        .version = cfg.version,
    });

    var install_step = b.step(b.fmt("install-{s}", .{name}), b.fmt("Install the {s} executable", .{name}));
    const install_artifact = b.addInstallArtifact(exe_artifact, .{});
    install_step.dependOn(&install_artifact.step);

    return .{
        .artifact = exe_artifact,
        .run_step = addRunStep(b, exe_artifact, b.fmt("run-{s}", .{name}), b.fmt("Run the {s}", .{name})),
        .install_step = install_step,
    };
}

pub const Config = struct {
    name: []const u8,
    target: std.Build.ResolvedTarget,
    optimize: std.builtin.OptimizeMode,
    version: std.SemanticVersion,
    deps: []const DependencyDef = &.{},
    imports: []const std.Build.Module.Import = &.{},

    pub fn getPath(self: Config, b: *std.Build) !std.Build.LazyPath {
        return try b.path("src").join(b.allocator, self.name);
    }
};

pub const Executable = struct {
    artifact: *std.Build.Step.Compile,
    run_step: *std.Build.Step,
    install_step: *std.Build.Step,
};

fn createModule(b: *std.Build, args: Config, file: std.Build.LazyPath) *std.Build.Module {
    return b.createModule(.{
        .root_source_file = file,
        .target = args.target,
        .optimize = args.optimize,
        .imports = args.imports,
    });
}

fn addTestToStep(b: *std.Build, step: *std.Build.Step, module: *std.Build.Module) void {
    const test_runner = b.addTest(.{ .root_module = module, .filters = b.args orelse &.{} });
    const run_tests = b.addRunArtifact(test_runner);
    step.dependOn(&run_tests.step);
}

fn addRunStep(b: *std.Build, exe: *std.Build.Step.Compile, name: []const u8, description: []const u8) *std.Build.Step {
    const step = b.step(name, description);
    const run_cmd = b.addRunArtifact(exe);
    step.dependOn(&run_cmd.step);
    run_cmd.step.dependOn(b.getInstallStep());
    if (b.args) |args| {
        // Forward command line arguments to the server executable.
        run_cmd.addArgs(args);
    }
    return step;
}

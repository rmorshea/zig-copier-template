//! A module of the Zig package
//!
//! A "package module" relies on some conventions for organizing code. Consider the following
//! project structure which shows directories under `src` representing two package modules, Hello
//! and World:
//!
//!     project/
//!     |-- build.zig
//!     |-- src/
//!     |   |-- hello/
//!     |   |   |-- root.zig
//!     |   |-- world/
//!     |       |-- root.zig
//!     |       |-- main.zig
//!
//! This project can be represented by two package modules with `.name = "hello"` and
//! `.name = "world"`. The `root.zig` files define modules that can be imported by other modules in
//! the package and, if they are marked `.public = true`, by downstream projects which might include
//! this one as a dependency. The `main.zig` allows an executable to be defined via `addExecutable`
//! for the "world" package module. In your `build.zig` you might tie them together like this:
//!
//! ```zig
//! const hello = try PackageModule.init(b, .{
//!     .name = "hello",
//!     .public = true,
//!     .target = target,
//!     .optimize = optimize,
//! });
//!
//! var world = try PackageModule.init(b, .{
//!     .name = "world",
//!     .public = false,
//!     .target = target,
//!     .optimize = optimize,
//!     .imports = &.{hello.import},
//! });
//!
//! _ = try world.addExecutable(b, .{});
//! ```
//!
//! Each package module automatically gets a test step (`zig build test-{name}`) and, if an
//! executable is added, a run step (`zig build run-{name}`).

const std = @import("std");

const DependencyDef = @import("DependencyDef.zig");

const PackageModule = @This();

config: Config,
module: *std.Build.Module,
import: std.Build.Module.Import,
test_step: *std.Build.Step,

/// Initialize a package module.
pub fn init(b: *std.Build, cfg: Config) !PackageModule {
    const name = cfg.name;
    const dir = try cfg.getPath(b);
    const root_zig = try dir.join(b.allocator, "root.zig");

    const root_module = createModule(b, cfg, root_zig);

    // Export the module as part of the build if public, otherwise keep it private to the package.
    if (cfg.public) try b.modules.put(b.dupe(name), root_module);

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

/// Add an executable for this package module.
pub fn addExecutable(self: *PackageModule, b: *std.Build, cfg: Executable.Config) !Executable {
    const self_cfg = self.config;
    const name = cfg.name orelse self_cfg.name;
    const dir = try self_cfg.getPath(b);

    const main_zig = try dir.join(b.allocator, "main.zig");

    var main_module = createModule(b, self_cfg, main_zig);
    main_module.addImport(name, self.module);
    addTestToStep(b, self.test_step, main_module);

    const exe_artifact = b.addExecutable(.{
        .name = name,
        .root_module = main_module,
        .version = cfg.version,
        .linkage = cfg.linkage,
        .max_rss = cfg.max_rss,
        .use_llvm = cfg.use_llvm,
        .use_lld = cfg.use_lld,
        .zig_lib_dir = cfg.zig_lib_dir,
        .win32_manifest = cfg.win32_manifest,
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

/// Configuration for a package module.
pub const Config = struct {
    /// The name of the module.
    name: []const u8,
    /// Whether the module should be public (exported with the package) or internal to the package.
    public: bool,
    /// The target to build for.
    target: std.Build.ResolvedTarget,
    /// The optimization mode to build with.
    optimize: std.builtin.OptimizeMode,
    /// The dependencies of this modules - adds imports and linked libraries.
    deps: []const DependencyDef = &.{},
    /// Add other imports to the module (probably from other PackageModule instances).
    imports: []const std.Build.Module.Import = &.{},

    pub fn getPath(self: Config, b: *std.Build) !std.Build.LazyPath {
        return try b.path("src").join(b.allocator, self.name);
    }
};

/// An executable built from a package module.
pub const Executable = struct {
    artifact: *std.Build.Step.Compile,
    run_step: *std.Build.Step,
    install_step: *std.Build.Step,

    /// See std.Build.ExecutableOptions for details on these fields.
    pub const Config = struct {
        name: ?[]const u8 = null,
        version: ?std.SemanticVersion = null,
        linkage: ?std.builtin.LinkMode = null,
        max_rss: usize = 0,
        use_llvm: ?bool = null,
        use_lld: ?bool = null,
        zig_lib_dir: ?std.Build.LazyPath = null,
        win32_manifest: ?std.Build.LazyPath = null,
    };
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

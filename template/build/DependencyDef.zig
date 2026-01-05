//! Definition of a dependency with its modules and artifacts.

const std = @import("std");

const DependencyDef = @This();

/// The dependency as registered in the build system.
dependency: *std.Build.Dependency,
/// The names of modules to import from the dependency.
module_names: []const []const u8,
/// The names to use when importing the modules. If null, use module_names.
import_names: ?[]const []const u8,
/// The names of artifacts (libraries) to link from the dependency.
artifact_names: []const []const u8 = &.{},

/// Add the dependency's modules and libraries to another module.
pub fn addTo(self: DependencyDef, other_module: *std.Build.Module) void {
    self.addImportsTo(other_module);
    self.linkLibrariesTo(other_module);
}

/// Add the dependency's modules to another module.
pub fn addImportsTo(self: DependencyDef, other_module: *std.Build.Module) void {
    var mod_iter = self.iterModules();
    while (mod_iter.next()) |mod_item| {
        other_module.addImport(mod_item.name, mod_item.module);
    }
}

/// Link the dependency's libraries to another module.
pub fn linkLibrariesTo(self: DependencyDef, other_module: *std.Build.Module) void {
    var art_iter = self.iterArtifacts();
    while (art_iter.next()) |artifact| {
        other_module.linkLibrary(artifact);
    }
}

/// Iterate over the dependency's modules.
pub fn iterModules(self: DependencyDef) ModuleIterator {
    return .{
        .dep = self.dependency,
        .module_names = self.module_names,
        .import_names = self.import_names orelse self.module_names,
        .index = 0,
    };
}

/// Iterate over the dependency's artifacts.
pub fn iterArtifacts(self: DependencyDef) ArtifactIterator {
    return .{
        .dep = self.dependency,
        .names = self.artifact_names,
        .index = 0,
    };
}

/// Iterator over the dependency's modules.
const ModuleIterator = struct {
    dep: *std.Build.Dependency,
    module_names: []const []const u8,
    import_names: []const []const u8,
    index: usize,

    pub fn next(self: *ModuleIterator) ?struct { name: []const u8, module: *std.Build.Module } {
        if (self.index >= self.module_names.len) return null;
        defer self.index += 1;
        const mod_name = self.module_names[self.index];
        const imp_name = self.import_names[self.index];
        return .{ .name = imp_name, .module = self.dep.module(mod_name) };
    }
};

/// Iterator over the dependency's artifacts.
const ArtifactIterator = struct {
    dep: *std.Build.Dependency,
    names: []const []const u8,
    index: usize,

    pub fn next(self: *ArtifactIterator) ?*std.Build.Step.Compile {
        if (self.index >= self.names.len) return null;
        const artifact = self.dep.artifact(self.names[self.index]);
        self.index += 1;
        return artifact;
    }
};

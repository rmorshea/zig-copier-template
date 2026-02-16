# Zig Copier Template

This is a template repository for creating Zig projects using
[Copier](https://copier.readthedocs.io/).

## Usage

To create a new project from this template, run the following command:

```bash
copier copy https://github.com/rmorshea/zig-copier-template path/to/new/project
```

The generated project lacks a [`build.zig.zon`](https://codeberg.org/ziglang/zig/src/commit/27eec9bd62d126f2288ccf7b6f78dc38291cd2ed/doc/build.zig.zon.md) file. To add one, `cd` into the new project and run:

```bash
zig init --minimal
```

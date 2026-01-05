const std = @import("std");

const hello = @import("hello");
const world = @import("world");

pub fn main() !void {
    // Prints to stderr, ignoring potential errors.
    std.debug.print("(1 + 2) * 3 = {}\n", .{world.mul(hello.add(1, 2), 3)});
    try hello.bufferedPrint();
}

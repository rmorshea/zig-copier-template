const std = @import("std");

pub fn mul(a: i32, b: i32) i32 {
    return a * b;
}

test "basic mul functionality" {
    try std.testing.expect(mul(3, 7) == 21);
}

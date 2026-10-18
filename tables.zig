pub const FEAT: i64 = 90046;
pub const PINE_MAX_K: u32 = 5592405;
pub const FALLEN_MAX_K: u32 = 209715;
pub const Tree = struct { x: i32, z: i32, kind: u8, p: [5]u32 };
pub const TREES = [_]Tree{
    .{ .x = -108, .z = 507, .kind = 1, .p = .{ 7, 1, 2, 0, 1 } },
    .{ .x = -106, .z = 508, .kind = 1, .p = .{ 6, 1, 2, 0, 0 } },
    .{ .x = -96, .z = 504, .kind = 1, .p = .{ 6, 2, 3, 1, 0 } },
    .{ .x = -100, .z = 514, .kind = 0, .p = .{ 10, 4, 5, 0, 0 } },
    .{ .x = -113, .z = 502, .kind = 0, .p = .{ 7, 3, 4, 0, 0 } },
    .{ .x = -95, .z = 518, .kind = 0, .p = .{ 8, 3, 6, 0, 0 } },
};

const std = @import("std");
const stage_a = @import("stage_a.zig");
const Opts = @import("cli.zig").Opts;
const no_end = @import("cli.zig").no_end;

const Survivors = struct {
    got: std.ArrayList(u64) = .empty,
    gpa: std.mem.Allocator,
    pub fn survivor(self: *Survivors, s1: u64) void {
        self.got.append(self.gpa, s1) catch @panic("oom");
    }
};

pub fn checkA(gpa: std.mem.Allocator, o: Opts) !void {
    if (o.end == no_end) return error.BadRange;
    var c: Survivors = .{ .gpa = gpa };
    defer c.got.deinit(gpa);
    inline for (.{ 2, 4, 8, 16, 32, 64 }) |l| if (l == o.lanes) stage_a.Scan(l).run(o.start, o.end, o.omax, &c);
    var bad: usize = 0;
    var k: usize = 0;
    var s1 = o.start;
    while (s1 < o.end) : (s1 += 1) {
        const want = stage_a.survivesScalar(s1, o.omax);
        const have = k < c.got.items.len and c.got.items[k] == s1;
        if (have) k += 1;
        bad += @intFromBool(want != have);
    }
    std.debug.print("check-a omax {d} lanes {d}: {d} seeds {d} surv {d} bad\n", .{ o.omax, o.lanes, o.end - o.start, c.got.items.len, bad });
    if (bad != 0) return error.Mismatch;
}

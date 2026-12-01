const std = @import("std");
const T = @import("tables");
const rng = @import("rng.zig");
const stage_a = @import("stage_a.zig");
const stage_c = @import("stage_c.zig");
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

pub fn checkC(o: Opts) !void {
    if (o.end == no_end) return error.BadRange;
    const L = stage_c.BATCH;
    const min_score: u32 = if (o.min_bits) |b| stage_c.fromBits(b) else T.MIN_SCORE;
    var bad: usize = 0;
    var seen_hits: usize = 0;
    var s1 = o.start;
    while (s1 < o.end) : (s1 += L) {
        var ws: [L]u64 = undefined;
        for (&ws, 0..) |*w, i| w.* = rng.worldSeed(@min(s1 + i, o.end - 1));
        const got = stage_c.Batch(L).score(ws, min_score);
        for (got, ws) |g, w| {
            const want = stage_c.score(w, min_score);
            bad += @intFromBool(g.mask != want.mask or g.score != want.score);
            seen_hits += @intFromBool(want.mask != 0);
        }
    }
    std.debug.print("check-c min_score {d}: {d} seeds {d} w/ trees {d} bad\n", .{ min_score, o.end - o.start, seen_hits, bad });
    if (bad != 0) return error.Mismatch;
}

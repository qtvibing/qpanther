const std = @import("std");
const T = @import("tables");
const stage_c = @import("stage_c.zig");
const report = @import("report.zig");
const cli = @import("cli.zig");

const UNIT: u64 = 1 << 22;
const SPACE: u64 = 1 << 32;

const Shared = struct {
    start: u64,
    end: u64,
    n_units: u64,
    next_unit: std.atomic.Value(u64) = .init(0),
    hits: std.atomic.Value(u64) = .init(0),
};

fn world(i: u64) u64 {
    return i;
}

fn worker(sh: *Shared) void {
    var hits: u64 = 0;
    while (true) {
        const u = sh.next_unit.fetchAdd(1, .monotonic);
        if (u >= sh.n_units) break;
        const lo = sh.start + u * UNIT;
        const hi = @min(lo + UNIT, sh.end);
        var i = lo;
        while (i < hi) : (i += 1) {
            const s = stage_c.score(world(i), T.MIN_SCORE);
            if (s.score < T.MIN_SCORE) continue;
            hits += 1;
            var buf: [512]u8 = undefined;
            var wr = std.Io.Writer.fixed(&buf);
            report.writeScore(&wr, s) catch {};
            std.debug.print("HIT seed={d} {s}\n", .{ @as(i64, @bitCast(world(i))), wr.buffered() });
        }
    }
    _ = sh.hits.fetchAdd(hits, .monotonic);
}

pub fn run(gpa: std.mem.Allocator, o: cli.Opts) !void {
    const end = if (o.end == cli.no_end) SPACE else o.end;
    if (end > SPACE or o.start >= end) return error.BadRange;
    var sh: Shared = .{ .start = o.start, .end = end, .n_units = (end - o.start + UNIT - 1) / UNIT };
    const threads = try gpa.alloc(std.Thread, o.threads);
    defer gpa.free(threads);
    for (threads) |*t| t.* = try std.Thread.spawn(.{}, worker, .{&sh});
    for (threads) |t| t.join();
    std.debug.print("done: {d} seeds, {d} hits\n", .{ end - o.start, sh.hits.load(.monotonic) });
}

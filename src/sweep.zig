const std = @import("std");
const T = @import("tables");
const stage_c = @import("stage_c.zig");
const report = @import("report.zig");
const cli = @import("cli.zig");
const Opts = cli.Opts;

const L = stage_c.BATCH;
const UNIT: u64 = 1 << 22;
const SPACE: u64 = 1 << 32;

const Shared = struct {
    start: u64,
    end: u64,
    min_score: u32,
    n_units: u64,
    next_unit: std.atomic.Value(u64) = .init(0),
    units_done: std.atomic.Value(u64) = .init(0),
    hits: std.atomic.Value(u64) = .init(0),
};

fn world(i: u64) u64 {
    return @bitCast(@as(i64, @as(i32, @bitCast(@as(u32, @truncate(i))))));
}

fn printHit(w: u64, s: stage_c.Score) void {
    var buf: [512]u8 = undefined;
    var wr = std.Io.Writer.fixed(&buf);
    report.writeScore(&wr, s) catch {};
    std.debug.print("HIT seed={d} {s}\n", .{ @as(i64, @bitCast(w)), wr.buffered() });
}

fn worker(sh: *Shared) void {
    var hits: u64 = 0;
    while (true) {
        const u = sh.next_unit.fetchAdd(1, .monotonic);
        if (u >= sh.n_units) break;
        const lo = sh.start + u * UNIT;
        const hi = @min(lo + UNIT, sh.end);
        var i = lo;
        while (i < hi) : (i += L) {
            const n = @min(L, hi - i);
            var ws: [L]u64 = undefined;
            for (&ws, 0..) |*w, k| w.* = world(i + @min(k, n - 1));
            const res = stage_c.Batch(L).score(ws, sh.min_score);
            for (res[0..n], ws[0..n]) |s, w| if (s.score >= sh.min_score) {
                hits += 1;
                printHit(w, s);
            };
        }
        const d = sh.units_done.fetchAdd(1, .monotonic) + 1;
        if (d % 64 == 0 or d == sh.n_units) std.debug.print("progress {d}/{d} units\n", .{ d, sh.n_units });
    }
    _ = sh.hits.fetchAdd(hits, .monotonic);
}

pub fn run(gpa: std.mem.Allocator, o: Opts) !void {
    const end = if (o.end == cli.no_end) SPACE else o.end;
    if (end > SPACE) return error.BadRange;
    if (o.start >= end) return error.BadRange;
    const min_score: u32 = if (o.min_bits) |b| stage_c.fromBits(b) else T.MIN_SCORE;
    var sh: Shared = .{ .start = o.start, .end = end, .min_score = min_score, .n_units = (end - o.start + UNIT - 1) / UNIT };
    const threads = try gpa.alloc(std.Thread, o.threads);
    defer gpa.free(threads);
    for (threads) |*t| t.* = try std.Thread.spawn(.{}, worker, .{&sh});
    for (threads) |t| t.join();
    std.debug.print("done: {d} seeds, {d} hits >= {d:.1} bits\n", .{ end - o.start, sh.hits.load(.monotonic), stage_c.toBits(min_score) });
}

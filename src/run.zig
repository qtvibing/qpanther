const std = @import("std");
const T = @import("tables");
const stage_a = @import("stage_a.zig");
const stage_c = @import("stage_c.zig");
const cli = @import("cli.zig");

const Io = std.Io;

const Shared = struct {
    opts: cli.Opts,
    n_units: u64,
    done: []std.atomic.Value(u8),
    next_unit: std.atomic.Value(u64) = .init(0),
};

fn worker(sh: *Shared) void {
    const o = sh.opts;
    const unit: u64 = @as(u64, 1) << o.unit_log2;
    while (true) {
        const u = sh.next_unit.fetchAdd(1, .monotonic);
        if (u >= sh.n_units) return;
        const lo = o.start + u * unit;
        const hi = @min(lo + unit, o.end);
        var s1 = lo;
        while (s1 < hi) : (s1 += 1) {
            if (!stage_a.survives(s1, o.omax)) continue;
            const n = stage_c.score(s1);
            if (n >= T.MIN_SCORE) std.debug.print("{x} {d:.1}\n", .{ s1, @as(f64, @floatFromInt(n)) / 16.0 });
        }
        sh.done[u].store(1, .release);
    }
}

pub fn run(io: Io, gpa: std.mem.Allocator, opts_in: cli.Opts) !void {
    var o = opts_in;
    if (o.end == cli.no_end) o.end = 1 << 48;
    const saved = Io.Dir.cwd().readFileAlloc(io, "progress.txt", gpa, .limited(64)) catch |e| switch (e) {
        error.FileNotFound => null,
        else => return e,
    };
    if (saved) |text| {
        const at = try std.fmt.parseInt(u64, std.mem.trim(u8, text, "\n"), 0);
        if (at > o.start) o.start = at;
        std.debug.print("resuming at {d}\n", .{o.start});
    }
    if (o.start >= o.end) {
        std.debug.print("nothing to do\n", .{});
        return;
    }
    const unit: u64 = @as(u64, 1) << o.unit_log2;
    const n_units = (o.end - o.start + unit - 1) / unit;
    const done = try gpa.alloc(std.atomic.Value(u8), n_units);
    defer gpa.free(done);
    for (done) |*d| d.* = .init(0);
    var sh: Shared = .{ .opts = o, .n_units = n_units, .done = done };

    const threads = try gpa.alloc(std.Thread, o.threads);
    defer gpa.free(threads);
    for (threads) |*t| t.* = try std.Thread.spawn(.{}, worker, .{&sh});
    var frontier: u64 = 0;
    while (true) {
        io.sleep(.fromMilliseconds(200), .awake) catch {};
        while (frontier < n_units and done[frontier].load(.acquire) == 1) frontier += 1;
        if (frontier == n_units) break;
        var buf: [32]u8 = undefined;
        const text = try std.fmt.bufPrint(&buf, "{d}\n", .{o.start + frontier * unit});
        try Io.Dir.cwd().writeFile(io, .{ .sub_path = "progress.txt", .data = text });
    }
    for (threads) |t| t.join();
    var buf: [32]u8 = undefined;
    const text = try std.fmt.bufPrint(&buf, "{d}\n", .{o.end});
    try Io.Dir.cwd().writeFile(io, .{ .sub_path = "progress.txt", .data = text });
    std.debug.print("done {d} seeds\n", .{o.end - o.start});
}

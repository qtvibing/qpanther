const std = @import("std");
const T = @import("tables");
const stage_a = @import("stage_a.zig");
const stage_c = @import("stage_c.zig");

const UNIT: u64 = 1 << 20;

const Shared = struct {
    lo: u64,
    hi: u64,
    omax: u32,
    next: std.atomic.Value(u64) = .init(0),
    done: []std.atomic.Value(u8),
};

fn worker(sh: *Shared) void {
    while (true) {
        const u = sh.next.fetchAdd(1, .monotonic);
        const a = sh.lo + u * UNIT;
        if (a >= sh.hi) return;
        const b = @min(a + UNIT, sh.hi);
        var s1 = a;
        while (s1 < b) : (s1 += 1) {
            if (!stage_a.survives(s1, sh.omax)) continue;
            const n = stage_c.score(s1);
            if (n >= T.MIN_SCORE) std.debug.print("{x} {d:.1}\n", .{ s1, @as(f64, @floatFromInt(n)) / 16.0 });
        }
        sh.done[u].store(1, .release);
    }
}

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    var lo = try std.fmt.parseInt(u64, args[1], 0);
    const saved = std.Io.Dir.cwd().readFileAlloc(init.io, "progress.txt", init.gpa, .limited(64)) catch |e| switch (e) {
        error.FileNotFound => null,
        else => return e,
    };
    if (saved) |text| {
        const at = try std.fmt.parseInt(u64, std.mem.trim(u8, text, "\n"), 0);
        if (at > lo) lo = at;
        std.debug.print("resuming at {d}\n", .{lo});
    }
    const hi = try std.fmt.parseInt(u64, args[2], 0);
    if (lo >= hi) {
        std.debug.print("nothing to do\n", .{});
        return;
    }
    const n_units = (hi - lo + UNIT - 1) / UNIT;
    const done = try init.gpa.alloc(std.atomic.Value(u8), n_units);
    for (done) |*d| d.* = .init(0);
    var sh: Shared = .{
        .lo = lo,
        .hi = hi,
        .omax = try std.fmt.parseInt(u32, args[3], 0),
        .done = done,
    };
    const n = try std.fmt.parseInt(usize, args[4], 0);
    const ts = try init.gpa.alloc(std.Thread, n);
    for (ts) |*t| t.* = try std.Thread.spawn(.{}, worker, .{&sh});
    var frontier: u64 = 0;
    while (true) {
        init.io.sleep(.fromMilliseconds(200), .awake) catch {};
        while (frontier < n_units and done[frontier].load(.acquire) == 1) frontier += 1;
        if (frontier == n_units) break;
        var buf: [32]u8 = undefined;
        const text = try std.fmt.bufPrint(&buf, "{d}\n", .{lo + frontier * UNIT});
        try std.Io.Dir.cwd().writeFile(init.io, .{ .sub_path = "progress.txt", .data = text });
    }
    for (ts) |t| t.join();
    var buf: [32]u8 = undefined;
    const text = try std.fmt.bufPrint(&buf, "{d}\n", .{hi});
    try std.Io.Dir.cwd().writeFile(init.io, .{ .sub_path = "progress.txt", .data = text });
    std.debug.print("done {d} seeds\n", .{hi - lo});
}

const std = @import("std");
const T = @import("tables");
const rng = @import("rng.zig");
const stage_a = @import("stage_a.zig");
const stage_c = @import("stage_c.zig");
const progress = @import("progress.zig");
const Reporter = @import("report.zig").Reporter;
const cli = @import("cli.zig");

const Io = std.Io;

const Shared = struct {
    opts: cli.Opts,
    reporter: *Reporter,
    n_units: u64,
    done: []std.atomic.Value(u8),
    next_unit: std.atomic.Value(u64) = .init(0),
};

const Sink = struct {
    sh: *Shared,

    pub fn survivor(self: *Sink, s1: u64) void {
        const s = stage_c.score(rng.worldSeed(s1), T.MIN_SCORE);
        if (s.score >= T.MIN_SCORE) self.sh.reporter.report(s1, rng.worldSeed(s1), s);
    }
};

fn worker(sh: *Shared) void {
    switch (sh.opts.lanes) {
        inline 2, 4, 8, 16, 32, 64 => |l| scanUnits(l, sh),
        else => unreachable,
    }
}

fn scanUnits(comptime L: usize, sh: *Shared) void {
    const o = sh.opts;
    const unit: u64 = @as(u64, 1) << o.unit_log2;
    var sink: Sink = .{ .sh = sh };
    while (true) {
        const u = sh.next_unit.fetchAdd(1, .monotonic);
        if (u >= sh.n_units) return;
        const lo = o.start + u * unit;
        const hi = @min(lo + unit, o.end);
        stage_a.Scan(L).run(lo, hi, o.omax, &sink);
        sh.done[u].store(1, .release);
    }
}

pub fn run(io: Io, gpa: std.mem.Allocator, opts_in: cli.Opts) !void {
    var o = opts_in;
    if (o.end == cli.no_end) o.end = 1 << 48;
    var pbuf: [512]u8 = undefined;
    const progress_path = try std.fmt.bufPrint(&pbuf, "{s}.progress", .{o.out});
    if (try progress.load(io, gpa, progress_path, o.omax)) |resume_at| {
        if (resume_at > o.start) o.start = resume_at;
        std.debug.print("resuming at s1 {x}\n", .{o.start});
    }
    if (o.start >= o.end) {
        std.debug.print("nothing to do\n", .{});
        return;
    }
    const unit: u64 = @as(u64, 1) << o.unit_log2;
    const n_units = (o.end - o.start + unit - 1) / unit;

    const file = try Io.Dir.cwd().createFile(io, o.out, .{ .truncate = false });
    defer file.close(io);
    var reporter: Reporter = .{ .io = io, .file = file, .offset = try file.length(io) };
    const done = try gpa.alloc(std.atomic.Value(u8), n_units);
    defer gpa.free(done);
    for (done) |*d| d.* = .init(0);
    var sh: Shared = .{ .opts = o, .reporter = &reporter, .n_units = n_units, .done = done };

    const threads = try gpa.alloc(std.Thread, o.threads);
    defer gpa.free(threads);
    for (threads) |*t| t.* = try std.Thread.spawn(.{}, worker, .{&sh});
    var frontier: u64 = 0;
    while (true) {
        io.sleep(.fromMilliseconds(200), .awake) catch {};
        while (frontier < n_units and done[frontier].load(.acquire) == 1) frontier += 1;
        if (frontier == n_units) break;
        try progress.save(io, progress_path, o.start + frontier * unit, o.omax);
    }
    for (threads) |t| t.join();
    try progress.save(io, progress_path, o.end, o.omax);
    std.debug.print("done {d} seeds\n", .{o.end - o.start});
}

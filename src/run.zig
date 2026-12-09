const std = @import("std");
const T = @import("tables");
const rng = @import("rng.zig");
const stage_a = @import("stage_a.zig");
const stage_c = @import("stage_c.zig");
const progress = @import("progress.zig");
const Reporter = @import("report.zig").Reporter;
const cli = @import("cli.zig");
const Opts = cli.Opts;

const Io = std.Io;

const C_LANES = stage_c.BATCH;
const S1_SPACE: u64 = 1 << 48;

fn nowNs(io: Io) u64 {
    return @intCast(Io.Clock.awake.now(io).nanoseconds);
}

const Shared = struct {
    io: Io,
    opts: Opts,
    reporter: *Reporter,
    n_units: u64,
    done: []std.atomic.Value(u8),
    next_unit: std.atomic.Value(u64) = .init(0),
    seeds: std.atomic.Value(u64) = .init(0),
    surv: std.atomic.Value(u64) = .init(0),
    hits: std.atomic.Value(u64) = .init(0),
    c_ns: std.atomic.Value(u64) = .init(0),
    busy_ns: std.atomic.Value(u64) = .init(0),
};

const Sink = struct {
    sh: *Shared,
    buf: [C_LANES]u64 = undefined,
    n: usize = 0,
    batches: u64 = 0,
    surv: u64 = 0,
    hits: u64 = 0,
    c_ns: u64 = 0,

    pub fn survivor(self: *Sink, s1: u64) void {
        self.buf[self.n] = s1;
        self.n += 1;
        self.surv += 1;
        if (self.n == C_LANES) self.flush();
    }

    // trying to avoid losing the buffer if it crashes
    pub fn flush(self: *Sink) void {
        if (self.n == 0) return;
        var ws: [C_LANES]u64 = undefined;
        for (&ws, 0..) |*w, i| w.* = rng.worldSeed(self.buf[if (i < self.n) i else 0]);
        const sample = self.batches & 63 == 0;
        const t0 = if (sample) nowNs(self.sh.io) else 0;
        const res = stage_c.Batch(C_LANES).score(ws, T.MIN_SCORE);
        if (sample) self.c_ns += (nowNs(self.sh.io) - t0) * 64;
        self.batches += 1;
        for (res[0..self.n], 0..) |s, i| {
            if (s.score < T.MIN_SCORE) continue;
            self.hits += 1;
            self.sh.reporter.report(self.buf[i], ws[i], s);
        }
        self.n = 0;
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
    const t_begin = nowNs(sh.io);
    while (true) {
        const u = sh.next_unit.fetchAdd(1, .monotonic);
        if (u >= sh.n_units) break;
        const lo = o.start + u * unit;
        const hi = @min(lo + unit, o.end);
        stage_a.Scan(L).run(lo, hi, o.omax, &sink);
        sink.flush();
        _ = sh.seeds.fetchAdd(hi - lo, .monotonic);
        sh.done[u].store(1, .release);
    }
    _ = sh.surv.fetchAdd(sink.surv, .monotonic);
    _ = sh.hits.fetchAdd(sink.hits, .monotonic);
    _ = sh.c_ns.fetchAdd(sink.c_ns, .monotonic);
    _ = sh.busy_ns.fetchAdd(nowNs(sh.io) - t_begin, .monotonic);
}

pub fn run(io: Io, gpa: std.mem.Allocator, opts_in: Opts) !void {
    var o = opts_in;
    if (o.end == cli.no_end) o.end = S1_SPACE;
    if (o.end > S1_SPACE) return error.BadRange;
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
    var sh: Shared = .{ .io = io, .opts = o, .reporter = &reporter, .n_units = n_units, .done = done };

    const threads = try gpa.alloc(std.Thread, o.threads);
    defer gpa.free(threads);
    const t0 = nowNs(io);
    for (threads) |*t| t.* = try std.Thread.spawn(.{}, worker, .{&sh});

    var frontier: u64 = 0;
    var last_save: u64 = t0;
    while (true) {
        io.sleep(.fromMilliseconds(20), .awake) catch {};
        while (frontier < n_units and done[frontier].load(.acquire) == 1) frontier += 1;
        const now = nowNs(io);
        if (frontier == n_units) break;
        if (now - last_save >= 2_000_000_000) {
            last_save = now;
            try progress.save(io, progress_path, o.start + frontier * unit, o.omax);
            const el = @as(f64, @floatFromInt(now - t0)) * 1e-9;
            const seeds: f64 = @floatFromInt(sh.seeds.load(.monotonic));
            std.debug.print("\rs1 {x} {d:.3}% {d:.1} Mseeds/s", .{ o.start + frontier * unit, 100.0 * @as(f64, @floatFromInt(frontier)) / @as(f64, @floatFromInt(n_units)), seeds / el * 1e-6 });
        }
    }
    for (threads) |t| t.join();
    try progress.save(io, progress_path, o.end, o.omax);

    const el = @as(f64, @floatFromInt(nowNs(io) - t0)) * 1e-9;
    const seeds: f64 = @floatFromInt(sh.seeds.load(.monotonic));
    const surv: f64 = @floatFromInt(sh.surv.load(.monotonic));
    const busy = @as(f64, @floatFromInt(sh.busy_ns.load(.monotonic))) * 1e-9;
    const c_s = @as(f64, @floatFromInt(sh.c_ns.load(.monotonic))) * 1e-9;
    std.debug.print(
        \\
        \\done omax {d} lanes {d} threads {d}: {d:.0} seeds in {d:.2} s
        \\total {d:.2} Mseeds/s, per thread {d:.2} Mseeds/s (a+b+c), stage A+B only {d:.2} Mseeds/s per thread
        \\survivors {d:.0} (1 in {d:.0}), stage C {d:.2} us each ({d:.1}% of thread time), found {d}
        \\
    , .{
        o.omax,                    o.lanes,             o.threads,                   seeds, el,
        seeds / el * 1e-6,         seeds / busy * 1e-6, seeds / (busy - c_s) * 1e-6, surv,  seeds / @max(surv, 1),
        c_s / @max(surv, 1) * 1e6, 100.0 * c_s / busy,  sh.hits.load(.monotonic),
    });
}

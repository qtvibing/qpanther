const std = @import("std");
const T = @import("tables.zig");

const M48: u64 = (1 << 48) - 1;
const LCG_M: u64 = 0x5DEECE66D;

fn mix13(z0: u64) u64 {
    var z = (z0 ^ (z0 >> 30)) *% 0xBF58476D1CE4E5B9;
    z = (z ^ (z >> 27)) *% 0x94D049BB133111EB;
    return z ^ (z >> 31);
}

const X = struct {
    lo: u64,
    hi: u64,

    fn init(seed: u64) X {
        const l = seed ^ 0x6A09E667F3BCC909;
        return .{ .lo = mix13(l), .hi = mix13(l +% 0x9E3779B97F4A7C15) };
    }

    fn next(s: *X) u64 {
        const s0 = s.lo;
        var s1 = s.hi;
        const r = std.math.rotl(u64, s0 +% s1, 17) +% s0;
        s1 ^= s0;
        s.lo = std.math.rotl(u64, s0, 49) ^ s1 ^ (s1 << 21);
        s.hi = std.math.rotl(u64, s1, 28);
        return r;
    }

    fn nextInt(s: *X, n: u32) u32 {
        if (n & (n - 1) == 0) return @intCast((@as(u64, n) * (s.next() >> 33)) >> 31);
        while (true) {
            const bits: u32 = @intCast(s.next() >> 33);
            const val = bits % n;
            if (@as(u64, bits) - val + (n - 1) < (1 << 31)) return val;
        }
    }

    fn jlong(s: *X) u64 {
        const a = s.next() >> 32;
        const b: i64 = @as(i32, @bitCast(@as(u32, @truncate(s.next() >> 32))));
        return (a << 32) +% @as(u64, @bitCast(b));
    }
};

fn worldSeed(s1: u64) u64 {
    const s2 = (s1 *% LCG_M +% 0xB) & M48;
    const b: i64 = @as(i32, @bitCast(@as(u32, @truncate(s2 >> 16))));
    return (((s1 >> 16) & 0xFFFFFFFF) << 32) +% @as(u64, @bitCast(b));
}

fn chunkRng(w: u64, bx: i64, bz: i64) X {
    var x = X.init(w);
    const xs = x.jlong() | 1;
    const zs = x.jlong() | 1;
    const dec = (@as(u64, @bitCast(bx)) *% xs +% @as(u64, @bitCast(bz)) *% zs) ^ w;
    return X.init(dec +% @as(u64, @bitCast(T.FEAT)));
}

const Decoded = struct { kind: u8, p: [5]u32 };

fn decode(r: *X) Decoded {
    if (r.next() >> 40 <= T.PINE_MAX_K) {
        const h = 6 + r.nextInt(5);
        _ = r.nextInt(1);
        const fh = 3 + r.nextInt(2);
        const rad = 1 + r.nextInt(h - fh + 1);
        return .{ .kind = 0, .p = .{ h, fh, rad, 0, 0 } };
    }
    if (r.next() >> 40 <= T.FALLEN_MAX_K) return .{ .kind = 2, .p = .{ 0, 0, 0, 0, 0 } };
    var h = 5 + r.nextInt(3);
    h += r.nextInt(2);
    const fhd = 1 + r.nextInt(2);
    const rad = 2 + r.nextInt(2);
    const off = r.nextInt(3);
    const s = r.nextInt(2);
    return .{ .kind = 1, .p = .{ h, fhd, rad, off, s } };
}

fn score(s1: u64) u32 {
    const w = worldSeed(s1);
    var mask: u32 = 0;
    var sc: u32 = 0;
    for (&T.CHUNKS) |*c| {
        var r = chunkRng(w, c.bx, c.bz);
        _ = r.next();
        var prev: u32 = @intCast(r.next() >> 60);
        var o: u32 = 0;
        while (o < T.MAXOFF) : (o += 1) {
            const cur: u32 = @intCast(r.next() >> 60);
            const key = (prev << 4) | cur;
            prev = cur;
            if (c.key_len[key] == 0) continue;
            var d = r;
            const dec = decode(&d);
            for (c.ents[c.key_off[key]..][0..c.key_len[key]]) |e| {
                const bit = @as(u32, 1) << @intCast(e.tree);
                if (mask & bit == 0 and dec.kind == e.kind and std.mem.eql(u32, &dec.p, &e.p)) {
                    mask |= bit;
                    sc += T.WEIGHT[e.tree];
                }
            }
        }
        var add = c.later;
        var ov = mask & c.later_mask;
        while (ov != 0) : (ov &= ov - 1) add -= T.WEIGHT[@ctz(ov)];
        if (sc + add < T.MIN_SCORE) break;
    }
    return sc;
}

fn stageA(s1: u64, omax: u32) bool {
    var r = chunkRng(worldSeed(s1), T.SCAN_BX, T.SCAN_BZ);
    _ = r.next();
    var prev: u32 = @intCast(r.next() >> 60);
    var o: u32 = 0;
    while (o < omax) : (o += 1) {
        const cur: u32 = @intCast(r.next() >> 60);
        const key = (prev << 4) | cur;
        prev = cur;
        if ((T.LUT[key >> 5] >> @intCast(key & 31)) & 1 != 0) return true;
    }
    return false;
}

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
            if (!stageA(s1, sh.omax)) continue;
            const n = score(s1);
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

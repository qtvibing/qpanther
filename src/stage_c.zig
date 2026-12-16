const T = @import("tables");
const rng = @import("rng.zig");
const simd = @import("simd.zig");

pub const Score = struct { mask: u32, score: u32 };

pub const BATCH = 16;

pub fn fromBits(b: f64) u32 {
    return @intFromFloat(@round(b * 16));
}

pub fn toBits(sc: u32) f64 {
    return @as(f64, @floatFromInt(sc)) / 16.0;
}

fn credit(c: *const T.Chunk, key: u32, d: rng.X, s: *Score) void {
    const ents = c.ents[c.key_off[key]..][0..c.key_len[key]];
    var any: [6]u32 = @splat(0);
    for (ents) |e| for (&any, e.bits) |*a, b| {
        a.* |= b;
    };
    if (!rng.inBitmap(d, &any)) return;
    var r = d;
    const t = rng.decode(&r);
    for (ents) |e| {
        const bit = @as(u32, 1) << @intCast(e.tree);
        if (s.mask & bit == 0 and rng.shapeBit(&e.bits, t)) {
            s.mask |= bit;
            s.score += T.WEIGHT[e.tree];
        }
    }
}

fn hopeless(c: *const T.Chunk, s: Score, min_score: u32) bool {
    var add = c.later;
    var overlap = s.mask & c.later_mask;
    while (overlap != 0) : (overlap &= overlap - 1) add -= T.WEIGHT[@ctz(overlap)];
    return s.score + add < min_score;
}

pub fn score(w: u64, min_score: u32) Score {
    const sc = rng.scales(w);
    var s: Score = .{ .mask = 0, .score = 0 };
    for (&T.CHUNKS) |*c| {
        var r = rng.chunkRng(w, sc, c.bx, c.bz);
        _ = r.next();
        var prev: u32 = @intCast(r.next() >> 60);
        var o: u32 = 1;
        while (o <= T.MAXOFF) : (o += 1) {
            const cur: u32 = @intCast(r.next() >> 60);
            const key = (prev << 4) | cur;
            prev = cur;
            if (c.key_len[key] != 0 and o != 2) credit(c, key, r, &s);
        }
        if (hopeless(c, s, min_score)) break;
    }
    return s;
}

fn keyLut(comptime c: T.Chunk) [4]u64 {
    @setEvalBranchQuota(10_000);
    var w: [4]u64 = @splat(0);
    for (c.key_len, 0..) |n, k| if (n != 0) {
        w[k / 64] |= @as(u64, 1) << @intCast(k % 64);
    };
    return w;
}

pub fn Batch(comptime L: usize) type {
    return struct {
        const S = simd.Vec(L);

        pub fn score(ws: [L]u64, min_score: u32) [L]Score {
            const w: S.V = ws;
            const sc = S.scales(w);
            var out: [L]Score = @splat(.{ .mask = 0, .score = 0 });
            var alive: S.Mask = ~@as(S.Mask, 0);
            inline for (&T.CHUNKS) |*c| if (alive != 0) {
                const lut = comptime keyLut(c.*);
                var r = S.chunkRng(w, sc, c.bx, c.bz);
                _ = r.next();
                var prev = S.shr(r.next(), 60);
                var o: u32 = 1;
                while (o <= T.MAXOFF) : (o += 1) {
                    const cur = S.shr(r.next(), 60);
                    if (o != 2) {
                        const key = S.shl(prev, 4) | cur;
                        var m = S.keyHits(key, lut) & alive;
                        if (m != 0) {
                            const keys: [L]u64 = key;
                            while (m != 0) : (m &= m - 1) {
                                const i = @ctz(m);
                                credit(c, @intCast(keys[i]), r.lane(i), &out[i]);
                            }
                        }
                    }
                    prev = cur;
                }
                var lanes = alive;
                while (lanes != 0) : (lanes &= lanes - 1) {
                    const i = @ctz(lanes);
                    if (hopeless(c, out[i], min_score)) alive &= ~(@as(S.Mask, 1) << @intCast(i));
                }
            };
            return out;
        }
    };
}

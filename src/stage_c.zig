const std = @import("std");
const T = @import("tables");
const rng = @import("rng.zig");

pub const Score = struct { mask: u32, score: u32 };

pub fn toBits(sc: u32) f64 {
    return @as(f64, @floatFromInt(sc)) / 16.0;
}

pub fn score(s1: u64) Score {
    const w = rng.worldSeed(s1);
    var mask: u32 = 0;
    var sc: u32 = 0;
    for (&T.CHUNKS) |*c| {
        var r = rng.chunkRng(w, c.bx, c.bz);
        _ = r.next();
        var prev: u32 = @intCast(r.next() >> 60);
        var o: u32 = 0;
        while (o < T.MAXOFF) : (o += 1) {
            const cur: u32 = @intCast(r.next() >> 60);
            const key = (prev << 4) | cur;
            prev = cur;
            if (c.key_len[key] == 0) continue;
            var d = r;
            const dec = rng.decode(&d);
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
    return .{ .mask = mask, .score = sc };
}

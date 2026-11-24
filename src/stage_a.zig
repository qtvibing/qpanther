const T = @import("tables");
const rng = @import("rng.zig");
const simd = @import("simd.zig");

pub fn survivesScalar(s1: u64, omax: u32) bool {
    var r = rng.chunkRng(rng.worldSeed(s1), T.SCAN_BX, T.SCAN_BZ);
    _ = r.next();
    var prev: u32 = @intCast(r.next() >> 60);
    var o: u32 = 0;
    while (o < omax) : (o += 1) {
        const cur: u32 = @intCast(r.next() >> 60);
        const key = (prev << 4) | cur;
        prev = cur;
        if ((T.LUT_A[key >> 5] >> @intCast(key & 31)) & 1 != 0 and rng.inBitmap(r, &T.SHAPES_AB[T.SLOT_AB[key]])) return true;
    }
    return false;
}

const lut = blk: {
    var w: [4]u64 = undefined;
    for (&w, 0..) |*x, i| x.* = @as(u64, T.LUT_A[2 * i]) | @as(u64, T.LUT_A[2 * i + 1]) << 32;
    break :blk w;
};

pub fn Scan(comptime L: usize) type {
    return struct {
        const S = simd.Vec(L);

        fn block(s1v: S.V, s2v: S.V, omax: u32) S.Mask {
            const w_lo = S.shr(s2v, 16) & S.splat(0xFFFFFFFF);
            const w_hi = (S.shr(s1v, 16) & S.splat(0xFFFFFFFF)) -% S.shr(w_lo, 31);
            const w = S.shl(w_hi, 32) | w_lo;
            var r = S.chunkRng(w, S.scales(w), T.SCAN_BX, T.SCAN_BZ);
            _ = r.next();
            var prev = S.shr(r.next(), 60);
            var surv: S.Mask = 0;
            var o: u32 = 0;
            while (o < omax) : (o += 1) {
                const cur = S.shr(r.next(), 60);
                const key = S.shl(prev, 4) | cur;
                prev = cur;
                var m = S.keyHits(key, lut) & ~surv;
                if (m != 0) {
                    const keys: [L]u64 = key;
                    while (m != 0) : (m &= m - 1) {
                        const i = @ctz(m);
                        const k: usize = @intCast(keys[i]);
                        if (T.CLS_AB[k] != 3) {
                            var d = r.lane(i);
                            const pine = d.next() >> 40 <= T.PINE_MAX_K;
                            if (T.CLS_AB[k] & @as(u8, if (pine) 1 else 2) == 0) continue;
                        }
                        if (rng.inBitmap(r.lane(i), &T.SHAPES_AB[T.SLOT_AB[k]])) surv |= @as(S.Mask, 1) << @intCast(i);
                    }
                }
            }
            return surv;
        }

        pub fn run(start: u64, end: u64, omax: u32, sink: anytype) void {
            var s1 = start;
            if (end - start >= L) {
                var iota: [L]u64 = undefined;
                for (&iota, 0..) |*x, i| x.* = i;
                var s1v = S.splat(start) +% @as(S.V, iota);
                var s2v = (s1v *% S.splat(rng.LCG_M) +% S.splat(0xB)) & S.splat(rng.M48);
                const step_s1 = S.splat(L);
                const step_s2 = S.splat(rng.LCG_M *% L);
                while (s1 + L <= end) : (s1 += L) {
                    var m = block(s1v, s2v, omax);
                    while (m != 0) : (m &= m - 1) sink.survivor(s1 + @ctz(m));
                    s1v +%= step_s1;
                    s2v +%= step_s2;
                }
            }
            while (s1 < end) : (s1 += 1) if (survivesScalar(s1, omax)) sink.survivor(s1);
        }
    };
}

const std = @import("std");
const T = @import("tables");

pub const M48: u64 = (1 << 48) - 1;
pub const LCG_M: u64 = 0x5DEECE66D;

pub fn mix13(z0: u64) u64 {
    var z = (z0 ^ (z0 >> 30)) *% 0xBF58476D1CE4E5B9;
    z = (z ^ (z >> 27)) *% 0x94D049BB133111EB;
    return z ^ (z >> 31);
}

pub const X = struct {
    lo: u64,
    hi: u64,

    pub fn init(seed: u64) X {
        const l = seed ^ 0x6A09E667F3BCC909;
        return .{ .lo = mix13(l), .hi = mix13(l +% 0x9E3779B97F4A7C15) };
    }

    pub inline fn next(s: *X) u64 {
        const s0 = s.lo;
        var s1 = s.hi;
        const r = std.math.rotl(u64, s0 +% s1, 17) +% s0;
        s1 ^= s0;
        s.lo = std.math.rotl(u64, s0, 49) ^ s1 ^ (s1 << 21);
        s.hi = std.math.rotl(u64, s1, 28);
        return r;
    }

    // inline so const n turns % into a multiply
    pub inline fn nextInt(s: *X, n: u32) u32 {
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

pub fn worldSeed(s1: u64) u64 {
    const s2 = (s1 *% LCG_M +% 0xB) & M48;
    const b: i64 = @as(i32, @bitCast(@as(u32, @truncate(s2 >> 16))));
    return (((s1 >> 16) & 0xFFFFFFFF) << 32) +% @as(u64, @bitCast(b));
}

pub const Scales = struct { xs: u64, zs: u64 };

pub fn scales(w: u64) Scales {
    var x = X.init(w);
    const xs = x.jlong() | 1;
    return .{ .xs = xs, .zs = x.jlong() | 1 };
}

pub fn chunkRng(w: u64, sc: Scales, bx: i64, bz: i64) X {
    const dec = (@as(u64, @bitCast(bx)) *% sc.xs +% @as(u64, @bitCast(bz)) *% sc.zs) ^ w;
    return X.init(dec +% @as(u64, @bitCast(T.FEAT)));
}

pub const Tree = struct { kind: enum { pine, spruce, fallen }, idx: u32, p: [5]u32 };

pub fn decode(r: *X) Tree {
    if (r.next() >> 40 <= T.PINE_MAX_K) {
        const h = 6 + r.nextInt(5);
        _ = r.nextInt(1);
        const fh = 3 + r.nextInt(2);
        const rad = 1 + r.nextInt(h - fh + 1);
        return .{ .kind = .pine, .idx = ((h - 6) * 2 + (fh - 3)) * 8 + (rad - 1), .p = .{ h, fh, rad, 0, 0 } };
    }
    if (r.next() >> 40 <= T.FALLEN_MAX_K) return .{ .kind = .fallen, .idx = 0, .p = .{ 0, 0, 0, 0, 0 } };
    var h = 5 + r.nextInt(3);
    h += r.nextInt(2);
    const fhd = 1 + r.nextInt(2);
    const rad = 2 + r.nextInt(2);
    const off = r.nextInt(3);
    const s = r.nextInt(2);
    return .{ .kind = .spruce, .idx = ((((h - 5) * 2 + (fhd - 1)) * 2 + (rad - 2)) * 3 + off) * 2 + s, .p = .{ h, fhd, rad, off, s } };
}

pub fn inBitmap(r: X, e: *const [6]u32) bool {
    var d = r;
    return shapeBit(e, decode(&d));
}

pub fn shapeBit(bits: *const [6]u32, t: Tree) bool {
    const base: u32 = switch (t.kind) {
        .pine => 0,
        .spruce => 3,
        .fallen => return false,
    };
    return (bits[base + t.idx / 32] >> @intCast(t.idx % 32)) & 1 != 0;
}

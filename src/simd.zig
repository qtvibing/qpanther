const std = @import("std");
const T = @import("tables");
const rng = @import("rng.zig");

pub fn Vec(comptime L: usize) type {
    return struct {
        pub const V = @Vector(L, u64);
        pub const Sh = @Vector(L, u6);
        pub const Mask = @Int(.unsigned, L);

        pub fn splat(x: u64) V {
            return @splat(x);
        }
        pub fn shl(v: V, comptime k: comptime_int) V {
            return v << @as(Sh, @splat(k));
        }
        pub fn shr(v: V, comptime k: comptime_int) V {
            return v >> @as(Sh, @splat(k));
        }
        pub fn rotl(v: V, comptime k: comptime_int) V {
            return shl(v, k) | shr(v, 64 - k);
        }
        fn mix13(z0: V) V {
            var z = (z0 ^ shr(z0, 30)) *% splat(0xBF58476D1CE4E5B9);
            z = (z ^ shr(z, 27)) *% splat(0x94D049BB133111EB);
            return z ^ shr(z, 31);
        }

        pub const X = struct {
            lo: V,
            hi: V,

            pub fn init(seed: V) X {
                const l = seed ^ splat(0x6A09E667F3BCC909);
                return .{ .lo = mix13(l), .hi = mix13(l +% splat(0x9E3779B97F4A7C15)) };
            }

            pub inline fn next(s: *X) V {
                const s0 = s.lo;
                var s1 = s.hi;
                const r = rotl(s0 +% s1, 17) +% s0;
                s1 ^= s0;
                s.lo = rotl(s0, 49) ^ s1 ^ shl(s1, 21);
                s.hi = rotl(s1, 28);
                return r;
            }

            pub fn lane(s: X, i: usize) rng.X {
                const lo: [L]u64 = s.lo;
                const hi: [L]u64 = s.hi;
                return .{ .lo = lo[i], .hi = hi[i] };
            }
        };

        fn jlong(a: V, b: V) V {
            const sext = (shr(b, 32) ^ splat(0x80000000)) -% splat(0x80000000);
            return ((a & splat(0xFFFFFFFF00000000)) +% sext) | splat(1);
        }

        pub const Scales = struct { xs: V, zs: V };

        pub fn scales(w: V) Scales {
            var x = X.init(w);
            const a = x.next();
            const b = x.next();
            const c = x.next();
            const d = x.next();
            return .{ .xs = jlong(a, b), .zs = jlong(c, d) };
        }

        pub fn chunkRng(w: V, sc: Scales, bx: i64, bz: i64) X {
            const mul = splat(@bitCast(bx)) *% sc.xs +% splat(@bitCast(bz)) *% sc.zs;
            return X.init((mul ^ w) +% splat(@bitCast(T.FEAT)));
        }

        pub fn keyHits(key: V, lut: [4]u64) Mask {
            const idx = shr(key, 6);
            const word = @select(u64, idx == splat(0), splat(lut[0]), @select(u64, idx == splat(1), splat(lut[1]), @select(u64, idx == splat(2), splat(lut[2]), splat(lut[3]))));
            const bit = (word >> @as(Sh, @truncate(key))) & splat(1);
            return @bitCast(bit != splat(0));
        }
    };
}

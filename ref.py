MASK64 = (1 << 64) - 1
M48 = (1 << 48) - 1
LCG_M = 0x5DEECE66D
FEAT = 43 + 10000 * 9
PINE_MAX_K, FALLEN_MAX_K = 5592405, 209715


def rotl(x, k):
    return ((x << k) | (x >> (64 - k))) & MASK64


def mix13(z):
    z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & MASK64
    z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK64
    return z ^ (z >> 31)


class Xoro:
    def __init__(self, seed):
        lo = (seed ^ 0x6A09E667F3BCC909) & MASK64
        self.lo, self.hi = mix13(lo), mix13((lo + 0x9E3779B97F4A7C15) & MASK64)

    def copy(self):
        c = Xoro.__new__(Xoro)
        c.lo, c.hi = self.lo, self.hi
        return c

    def next(self):
        s0, s1 = self.lo, self.hi
        r = (rotl((s0 + s1) & MASK64, 17) + s0) & MASK64
        s1 ^= s0
        self.lo = rotl(s0, 49) ^ s1 ^ ((s1 << 21) & MASK64)
        self.hi = rotl(s1, 28)
        return r

    def next_int(self, n):
        if n & (n - 1) == 0:
            return (n * (self.next() >> 33)) >> 31
        while True:
            bits = self.next() >> 33
            val = bits % n
            if bits - val + (n - 1) < 1 << 31:
                return val

    def jlong(self):
        a, b = self.next() >> 32, self.next() >> 32
        return ((a << 32) + (b - (1 << 32) if b >> 31 else b)) & MASK64


def signed64(x):
    return (x ^ (1 << 63)) - (1 << 63)


def world_seed(s1):
    s2 = (s1 * LCG_M + 0xB) & M48
    b = (s2 >> 16) & 0xFFFFFFFF
    return ((((s1 >> 16) & 0xFFFFFFFF) << 32) + (b - (1 << 32) if b >> 31 else b)) & MASK64


def decoration_seed(w, bx, bz):
    x = Xoro(w)
    xs, zs = x.jlong() | 1, x.jlong() | 1
    return ((bx * xs + bz * zs) & MASK64) ^ w


def feature_stream(w, bx, bz, feat=FEAT):
    return Xoro((decoration_seed(w, bx, bz) + feat) & MASK64)


def chunk_stream(s1, bx, bz):
    return feature_stream(world_seed(s1), bx, bz)


def decode(r):
    if r.next() >> 40 <= PINE_MAX_K:
        h = 6 + r.next_int(5)
        r.next_int(1)
        fh = 3 + r.next_int(2)
        return 'pine', (h, fh, 1 + r.next_int(h - fh + 1))
    if r.next() >> 40 <= FALLEN_MAX_K:
        return 'fallen', ()
    h = 5 + r.next_int(3)
    h += r.next_int(2)
    fhd = 1 + r.next_int(2)
    rad = 2 + r.next_int(2)
    off = r.next_int(3)
    s = r.next_int(2)
    return 'spruce', (h, fhd, rad, off, s)


def placement_at(stream, offset):
    r = stream.copy()
    for _ in range(offset):
        r.next()
    x, z = r.next() >> 60, r.next() >> 60
    return (x, z, *decode(r))

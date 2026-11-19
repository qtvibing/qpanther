const T = @import("tables");
const rng = @import("rng.zig");

pub fn survives(s1: u64, omax: u32) bool {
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

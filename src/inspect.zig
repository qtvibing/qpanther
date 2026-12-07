const std = @import("std");
const rng = @import("rng.zig");
const stage_c = @import("stage_c.zig");

pub fn score(w: u64) void {
    const s = stage_c.score(w, 0);
    std.debug.print("seed={d} mask=0x{x} evidence={d:.1}bits\n", .{ @as(i64, @bitCast(w)), s.mask, stage_c.toBits(s.score) });
}

pub fn stream(w: u64, bx: i64, bz: i64, n: u32) void {
    var r = rng.chunkRng(w, rng.scales(w), bx, bz);
    _ = r.next();
    var o: u32 = 1;
    while (o <= n) : (o += 1) {
        var d = r;
        const tx = d.next() >> 60;
        const tz = d.next() >> 60;
        const t = rng.decode(&d);
        std.debug.print("{d} {d} {d} {s} {d} {d} {d} {d} {d}\n", .{ o, tx, tz, @tagName(t.kind), t.p[0], t.p[1], t.p[2], t.p[3], t.p[4] });
        _ = r.next();
    }
}

const std = @import("std");
const T = @import("tables");
const stage_c = @import("stage_c.zig");

pub fn writeScore(w: *std.Io.Writer, s: stage_c.Score) !void {
    try w.print("evidence={d:.1}bits trees={d}", .{ stage_c.toBits(s.score), @popCount(s.mask) });
    var m = s.mask;
    while (m != 0) : (m &= m - 1) {
        const t = T.TREE_XZ[@ctz(m)];
        try w.print(" ({d},{d})", .{ t[0], t[1] });
    }
}

pub const Reporter = struct {
    io: std.Io,
    file: std.Io.File,
    offset: u64,
    mutex: std.Io.Mutex = .init,

    pub fn report(self: *Reporter, s1: u64, world: u64, s: stage_c.Score) void {
        var buf: [512]u8 = undefined;
        var w = std.Io.Writer.fixed(&buf);
        w.print("s1={x:0>12} world_seed={d} ", .{ s1, @as(i64, @bitCast(world)) }) catch {};
        writeScore(&w, s) catch {};
        w.writeByte('\n') catch {};
        const line = w.buffered();
        self.mutex.lockUncancelable(self.io);
        defer self.mutex.unlock(self.io);
        if (self.file.writePositionalAll(self.io, line, self.offset)) |_| {
            self.offset += line.len;
        } else |e| std.debug.print("write failed: {s}\n", .{@errorName(e)});
        std.debug.print("FOUND {s}", .{line});
    }
};

const std = @import("std");
const T = @import("tables");

const Io = std.Io;

fn configLine(buf: []u8, omax: u32) []const u8 {
    return std.fmt.bufPrint(buf, "omax={d} tables={s}", .{ omax, T.ID }) catch unreachable;
}

pub fn load(io: Io, gpa: std.mem.Allocator, path: []const u8, omax: u32) !?u64 {
    const text = Io.Dir.cwd().readFileAlloc(io, path, gpa, .limited(4096)) catch |e| switch (e) {
        error.FileNotFound => return null,
        else => return e,
    };
    defer gpa.free(text);
    var it = std.mem.splitScalar(u8, std.mem.trim(u8, text, "\n"), '\n');
    const next = it.next() orelse return error.BadProgress;
    const cfg = it.next() orelse return error.BadProgress;
    var buf: [256]u8 = undefined;
    if (!std.mem.eql(u8, cfg, configLine(&buf, omax))) {
        std.debug.print("{s}: config mismatch, file has '{s}', run has '{s}'\n", .{ path, cfg, configLine(&buf, omax) });
        return error.ConfigMismatch;
    }
    return try std.fmt.parseInt(u64, next, 0);
}

pub fn save(io: Io, path: []const u8, next: u64, omax: u32) !void {
    var buf: [512]u8 = undefined;
    var cfg: [256]u8 = undefined;
    const text = try std.fmt.bufPrint(&buf, "{d}\n{s}\n", .{ next, configLine(&cfg, omax) });
    var tmp: [512]u8 = undefined;
    const tmp_path = try std.fmt.bufPrint(&tmp, "{s}.tmp", .{path});
    try Io.Dir.cwd().writeFile(io, .{ .sub_path = tmp_path, .data = text });
    try Io.Dir.cwd().rename(tmp_path, Io.Dir.cwd(), path, io);
}

const std = @import("std");
const cli = @import("cli.zig");
const check = @import("check.zig");
const inspect = @import("inspect.zig");
const run = @import("run.zig");
const sweep = @import("sweep.zig");

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    dispatch(init, args) catch |e| {
        if (e == error.Usage) std.debug.print("{s}", .{cli.usage});
        return e;
    };
}

fn dispatch(init: std.process.Init, args: []const [:0]const u8) !void {
    if (args.len < 2) return error.Usage;
    const cmd = args[1];
    const eq = std.mem.eql;
    if (eq(u8, cmd, "run")) {
        try run.run(init.io, init.gpa, try cli.parse(args[2..]));
    } else if (eq(u8, cmd, "sweep")) {
        try sweep.run(init.gpa, try cli.parse(args[2..]));
    } else if (eq(u8, cmd, "check-a")) {
        try check.checkA(init.gpa, try cli.parse(args[2..]));
    } else if (eq(u8, cmd, "check-c")) {
        try check.checkC(try cli.parse(args[2..]));
    } else if (eq(u8, cmd, "score") and args.len >= 3) {
        for (args[2..]) |a| inspect.score(try cli.parseSeed(a));
    } else if (eq(u8, cmd, "stream") and args.len == 6) {
        const w = try cli.parseSeed(args[2]);
        const bx = try std.fmt.parseInt(i64, args[3], 0);
        const bz = try std.fmt.parseInt(i64, args[4], 0);
        inspect.stream(w, bx, bz, try std.fmt.parseInt(u32, args[5], 0));
    } else return error.Usage;
}

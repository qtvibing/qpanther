const std = @import("std");
const cli = @import("cli.zig");
const check = @import("check.zig");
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
    if (std.mem.eql(u8, args[1], "run")) {
        try run.run(init.io, init.gpa, try cli.parse(args[2..]));
    } else if (std.mem.eql(u8, args[1], "sweep")) {
        try sweep.run(init.gpa, try cli.parse(args[2..]));
    } else if (std.mem.eql(u8, args[1], "check-a")) {
        try check.checkA(init.gpa, try cli.parse(args[2..]));
    } else if (std.mem.eql(u8, args[1], "check-c")) {
        try check.checkC(try cli.parse(args[2..]));
    } else return error.Usage;
}

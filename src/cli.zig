const std = @import("std");

pub const no_end = std.math.maxInt(u64);

pub const Opts = struct {
    omax: u32 = 1,
    threads: usize = 1,
    out: []const u8 = "found.txt",
    start: u64 = 0,
    end: u64 = no_end,
    unit_log2: u6 = 20,
    min_bits: ?f64 = null,
};

fn num(s: []const u8) !u64 {
    return std.fmt.parseInt(u64, s, 0);
}

pub fn parse(args: []const [:0]const u8) !Opts {
    var o: Opts = .{};
    var i: usize = 0;
    while (i < args.len) : (i += 2) {
        if (i + 1 >= args.len) return error.MissingValue;
        const k, const v = .{ args[i], args[i + 1] };
        const eq = std.mem.eql;
        if (eq(u8, k, "--omax")) {
            o.omax = @intCast(try num(v));
        } else if (eq(u8, k, "--threads")) {
            o.threads = @intCast(try num(v));
        } else if (eq(u8, k, "--out")) {
            o.out = v;
        } else if (eq(u8, k, "--start")) {
            o.start = try num(v);
        } else if (eq(u8, k, "--end")) {
            o.end = try num(v);
        } else if (eq(u8, k, "--unit-log2")) {
            o.unit_log2 = @intCast(try num(v));
        } else if (eq(u8, k, "--min-bits")) {
            o.min_bits = try std.fmt.parseFloat(f64, v);
        } else return error.UnknownOption;
    }
    return o;
}

pub const usage =
    \\run
    \\
;

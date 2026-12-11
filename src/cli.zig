const std = @import("std");

pub const no_end = std.math.maxInt(u64);

pub const Opts = struct {
    omax: u32 = 1,
    threads: usize = 1,
    out: []const u8 = "found.txt",
    start: u64 = 0,
    end: u64 = no_end,
    lanes: usize = 64,
    unit_log2: u6 = 24,
    min_bits: ?f64 = null,
};

fn num(s: []const u8) !u64 {
    return std.fmt.parseInt(u64, s, 0);
}

pub fn parseSeed(s: []const u8) !u64 {
    return @bitCast(try std.fmt.parseInt(i64, s, 0));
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
        } else if (eq(u8, k, "--lanes")) {
            o.lanes = @intCast(try num(v));
            if (o.lanes < 2 or o.lanes > 64 or o.lanes & (o.lanes - 1) != 0) return error.BadLanes;
        } else if (eq(u8, k, "--unit-log2")) {
            const u = try num(v);
            if (u > 40) return error.BadUnit;
            o.unit_log2 = @intCast(u);
        } else if (eq(u8, k, "--min-bits")) {
            o.min_bits = try std.fmt.parseFloat(f64, v);
        } else return error.UnknownOption;
    }
    if (o.omax < 1 or o.omax > 63) return error.BadOmax;
    if (o.threads < 1 or o.start >= o.end) return error.BadRange;
    return o;
}

pub const usage =
    \\run | sweep | score | stream | check-a | check-c
    \\
;

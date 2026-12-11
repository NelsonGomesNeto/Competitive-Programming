const std = @import("std");
const Allocator = std.mem.Allocator;

var stdout_buffer: [4096]u8 = undefined;
var stdout: *std.Io.Writer = undefined;

var stdin_buffer: [4096]u8 = undefined;
var stdin: *std.Io.Reader = undefined;

const debug = false;

pub fn print(comptime format: []const u8, args: anytype) void {
    stdout.print(format, args) catch unreachable;
    stdout.flush() catch unreachable;
}

pub fn parseInt(comptime T: type, string: []const u8) T {
    return std.fmt.parseInt(T, string, 10) catch unreachable;
}

const Instruction = struct {
    const Self = @This();
    const Op = enum {
        add,
        rev_sub,
    };
    const Cond = enum {
        none,
        greater,
        less,
    };

    op: Op,
    a: i64,
    cond: Cond,
    b: ?i64,

    fn init(input: []const u8) Instruction {
        var token_it = std.mem.tokenizeScalar(u8, input, ' ');
        // skip 'acc'
        _ = token_it.next().?;
        // skip '='
        _ = token_it.next().?;

        const acc_or_a = token_it.next().?;
        const op: Op = ( //
            if (acc_or_a[0] == 'a')
                .add
            else
                .rev_sub);
        // skip '+/-'
        _ = token_it.next().?;
        const a_or_acc = token_it.next().?;
        const a = parseInt(i64, if (acc_or_a[0] == 'a') a_or_acc else acc_or_a);

        // has 'if' token
        var cond: Cond = .none;
        var b: ?i64 = null;
        if (token_it.next()) |_| {
            // skip 'acc'
            _ = token_it.next().?;
            const greater_or_less = token_it.next().?;
            cond = ( //
                if (greater_or_less[0] == '<')
                    .less
                else
                    .greater);
            b = parseInt(i64, token_it.next().?);
        }

        return .{
            .op = op,
            .a = a,
            .cond = cond,
            .b = b,
        };
    }

    pub fn format(self: *const Self, writer: *std.Io.Writer) !void {
        try writer.print("acc = ", .{});
        switch (self.op) {
            .add => try writer.print("acc + {}", .{self.a}),
            .rev_sub => try writer.print("{} - acc", .{self.a}),
        }
        if (self.cond == .none) return;
        switch (self.cond) {
            .none => {},
            .greater => try writer.print(" if acc > {}", .{self.b.?}),
            .less => try writer.print(" if acc < {}", .{self.b.?}),
        }
    }

    fn operation(self: *const Self, acc: i64) i64 {
        return switch (self.op) {
            .add => acc + self.a,
            .rev_sub => self.a - acc,
        };
    }
    fn reverseOperation(self: *const Self, acc: i64) i64 {
        return switch (self.op) {
            .add => acc - self.a,
            .rev_sub => self.a - acc,
        };
    }
    fn execute(self: *const Self, acc: i64) i64 {
        return switch (self.cond) {
            .none => self.operation(acc),
            .greater => if (acc > self.b.?) self.operation(acc) else acc,
            .less => if (acc < self.b.?) self.operation(acc) else acc,
        };
    }
};

const Range = struct {
    lo: i64,
    hi: i64,
    fn init(lo: i64, hi: i64) Range {
        return .{ .lo = lo, .hi = hi };
    }
    fn less(_: void, a: Range, b: Range) bool {
        return a.lo < b.lo or (a.lo == b.lo and a.hi < b.hi);
    }
};

const Software = struct {
    const Self = @This();

    gpa: Allocator,
    instructions: []const Instruction,

    fn init(gpa: Allocator, input: []const u8) !Software {
        var lines_it = std.mem.tokenizeScalar(u8, input, '\n');
        var instructions = std.ArrayList(Instruction).empty;
        defer instructions.deinit(gpa);
        while (lines_it.next()) |line| {
            try instructions.append(gpa, .init(line));
        }
        return .{
            .gpa = gpa,
            .instructions = try instructions.toOwnedSlice(gpa),
        };
    }

    fn deinit(self: *Self) void {
        self.gpa.free(self.instructions);
        self.* = undefined;
    }

    pub fn format(self: *const Self, writer: *std.Io.Writer) !void {
        for (self.instructions) |instruction| {
            try writer.print("{f}\n", .{instruction});
        }
    }

    fn reverseExecute(self: *Self, item_id: i64) !usize {
        var ranges_by_step = try self.gpa.alloc(
            []Range,
            self.instructions.len + 1,
        );
        defer self.gpa.free(ranges_by_step);
        defer {
            for (ranges_by_step) |ranges| {
                self.gpa.free(ranges);
            }
        }
        ranges_by_step[self.instructions.len] = try self.gpa.alloc(Range, 1);
        ranges_by_step[self.instructions.len][0] = .init(item_id, item_id);

        var new_ranges = std.ArrayList(Range).empty;
        defer new_ranges.deinit(self.gpa);
        var compressed_ranges = std.ArrayList(Range).empty;
        defer compressed_ranges.deinit(self.gpa);
        var i: i32 = @intCast(self.instructions.len - 1);
        while (i >= 0) : (i -= 1) {
            const usize_i: usize = @intCast(i);
            const instruction = self.instructions[usize_i];
            new_ranges.clearRetainingCapacity();
            for (ranges_by_step[usize_i + 1]) |range| {
                const lo = range.lo;
                const hi = range.hi;
                var rev_lo = instruction.reverseOperation(lo);
                var rev_hi = instruction.reverseOperation(hi);
                if (rev_lo > rev_hi) std.mem.swap(i64, &rev_lo, &rev_hi);

                var new_rev_lo: ?i64 = null;
                var new_rev_hi: ?i64 = null;
                var new_lo: ?i64 = null;
                var new_hi: ?i64 = null;
                switch (instruction.cond) {
                    .none => {
                        try new_ranges.append(self.gpa, .init(rev_lo, rev_hi));
                        continue;
                    },
                    .greater => {
                        const b = instruction.b.?;
                        if (rev_hi > b) {
                            new_rev_lo = @max(rev_lo, b);
                            new_rev_hi = rev_hi;
                        }
                        if (lo <= b) {
                            new_lo = lo;
                            new_hi = @min(hi, b);
                        }
                    },
                    .less => {
                        const b = instruction.b.?;
                        if (rev_lo < b) {
                            new_rev_lo = rev_lo;
                            new_rev_hi = @min(rev_hi, b);
                        }
                        if (hi >= b) {
                            new_lo = @max(lo, b);
                            new_hi = hi;
                        }
                    },
                }

                const has_both = new_lo != null and new_rev_lo != null;
                const needs_swap = has_both and new_rev_lo.? > new_lo.?;
                if (needs_swap) {
                    std.mem.swap(i64, &new_lo.?, &new_rev_lo.?);
                    std.mem.swap(i64, &new_hi.?, &new_rev_hi.?);
                }
                if (has_both and new_rev_hi.? + 1 >= new_lo.?) {
                    try new_ranges.append(
                        self.gpa,
                        .init(new_rev_lo.?, new_hi.?),
                    );
                    continue;
                }
                if (new_lo != null) {
                    try new_ranges.append(self.gpa, .init(new_lo.?, new_hi.?));
                }
                if (new_rev_lo != null) {
                    try new_ranges.append(
                        self.gpa,
                        .init(new_rev_lo.?, new_rev_hi.?),
                    );
                }
            }
            std.mem.sort(Range, new_ranges.items, {}, Range.less);

            compressed_ranges.clearRetainingCapacity();
            var cr: Range = new_ranges.items[0];
            for (new_ranges.items) |range| {
                if (cr.hi + 1 >= range.lo) {
                    cr.hi = range.hi;
                } else {
                    try compressed_ranges.append(self.gpa, cr);
                    cr = range;
                }
            } else {
                try compressed_ranges.append(self.gpa, cr);
            }
            ranges_by_step[usize_i] = try compressed_ranges.toOwnedSlice(
                self.gpa,
            );
        }

        var cnt: usize = 0;
        for (ranges_by_step[0]) |range| {
            const lo = range.lo;
            const hi = range.hi;
            print("range: {} {}\n", .{ lo, hi });
            cnt += @intCast(hi - lo + 1);
        }
        return cnt;
    }
    fn allLocations(self: *Self, item_id: i64) !usize {
        print("allLocations:\n", .{});
        const ans = try self.reverseExecute(item_id);
        return ans;
    }
};

pub fn main(init: std.process.Init) !void {
    const io = init.io;

    var stdout_writer = std.Io.File.stdout().writer(io, &stdout_buffer);
    stdout = &stdout_writer.interface;
    var stdin_reader = std.Io.File.stdin().reader(io, &stdin_buffer);
    stdin = &stdin_reader.interface;

    const gpa = init.gpa;

    const input_string = try stdin.allocRemaining(gpa, .unlimited);
    defer gpa.free(input_string);

    var software = try Software.init(gpa, input_string);
    defer software.deinit();
    print("software:\n{f}", .{software});
    const ans = try software.allLocations(2026);
    print("ans: {}\n", .{ans});
}

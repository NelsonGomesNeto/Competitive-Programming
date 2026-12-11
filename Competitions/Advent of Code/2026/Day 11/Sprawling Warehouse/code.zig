const std = @import("std");
const Allocator = std.mem.Allocator;

var stdout_buffer: [4096]u8 = undefined;
var stdout: *std.Io.Writer = undefined;

var stdin_buffer: [4096]u8 = undefined;
var stdin: *std.Io.Reader = undefined;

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

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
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
    fn execute(self: *const Self, acc: i64) i64 {
        return switch (self.cond) {
            .none => self.operation(acc),
            .greater => if (acc > self.b.?) self.operation(acc) else acc,
            .less => if (acc < self.b.?) self.operation(acc) else acc,
        };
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

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        for (self.instructions) |instruction| {
            try writer.print("{f}\n", .{instruction});
        }
    }

    fn execute(self: *const Self, item_id: i64) i64 {
        var acc = item_id;
        for (self.instructions) |instruction| {
            acc = instruction.execute(acc);
        }
        return acc;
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
    const ans = software.execute(2026);
    print("ans: {}\n", .{ans});
}

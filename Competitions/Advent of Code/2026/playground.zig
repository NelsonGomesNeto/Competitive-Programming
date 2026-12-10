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

const Pudding = struct {
    const Self = @This();

    a: i32 = 0,
    b: i32 = 1,

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        try writer.print("a: {d}, b: {d}", .{ self.a, self.b });
    }
};

pub fn main(init: std.process.Init) !void {
    const io = init.io;

    var stdout_writer = std.Io.File.stdout().writer(io, &stdout_buffer);
    stdout = &stdout_writer.interface;
    var stdin_reader = std.Io.File.stdin().reader(io, &stdin_buffer);
    stdin = &stdin_reader.interface;

    // const gpa = init.gpa;

    // const input_string = try stdin.allocRemaining(gpa, .unlimited);
    // defer gpa.free(input_string);

    // const to_string = std.fmt.allocPrint(gpa, "{s}", .{
    //     input_string[0..3],
    // }) catch unreachable;
    // defer gpa.free(to_string);

    // const a = Pudding{ .a = 343, .b = 117 };
    // print("pudding: {f}", .{a});
    const start_i: usize = 2;
    const start_j: usize = 2;
    const n: usize = 5;
    const m: usize = 5;
    for (start_i - @min(start_i, 1)..start_i + @min(n - start_i, 2)) |i| {
        for (start_j - @min(start_j, 1)..start_j + @min(m - start_j, 2)) |j| {
            print("{d} {d}\n", .{ i, j });
        }
    }
    // for (0.., 0..3) |i, j| {
    // }

    // var array = try readArray(io, gpa);
    // defer gpa.free(array);
}

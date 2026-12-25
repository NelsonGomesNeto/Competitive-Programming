const std = @import("std");
const matrix_lib = @import("matrix_lib.zig");
const Allocator = std.mem.Allocator;
const Matrix = matrix_lib.Matrix;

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

pub fn main(init: std.process.Init) !void {
    const io = init.io;

    var stdout_writer = std.Io.File.stdout().writer(io, &stdout_buffer);
    stdout = &stdout_writer.interface;
    var stdin_reader = std.Io.File.stdin().reader(io, &stdin_buffer);
    stdin = &stdin_reader.interface;

    const gpa = init.gpa;

    var matrix = try Matrix(i32, 3).init(gpa, .{ 2, 2, 2 }, 0);
    defer matrix.deinit(gpa);
    matrix.set(.{ 0, 1, 0 }, 343);
    matrix.set(.{ 1, 1, 0 }, 117);
    print("matrix: {any}\n", .{matrix});
    print("matrix[0][0]: {any}\n", .{matrix.getSlice(2, .{ 0, 0 })});
    print("matrix[0][1]: {any}\n", .{matrix.getSlice(2, .{ 0, 1 })});
    print("matrix[1]: {any}\n", .{matrix.getSlice(1, .{1})});
    print("matrix: {any}\n", .{matrix.getSlice(0, .{})});
}

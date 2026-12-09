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

const PasswordGenerator = struct {
    const Self = @This();

    gpa: Allocator,
    seed: []const u8,
    password_start: usize,
    password_length: usize,

    fn init(gpa: Allocator, input: []const u8) PasswordGenerator {
        var lines_it = std.mem.tokenizeScalar(u8, input, '\n');
        // skip "something:"
        const seed = std.mem.cutScalar(u8, lines_it.next().?, ':').?.@"1"[1..];

        // skip "something:"
        const start_str = std.mem.cutScalar(
            u8,
            lines_it.next().?,
            ':',
        ).?.@"1"[1..];
        const start = parseInt(usize, start_str) - 1;

        // skip "something:"
        const length_str = std.mem.cutScalar(
            u8,
            lines_it.next().?,
            ':',
        ).?.@"1"[1..];
        const length = parseInt(usize, length_str);

        return .{
            .gpa = gpa,
            .seed = seed,
            .password_start = start,
            .password_length = length,
        };
    }

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        try writer.print("seed  : {s}\n", .{self.seed});
        try writer.print("start : {}\n", .{self.password_start});
        try writer.print("length: {}\n", .{self.password_length});
    }

    fn generate(self: *const Self) ![]const u8 {
        print("generate:\n", .{});
        var p = std.ArrayList(u8).empty;
        defer p.deinit(self.gpa);
        try p.appendSlice(self.gpa, self.seed);
        var n: usize = 1;
        const hi = self.password_start + self.password_length;
        while (hi > p.items.len) : (n += 1) {
            const prv_len = p.items.len;
            const slice = p.items[n - 1 .. n - 1 + n];
            try p.appendSlice(self.gpa, slice);
            std.mem.reverse(u8, p.items[prv_len..]);
        }
        print("{s}\n", .{p.items});
        const lo = self.password_start;
        const password = try self.gpa.dupe(u8, p.items[lo..hi]);
        return password;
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

    const password_gen = PasswordGenerator.init(gpa, input_string);
    print("password_generator:\n{f}", .{password_gen});
    const ans = try password_gen.generate();
    defer gpa.free(ans);
    print("ans: {s}\n", .{ans});
}

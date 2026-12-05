const std = @import("std");
const Allocator = std.mem.Allocator;

var stdout_buffer: [4096]u8 = undefined;
var stdout: *std.Io.Writer = undefined;

var stdin_buffer: [4096]u8 = undefined;
var stdin: *std.Io.Reader = undefined;

fn print(comptime format: []const u8, args: anytype) void {
    stdout.print(format, args) catch unreachable;
    stdout.flush() catch unreachable;
}

fn parseInt(comptime T: type, string: []const u8) T {
    return std.fmt.parseInt(T, string, 10) catch unreachable;
}

const Barcode = struct {
    const Self = @This();

    gpa: Allocator,
    code: []const u8,

    fn init(gpa: Allocator, code: []const u8) Barcode {
        return .{ .gpa = gpa, .code = code };
    }

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        try writer.print("{s}", .{self.code});
    }

    fn PrintCost(self: *const Self) !i32 {
        print("PrintCost:\n", .{});
        const code = self.code;
        for (1..code.len + 1) |size| {
            print("\tattempting size {d}\n", .{size});
            // Try matching this substr on all remaining.
            const instructions = try self.gpa.alloc(u8, size);
            defer self.gpa.free(instructions);
            @memcpy(instructions, code[0..size]);
            var start = size;
            const all_valid = while (start < code.len) : (start += size) {
                const rem_size = @min(size, code.len - start);
                const curr_slice = instructions[0..rem_size];
                const next_slice = code[start .. start + rem_size];
                const chunk_matches = for (
                    curr_slice,
                    next_slice,
                ) |*a, b| {
                    const is_ok = a.* == '?' or b == '?' or a.* == b;
                    if (a.* == '?' and b != '?') {
                        a.* = b;
                    }
                    if (!is_ok) break false;
                } else true;
                print("\t[{}:{}] | {s} | {s} || {}\n", .{
                    start,
                    start + rem_size - 1,
                    curr_slice,
                    next_slice,
                    chunk_matches,
                });
                if (!chunk_matches) break false;
            } else true;

            print("\tinstructions: {s}\n", .{instructions});
            if (all_valid) return @intCast(size);
        } else {
            unreachable;
        }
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

    var line_it = std.mem.tokenizeScalar(u8, input_string, '\n');
    var ans: i32 = 0;
    while (line_it.next()) |line| {
        const barcode = Barcode.init(gpa, line);
        print("barcode: {f}\n", .{barcode});
        const cost = try barcode.PrintCost();
        print("\tcost: {d}\n", .{cost});
        ans += cost;
    }
    print("ans: {d}\n", .{ans});
}

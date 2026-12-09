const std = @import("std");
const Allocator = std.mem.Allocator;

const debug = false;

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

const start_base: usize = 100000000000000;
// const start_base: usize = 0;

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
        const start = parseInt(usize, start_str) - 1 + start_base;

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

    const Block = struct {
        const Self = @This();

        lo: usize,
        hi: usize,
        from: usize,
    };
    fn resolveChar(
        self: *const Self,
        blocks: []const Block,
        start_pos: usize,
    ) u8 {
        var pos = start_pos;
        var bi = blocks.len - 1;
        if (debug) print("\t{any}\n", .{blocks[bi]});
        while (pos >= self.seed.len) {
            while (blocks[bi].lo > pos) bi -= 1;
            if (debug) print("\t\t{} | {any}\n", .{ pos, blocks[bi] });
            const size = blocks[bi].hi - blocks[bi].lo + 1;
            const delta = pos - blocks[bi].lo;
            const new_pos = blocks[bi].from + size - delta - 1;
            if (debug) print("\t\t{} {} {}\n", .{ size, delta, new_pos });
            pos = new_pos;
        }
        return self.seed[pos];
    }
    fn generate(self: *const Self) ![]const u8 {
        print("generate:\n", .{});
        var n: usize = 1;
        var size = self.seed.len;
        var prv_end = size;
        const hi = self.password_start + self.password_length - 1;
        var blocks = std.ArrayList(Block).empty;
        defer blocks.deinit(self.gpa);
        while (hi > size) : (n += 1) {
            try blocks.append(self.gpa, .{
                .lo = prv_end,
                .hi = prv_end + n - 1,
                .from = n - 1,
            });
            size += n;
            prv_end = size;
        }
        print("{} {}\n", .{ size, prv_end });
        print("{any}\n", .{blocks.items[0]});
        print("{any}\n", .{blocks.items[blocks.items.len - 1]});
        const password = try self.gpa.alloc(u8, self.password_length);
        for (password, 0..) |*c, i| {
            const pos = self.password_start + i;
            c.* = self.resolveChar(blocks.items, pos);
            print("\t{} {c}\n", .{ i, c.* });
        }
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

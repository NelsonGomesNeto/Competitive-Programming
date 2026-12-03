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

const Forest = struct {
    const Self = @This();

    gpa: Allocator,
    n: usize,
    grid: [][]const u8,

    fn init(gpa: Allocator, flat_grid: []const u8) Forest {
        // TODO: Try finding the size before creating the ArrayList.
        var grid = std.ArrayList([]const u8).empty;
        var lines_it = std.mem.tokenizeScalar(u8, flat_grid, '\n');
        while (lines_it.next()) |line| {
            grid.append(gpa, line) catch unreachable;
        }
        return .{
            .gpa = gpa,
            .n = grid.items.len,
            .grid = grid.toOwnedSlice(gpa) catch unreachable,
        };
    }

    fn deinit(self: *Self) void {
        self.gpa.free(self.grid);
        self.* = undefined;
    }

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        try writer.print("grid:\n", .{});
        for (self.grid) |line| {
            try writer.print("{s}\n", .{line});
        }
    }

    fn countSquares(self: *const Self) i32 {
        const n = self.n;
        const grid = self.grid.ptr;
        var ans: i32 = 0;
        // TODO: Optimize to run in less than a second!
        for (0..n) |loi| {
            for (0..n) |loj| {
                // 1st optimization
                // Cheap optimization to avoid bruting everything.
                // debug: 3.3s -> 300ms
                // fast: 52ms -> 10ms
                if (grid[loi][loj] == '.') continue;

                // Instead of a fixed size expanding from the top left
                // corner, we want to use an integer vector (di, dj) which can
                // be rotated to:
                // (di, dj), (dj, -di), (-di, -dj), (-dj, di)
                // computed by multiplying with the rotation matrix
                // | 0 -1 |
                // | 1  0 |
                // which is equivalent to just (di, dj) -> (dj, -di)
                var base_di: usize = 0;
                while (loi + base_di < n) : (base_di += 1) {
                    var base_dj: usize = 1;
                    while (loj + base_dj < n) : (base_dj += 1) {
                        // test all rotations
                        var i: i32 = @intCast(loi);
                        var j: i32 = @intCast(loj);
                        var di: i32 = @intCast(base_di);
                        var dj: i32 = @intCast(base_dj);
                        const any_corner_is_ground_or_invalid = for (0..4) |_| {
                            i += di;
                            j += dj;
                            if (i < 0 or i >= n or j < 0 or j >= n) break true;
                            const ui: usize = @intCast(i);
                            const uj: usize = @intCast(j);
                            if (grid[ui][uj] == '.') break true;
                            const tmp_dj = dj;
                            dj = -di;
                            di = tmp_dj;
                        } else false;
                        if (any_corner_is_ground_or_invalid) continue;
                        ans += 1;
                        print("\tsquare: {d} {d} {d} {d}\n", .{
                            loi,
                            loj,
                            base_di,
                            base_dj,
                        });
                    }
                }
            }
        }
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

    var input_it = std.mem.tokenizeSequence(u8, input_string, "\n\n");
    while (input_it.next()) |input| {
        var forest = Forest.init(gpa, input);
        defer forest.deinit();

        print("forest:\n{f}", .{forest});

        const ans = forest.countSquares();
        print("ans: {d}\n", .{ans});

        const separator: [80]u8 = @splat('-');
        print("{s}\n", .{separator});
    }
}

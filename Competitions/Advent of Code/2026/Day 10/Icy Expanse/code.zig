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

// up, right, down, left
const dir_count: usize = 4;
const dir_i: [dir_count]i32 = .{ -1, 0, 1, 0 };
const dir_j: [dir_count]i32 = .{ 0, 1, 0, -1 };

const Pos = struct {
    i: usize,
    j: usize,
    fn init(i: usize, j: usize) Pos {
        return .{ .i = i, .j = j };
    }
};

const Region = struct {
    const Self = @This();

    gpa: Allocator,
    n: usize,
    m: usize,
    mat: [][]u8,

    fn init(gpa: Allocator, mat: [][]u8) !Region {
        return .{
            .gpa = gpa,
            .n = mat.len,
            .m = mat[0].len,
            .mat = mat,
        };
    }

    fn deinit(self: *Self) void {
        for (self.mat) |line| {
            self.gpa.free(line);
        }
        self.gpa.free(self.mat);
        self.* = undefined;
    }

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        for (self.mat) |line| {
            try writer.print("{s}\n", .{line});
        }
    }

    const State = struct {
        pos: Pos,
        dist: usize,
        fn init(i: usize, j: usize, dist: usize) State {
            return .{ .pos = .init(i, j), .dist = dist };
        }
    };
    fn bfs(self: *const Self, start_i: usize, start_j: usize) !usize {
        const n = self.n;
        const m = self.m;
        const mat = self.mat;
        var deque = std.Deque(State).empty;
        defer deque.deinit(self.gpa);
        try deque.pushBack(self.gpa, .init(start_i, start_j, 0));
        var visited = try self.gpa.alloc(bool, n * m);
        defer self.gpa.free(visited);
        @memset(visited, false);
        while (deque.popFront()) |state| {
            const i = state.pos.i;
            const j = state.pos.j;
            const dist = state.dist;
            if (mat[i][j] == 'S') {
                return dist;
            }
            const ij = i * m + j;
            if (visited[ij]) continue;
            visited[ij] = true;

            for (dir_i, dir_j) |di, dj| {
                const ii = @as(i32, @intCast(i)) + di;
                const jj = @as(i32, @intCast(j)) + dj;
                if (ii < 0 or ii >= n) continue;
                if (jj < 0 or jj >= m) continue;
                const ni = @as(usize, @intCast(ii));
                const nj = @as(usize, @intCast(jj));
                if (mat[ni][nj] == '#') continue;
                try deque.pushBack(self.gpa, .init(ni, nj, dist + 1));
            }
        }
        unreachable;
    }
    fn shortestPathsSum(self: *const Self) !usize {
        print("shortestPathsSum:\n", .{});
        const n = self.n;
        const m = self.m;
        const mat = self.mat;
        var ans: usize = 0;
        for (0..n) |i| {
            for (0..m) |j| {
                if (mat[i][j] != '@') continue;
                const shortest_path = try self.bfs(i, j);
                print("\t{} {} -> {}\n", .{ i, j, shortest_path });
                ans += shortest_path;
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

    var lines_it = std.mem.splitScalar(u8, input_string, '\n');
    var mat = std.ArrayList([]u8).empty;
    defer mat.deinit(gpa);
    var ans: usize = 1;
    while (lines_it.next()) |line| {
        if (line.len == 0) {
            var region = try Region.init(gpa, try mat.toOwnedSlice(gpa));
            defer region.deinit();
            print("region (before):\n{f}", .{region});
            const shortest_paths_sum = try region.shortestPathsSum();
            print("shortest_paths_sum: {}\n", .{shortest_paths_sum});
            ans *= shortest_paths_sum;
            const separator: [80]u8 = @splat('-');
            print("{s}\n", .{separator});
            continue;
        }
        try mat.append(gpa, try gpa.dupe(u8, line));
    }
    print("ans: {}\n", .{ans});
}

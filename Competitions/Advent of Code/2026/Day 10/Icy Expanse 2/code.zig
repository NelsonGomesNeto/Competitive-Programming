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

const max_visited = 10_000_000;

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

fn hashRobots(robots: []const Pos) u64 {
    return std.hash.Wyhash.hash(0, std.mem.sliceAsBytes(robots));
}

const Region = struct {
    const Self = @This();

    gpa: Allocator,
    n: usize,
    m: usize,
    mat: [][]u8,
    dists: [][]usize,

    fn init(gpa: Allocator, mat: [][]u8) !Region {
        const dists = try gpa.alloc([]usize, mat.len);
        for (dists) |*line| {
            line.* = try gpa.alloc(usize, mat[0].len);
        }
        return .{
            .gpa = gpa,
            .n = mat.len,
            .m = mat[0].len,
            .mat = mat,
            .dists = dists,
        };
    }

    fn deinit(self: *Self) void {
        for (self.mat) |line| {
            self.gpa.free(line);
        }
        self.gpa.free(self.mat);
        for (self.dists) |line| {
            self.gpa.free(line);
        }
        self.gpa.free(self.dists);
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

    fn getRem(self: *const Self, robots: []Pos) usize {
        var rem: usize = 0;
        for (robots) |pos| {
            const i = pos.i;
            const j = pos.j;
            rem += self.dists[i][j];
        }
        return rem;
    }
    const State = struct {
        const StateSelf = @This();

        gpa: Allocator,
        robots: []Pos,
        dist: usize,
        rem: usize,
        fn init(gpa: Allocator, robots: []Pos, dist: usize, rem: usize) !State {
            return .{
                .gpa = gpa,
                .robots = try gpa.dupe(Pos, robots),
                .dist = dist,
                .rem = rem,
            };
        }
        fn deinit(self: *StateSelf) void {
            self.gpa.free(self.robots);
            self.* = undefined;
        }

        fn comp(_: void, a: State, b: State) std.math.Order {
            return std.math.order(
                @as(i32, @intCast(a.dist)) + @as(i32, @intCast(a.rem)),
                @as(i32, @intCast(b.dist)) + @as(i32, @intCast(b.rem)),
            );
            // if (a.dist == b.dist) return std.math.order(a.rem, b.rem);
            // return std.math.order(a.dist, b.dist);
        }
    };
    fn allFinished(self: *const Self, robots: []Pos) bool {
        for (robots) |pos| {
            const i = pos.i;
            const j = pos.j;
            if (self.mat[i][j] != 'S') return false;
        }
        return true;
    }
    fn bfs(self: *const Self, start_robots: []Pos) !usize {
        const n = self.n;
        const m = self.m;
        const mat = self.mat;
        var pq = std.PriorityQueue(State, void, State.comp).empty;
        defer pq.deinit(self.gpa);
        defer {
            var it = pq.iterator();
            while (it.next()) |const_state| {
                var state = const_state;
                defer state.deinit();
            }
        }
        try pq.push(self.gpa, try .init(
            self.gpa,
            start_robots,
            0,
            self.getRem(start_robots),
        ));
        // var visited = std.AutoHashMap(u64, void).init(self.gpa);
        var visited = std.StringHashMap(usize).init(self.gpa);
        defer visited.deinit();
        defer {
            var it = visited.keyIterator();
            while (it.next()) |key| {
                self.gpa.free(key.*);
            }
        }
        const tmp_robots = try self.gpa.dupe(Pos, start_robots);
        defer self.gpa.free(tmp_robots);
        var best_dist: usize = 99999999;
        var best_sum: usize = 99999999;
        var best_repeat: usize = 0;
        var iterations: usize = 0;
        while (pq.pop()) |const_state| {
            iterations += 1;
            if (iterations % 1000000 == 0) {
                print("iterations: {}\n", .{iterations});
            }
            // TODO: How to find the optimal answer without guessing this?
            // I must be missing something.
            if (iterations > 3e7) {
                break;
            }
            var state = const_state;
            defer state.deinit();
            const robots = state.robots;
            const dist = state.dist;
            const rem = state.rem;
            if (dist + rem < best_sum) {
                best_sum = dist + rem;
                print("rem: {} | dist: {}\n", .{ rem, dist });
            }
            if (rem == 0) {
                if (dist < best_dist) {
                    best_dist = dist;
                    best_repeat = 0;
                    iterations = 0;
                } else {
                    best_repeat += 1;
                    print("best: {} | dist: {} | cnt: {}\n", .{
                        best_dist,
                        dist,
                        best_repeat,
                    });
                }
                if (best_repeat == 10) break;
                // return dist;
                continue;
            }
            if (dist >= best_dist) continue;
            // const hash = hashRobots(robots);
            const key = try self.gpa.dupe(u8, std.mem.sliceAsBytes(robots));
            const it = try visited.getOrPut(key);
            // print("{any} | {} {} | {} {}\n", .{
            //     robots,
            //     rem,
            //     dist,
            //     hash,
            //     it.found_existing,
            // });
            if (it.found_existing) {
                self.gpa.free(key);
                if (it.value_ptr.* <= dist) continue;
            }
            it.value_ptr.* = dist;
            while (visited.count() > max_visited) {
                var key_it = visited.keyIterator();
                _ = visited.remove(key_it.next().?.*);
            }

            @memcpy(tmp_robots, robots);
            for (dir_i, dir_j) |di, dj| {
                for (robots) |*pos| {
                    const i = pos.i;
                    const j = pos.j;
                    const ii = @as(i32, @intCast(i)) + di;
                    const jj = @as(i32, @intCast(j)) + dj;
                    if (ii < 0 or ii >= n) continue;
                    if (jj < 0 or jj >= m) continue;
                    const ni = @as(usize, @intCast(ii));
                    const nj = @as(usize, @intCast(jj));
                    if (mat[ni][nj] == '#') continue;
                    pos.* = .init(ni, nj);
                }
                try pq.push(self.gpa, try .init(
                    self.gpa,
                    robots,
                    dist + 1,
                    self.getRem(robots),
                ));
                @memcpy(robots, tmp_robots);
            }
        }
        // unreachable;
        return best_dist;
    }

    const SingleState = struct {
        pos: Pos,
        dist: usize,
        fn init(i: usize, j: usize, dist: usize) SingleState {
            return .{ .pos = .init(i, j), .dist = dist };
        }
    };
    fn fillDists(self: *const Self, start_i: usize, start_j: usize) !void {
        const n = self.n;
        const m = self.m;
        const mat = self.mat;
        var deque = std.Deque(SingleState).empty;
        defer deque.deinit(self.gpa);
        try deque.pushBack(self.gpa, .init(start_i, start_j, 0));
        var visited = try self.gpa.alloc(bool, n * m);
        defer self.gpa.free(visited);
        @memset(visited, false);
        while (deque.popFront()) |state| {
            const i = state.pos.i;
            const j = state.pos.j;
            const dist = state.dist;
            const ij = i * m + j;
            if (visited[ij]) continue;
            visited[ij] = true;
            self.dists[i][j] = dist;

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
    }
    fn shortestPathsSum(self: *const Self) !usize {
        print("shortestPathsSum:\n", .{});
        const n = self.n;
        const m = self.m;
        const mat = self.mat;
        var robots = std.ArrayList(Pos).empty;
        defer robots.deinit(self.gpa);
        for (0..n) |i| {
            for (0..m) |j| {
                if (mat[i][j] != 'S') continue;
                try self.fillDists(i, j);
            }
        }
        for (0..n) |i| {
            for (0..m) |j| {
                if (mat[i][j] != '@') continue;
                try robots.append(self.gpa, .init(i, j));
            }
        }
        return self.bfs(robots.items);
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

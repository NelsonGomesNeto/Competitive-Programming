const std = @import("std");
const Allocator = std.mem.Allocator;

var stdout_buffer: [4096]u8 = undefined;
var stdout: *std.Io.Writer = undefined;

var stdin_buffer: [4096]u8 = undefined;
var stdin: *std.Io.Reader = undefined;

const debug = false;
var record_pending: usize = 9999999;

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
const pieces_by_dir: [dir_count][]const u8 = .{
    "|F7", // up
    "-7J", // right
    "|LJ", // down
    "-FL", // left
};
const piece_by_dirs: [dir_count][]const u8 = .{
    "#L|J",
    "L#F-",
    "|F#7",
    "J-7#",
};
const dirs_by_piece = init_dirs_by_piece();
fn init_dirs_by_piece() [256][]const usize {
    var dp: [256][]const usize = undefined;
    dp['|'] = &.{ 0, 2 };
    dp['-'] = &.{ 1, 3 };
    dp['F'] = &.{ 1, 2 };
    dp['7'] = &.{ 2, 3 };
    dp['J'] = &.{ 0, 3 };
    dp['L'] = &.{ 0, 1 };
    dp['.'] = &.{ 0, 1, 2, 3 };
    return dp;
}

const cost_table = init_cost_table();
fn init_cost_table() [256]usize {
    var ct: [256]usize = undefined;
    ct['|'] = 2;
    ct['-'] = 3;
    ct['F'] = 5;
    ct['7'] = 7;
    ct['L'] = 11;
    ct['J'] = 13;
    return ct;
}

const Pos = struct {
    i: usize,
    j: usize,
};

const Mainboard = struct {
    const Self = @This();

    gpa: Allocator,
    mat: [][]u8,
    n: usize,
    m: usize,
    color_mat: [][]usize = undefined,

    fn init(gpa: Allocator, mat: [][]u8) !Mainboard {
        const color_mat = try gpa.alloc([]usize, mat.len);
        for (color_mat) |*line| {
            line.* = try gpa.alloc(usize, mat[0].len);
        }
        return .{
            .gpa = gpa,
            .mat = mat,
            .n = mat.len,
            .m = mat[0].len,
            .color_mat = color_mat,
        };
    }

    fn deinit(self: *Self) void {
        for (self.mat) |line| {
            self.gpa.free(line);
        }
        self.gpa.free(self.mat);
        for (self.color_mat) |line| {
            self.gpa.free(line);
        }
        self.gpa.free(self.color_mat);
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

    fn resolveCell(a: usize, b: usize) u8 {
        return ( //
            if (a == 0 and b == 1)
                'L'
            else if (a == 0 and b == 3)
                'J'
            else if (a == 1 and b == 2)
                'F'
            else if (a == 2 and b == 3)
                '7'
            else if (a == 0 and b == 2)
                '|'
            else if (a == 1 and b == 3)
                '-'
            else
                unreachable //
        );
    }

    fn printMat(self: *const Self) void {
        for (self.mat) |line| {
            print("{s}\n", .{line});
        }
    }

    fn buildColorMat(self: *Self) !void {
        for (self.color_mat) |line| {
            @memset(line, 0);
        }
        const n = self.n;
        const m = self.m;
        const mat = self.mat;
        var color_mat = self.color_mat;
        var color: usize = 1;
        var queue = std.Deque(Pos).empty;
        defer queue.deinit(self.gpa);
        for (0..n) |si| {
            for (0..m) |sj| {
                if (mat[si][sj] == '.' or mat[si][sj] == '#') continue;
                if (color_mat[si][sj] != 0) continue;
                try queue.pushBack(self.gpa, .{ .i = si, .j = sj });
                while (queue.popFront()) |pos| {
                    const i = pos.i;
                    const j = pos.j;
                    if (color_mat[i][j] != 0) continue;
                    color_mat[i][j] = color;
                    // for (dir_i, dir_j) |di, dj| {
                    for (dirs_by_piece[mat[i][j]]) |dir| {
                        const di = dir_i[dir];
                        const dj = dir_j[dir];
                        const ni = @as(i32, @intCast(i)) + di;
                        const nj = @as(i32, @intCast(j)) + dj;
                        if (ni < 0 or ni >= n) continue;
                        if (nj < 0 or nj >= m) continue;
                        const ii = @as(usize, @intCast(ni));
                        const jj = @as(usize, @intCast(nj));
                        if (mat[ii][jj] == '.' or mat[ii][jj] == '#') continue;
                        try queue.pushBack(self.gpa, .{ .i = ii, .j = jj });
                    }
                }
                color += 1;
            }
        }

        for (0..n) |i| {
            for (0..m) |j| {
                if (mat[i][j] != '.') continue;
                for (dir_i, dir_j, 0..) |di, dj, dir| {
                    const ni = @as(i32, @intCast(i)) + di;
                    const nj = @as(i32, @intCast(j)) + dj;
                    if (ni < 0 or ni >= n) continue;
                    if (nj < 0 or nj >= m) continue;
                    const ii = @as(usize, @intCast(ni));
                    const jj = @as(usize, @intCast(nj));
                    if (mat[ii][jj] == '.' or mat[ii][jj] == '#') continue;
                    if (!std.mem.containsAtLeastScalar(
                        u8,
                        pieces_by_dir[dir],
                        mat[ii][jj],
                        1,
                    )) continue;
                    color_mat[i][j] = color_mat[ii][jj];
                    break;
                }
            }
        }
    }

    fn getCandidate(self: *const Self, i: usize, j: usize) usize {
        const mat = self.mat;
        const n = self.n;
        const m = self.m;
        for (dir_i, dir_j, 0..) |di, dj, dir| {
            const ni = @as(i32, @intCast(i)) + di;
            const nj = @as(i32, @intCast(j)) + dj;
            if (ni < 0 or ni >= n) continue;
            if (nj < 0 or nj >= m) continue;
            const ii = @as(usize, @intCast(ni));
            const jj = @as(usize, @intCast(nj));
            if (mat[ii][jj] == '.' or mat[ii][jj] == '#') continue;
            if (std.mem.containsAtLeastScalar(
                u8,
                pieces_by_dir[dir],
                mat[ii][jj],
                1,
            )) return dir;
        }
        return dir_count;
    }
    fn reconstruct(self: *Self) !usize {
        const mat = self.mat;
        const color_mat = self.color_mat;
        const n = self.n;
        const m = self.m;
        var available_dirs = std.ArrayList(usize).empty;
        defer available_dirs.deinit(self.gpa);
        try available_dirs.ensureTotalCapacity(
            self.gpa,
            dir_count,
        );
        var forced_dirs = std.ArrayList(usize).empty;
        defer forced_dirs.deinit(self.gpa);
        try forced_dirs.ensureTotalCapacity(
            self.gpa,
            dir_count,
        );
        var partial_dirs = std.ArrayList(usize).empty;
        defer partial_dirs.deinit(self.gpa);
        try partial_dirs.ensureTotalCapacity(
            self.gpa,
            dir_count,
        );
        var dirs_avoiding_loop = std.ArrayList(usize).empty;
        defer dirs_avoiding_loop.deinit(self.gpa);
        try dirs_avoiding_loop.ensureTotalCapacity(
            self.gpa,
            dir_count,
        );
        var changed = false;
        while (true) : (changed = false) {
            try self.buildColorMat();
            for (0..n) |i| {
                for (0..m) |j| {
                    if (mat[i][j] != '.') continue;
                    // for (self.mat) |line| {
                    //     print("{s}\n", .{line});
                    // }
                    // for (self.color_mat) |line| {
                    //     print("{any}\n", .{line});
                    // }

                    available_dirs.clearRetainingCapacity();
                    forced_dirs.clearRetainingCapacity();
                    partial_dirs.clearRetainingCapacity();
                    dirs_avoiding_loop.clearRetainingCapacity();
                    // TODO: replace "dir" by an appropriate enum here and below
                    // when checking for the dirs by index!
                    for (dir_i, dir_j, 0..) |di, dj, dir| {
                        const ni = @as(i32, @intCast(i)) + di;
                        const nj = @as(i32, @intCast(j)) + dj;
                        if (ni < 0 or ni >= n) continue;
                        if (nj < 0 or nj >= m) continue;
                        const ii = @as(usize, @intCast(ni));
                        const jj = @as(usize, @intCast(nj));
                        if (mat[ii][jj] != '#') {
                            try available_dirs.append(self.gpa, dir);
                        }
                        if (mat[ii][jj] != '#' and mat[ii][jj] != '.') {
                            const is_allowed = std.mem.containsAtLeastScalar(
                                u8,
                                pieces_by_dir[dir],
                                mat[ii][jj],
                                1,
                            );
                            if (is_allowed)
                                try forced_dirs.append(self.gpa, dir);
                        }
                        if (mat[ii][jj] != '#') {
                            const is_allowed = ( //
                                mat[ii][jj] == '.' //
                                or std.mem.containsAtLeastScalar(
                                    u8,
                                    pieces_by_dir[dir],
                                    mat[ii][jj],
                                    1,
                                ));
                            if (is_allowed)
                                try partial_dirs.append(self.gpa, dir);
                        }
                        if (mat[ii][jj] != '#') {
                            const doesnt_loop = ( //
                                color_mat[i][j] != 0 //
                                and color_mat[i][j] != color_mat[ii][jj] //
                            );
                            const is_allowed = ( //
                                (mat[ii][jj] == '.' and doesnt_loop) //
                                or std.mem.containsAtLeastScalar(
                                    u8,
                                    pieces_by_dir[dir],
                                    mat[ii][jj],
                                    1,
                                ));
                            if (is_allowed)
                                try dirs_avoiding_loop.append(self.gpa, dir);
                        }
                    }
                    if (available_dirs.items.len == 2) {
                        const a = available_dirs.items[0];
                        const b = available_dirs.items[1];
                        mat[i][j] = resolveCell(a, b);
                        changed = true;
                    }
                    if (forced_dirs.items.len == 2) {
                        const a = forced_dirs.items[0];
                        const b = forced_dirs.items[1];
                        mat[i][j] = resolveCell(a, b);
                        changed = true;
                    }
                    if (partial_dirs.items.len == 2) {
                        const a = partial_dirs.items[0];
                        const b = partial_dirs.items[1];
                        mat[i][j] = resolveCell(a, b);
                        changed = true;
                    }
                    if (dirs_avoiding_loop.items.len == 2) {
                        const a = dirs_avoiding_loop.items[0];
                        const b = dirs_avoiding_loop.items[1];
                        mat[i][j] = resolveCell(a, b);
                        changed = true;
                    }
                }
            }
            if (!changed) break;
        }

        var ans: usize = 0;
        for (0..n) |i| {
            for (0..m) |j| {
                if (mat[i][j] == '.' or mat[i][j] == '#') continue;
                ans += cost_table[mat[i][j]] * (1 + i + 1000 * j);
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
    while (lines_it.next()) |line| {
        if (line.len == 0) {
            var mainboard = try Mainboard.init(gpa, try mat.toOwnedSlice(gpa));
            defer mainboard.deinit();
            print("mainboard (before):\n{f}", .{mainboard});
            const ans = try mainboard.reconstruct();
            print("mainboard (after):\n{f}", .{mainboard});
            print("ans: {}\n", .{ans});
            const separator: [80]u8 = @splat('-');
            print("{s}\n", .{separator});
            continue;
        }
        try mat.append(gpa, try gpa.dupe(u8, line));
    }
}

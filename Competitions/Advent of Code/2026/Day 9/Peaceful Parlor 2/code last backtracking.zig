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
    teleport: [][][3]Pos = undefined,

    fn init(gpa: Allocator, mat: [][]u8) Mainboard {
        return .{
            .gpa = gpa,
            .mat = mat,
            .n = mat.len,
            .m = mat[0].len,
        };
    }

    fn deinit(self: *Self) void {
        for (self.mat) |line| {
            self.gpa.free(line);
        }
        self.gpa.free(self.mat);
        for (self.teleport) |line| {
            self.gpa.free(line);
        }
        self.gpa.free(self.teleport);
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
    fn isValid(self: *const Self, start_i: usize, start_j: usize) !bool {
        const mat = self.mat;
        if (mat[start_i][start_j] != '.') return true;

        for (start_i - @min(start_i, 5)..start_i + @min(self.n - start_i, 6)) |i| {
            for (start_j - @min(start_j, 5)..start_j + @min(self.m - start_j, 6)) |j| {
                if (mat[i][j] == '.' or mat[i][j] == '#') continue;
                for (dirs_by_piece[mat[i][j]]) |dir| {
                    const di = dir_i[dir];
                    const dj = dir_j[dir];
                    const ni = @as(i32, @intCast(i)) + di;
                    const nj = @as(i32, @intCast(j)) + dj;
                    if (ni < 0 or ni >= self.n) continue;
                    if (nj < 0 or nj >= self.m) continue;
                    const ii = @as(usize, @intCast(ni));
                    const jj = @as(usize, @intCast(nj));
                    if (mat[ii][jj] == '#') return false;
                    const rev_dir = (dir + 2) % 4;
                    if (!std.mem.containsAtLeastScalar(
                        usize,
                        dirs_by_piece[mat[ii][jj]],
                        rev_dir,
                        1,
                    )) return false;
                }
            }
        }

        var queue = std.Deque(Pos).empty;
        defer queue.deinit(self.gpa);
        var done = std.AutoHashMap(usize, void).init(self.gpa);
        defer done.deinit();
        for (0..self.n) |ai| {
            for (0..self.m) |aj| {
                if (mat[ai][aj] != '.' or done.contains(ai * self.m + aj)) continue;
                var exits: usize = 0;
                try queue.pushBack(self.gpa, .{ .i = ai, .j = aj });
                while (queue.popFront()) |pos| {
                    const i = pos.i;
                    const j = pos.j;
                    const it = try done.getOrPut(i * self.m + j);
                    if (it.found_existing) continue;
                    for (0..dir_count) |dir| {
                        const di = dir_i[dir];
                        const dj = dir_j[dir];
                        const ni = @as(i32, @intCast(i)) + di;
                        const nj = @as(i32, @intCast(j)) + dj;
                        if (ni < 0 or ni >= self.n) continue;
                        if (nj < 0 or nj >= self.m) continue;
                        const ii = @as(usize, @intCast(ni));
                        const jj = @as(usize, @intCast(nj));
                        if (mat[ii][jj] == '#') continue;
                        if (mat[ii][jj] == '.') {
                            try queue.pushBack(self.gpa, .{ .i = ii, .j = jj });
                            continue;
                        }
                        const rev_dir = (dir + 2) % 4;
                        if (std.mem.containsAtLeastScalar(
                            usize,
                            dirs_by_piece[mat[ii][jj]],
                            rev_dir,
                            1,
                        )) exits += 1;
                    }
                }
                if (exits % 2 != 0) return false;
            }
        }
        return true;
    }

    fn printMat(self: *const Self) void {
        for (self.mat) |line| {
            print("{s}\n", .{line});
        }
    }

    fn dfsFill(
        self: *const Self,
        i: usize,
        j: usize,
        prv_dir: usize,
        pending: usize,
        visited: [][]bool,
    ) !bool {
        if (!try self.isValid(i, j)) return false;

        if (pending == 0) {
            return true;
        }
        if (visited[i][j]) return false;
        visited[i][j] = true;
        defer visited[i][j] = false;

        const prv_dir_rev = (prv_dir + 2) % 4;
        const mat = self.mat;
        if (debug) {
            print("{} {} | {} | {c} | {any}\n", .{
                i,
                j,
                prv_dir,
                mat[i][j],
                dirs_by_piece[mat[i][j]],
            });
        }
        if (pending < record_pending) {
            record_pending = pending;
            // self.printMat();
            print("pending: {} {} {} | {}\n", .{ i, j, prv_dir, record_pending });
        }
        // self.printMat();
        // print("pending: {} {} {} | {}\n", .{ i, j, prv_dir, pending });

        if (mat[i][j] != '.' and self.teleport[i][j][0].i != self.n) {
            const next_pos = ( //
                if (self.teleport[i][j][0].i == i and self.teleport[i][j][0].j == j)
                    self.teleport[i][j][1]
                else
                    self.teleport[i][j][0] //
            );
            if ((i != next_pos.i or j != next_pos.j) and !visited[next_pos.i][next_pos.j]) {
                const path_size = self.teleport[i][j][2].i;
                const next_dir = for (dirs_by_piece[mat[next_pos.i][next_pos.j]]) |dir| {
                    const di = dir_i[dir];
                    const dj = dir_j[dir];
                    const ni = @as(i32, @intCast(next_pos.i)) + di;
                    const nj = @as(i32, @intCast(next_pos.j)) + dj;
                    if (ni < 0 or ni >= self.n) continue;
                    if (nj < 0 or nj >= self.m) continue;
                    const ii = @as(usize, @intCast(ni));
                    const jj = @as(usize, @intCast(nj));
                    if (mat[ii][jj] != '.') break (dir + 2) % 4;
                } else unreachable;
                return try self.dfsFill(
                    next_pos.i,
                    next_pos.j,
                    next_dir,
                    pending - (path_size - 1),
                    visited,
                );
            }
        }

        var required_dirs = std.ArrayList(usize).empty;
        if (mat[i][j] == '.') {
            for (dirs_by_piece[mat[i][j]]) |dir| {
                if (dir == prv_dir_rev) continue;

                const di = dir_i[dir];
                const dj = dir_j[dir];
                const ni = @as(i32, @intCast(i)) + di;
                const nj = @as(i32, @intCast(j)) + dj;
                if (ni < 0 or ni >= self.n) continue;
                if (nj < 0 or nj >= self.m) continue;
                const ii = @as(usize, @intCast(ni));
                const jj = @as(usize, @intCast(nj));
                if (mat[ii][jj] == '#') continue;
                if (mat[ii][jj] == '.') continue;
                const rev_dir = (dir + 2) % 4;
                if (std.mem.containsAtLeastScalar(
                    usize,
                    dirs_by_piece[mat[ii][jj]],
                    rev_dir,
                    1,
                )) try required_dirs.append(self.gpa, dir);
            }
        }
        if (required_dirs.items.len > 1) return false;
        const dirs_to_try = ( //
            if (required_dirs.items.len == 1) &.{required_dirs.items[0]} //
            else dirs_by_piece[mat[i][j]] //
        );
        required_dirs.deinit(self.gpa);

        for (dirs_to_try) |dir| {
            // for (dirs_by_piece[mat[i][j]]) |dir| {
            if (dir == prv_dir_rev) continue;

            const di = dir_i[dir];
            const dj = dir_j[dir];
            const ni = @as(i32, @intCast(i)) + di;
            const nj = @as(i32, @intCast(j)) + dj;
            if (ni < 0 or ni >= self.n) continue;
            if (nj < 0 or nj >= self.m) continue;
            const ii = @as(usize, @intCast(ni));
            const jj = @as(usize, @intCast(nj));
            if (mat[ii][jj] == '#') continue;
            const rev_dir = (dir + 2) % 4;
            if (!std.mem.containsAtLeastScalar(
                usize,
                dirs_by_piece[mat[ii][jj]],
                rev_dir,
                1,
            )) continue;

            const prv = mat[i][j];
            if (mat[i][j] == '.') {
                mat[i][j] = piece_by_dirs[prv_dir_rev][dir];
            }
            if (try self.dfsFill(
                ii,
                jj,
                dir,
                pending - 1,
                visited,
            )) return true;
            mat[i][j] = prv;

            if (mat[ii][jj] != '.') return false;
        }
        return false;
    }
    fn buildPath(self: *Self, start_i: usize, start_j: usize, start_prv_dir: usize) ![]Pos {
        var path = std.ArrayList(Pos).empty;
        defer path.deinit(self.gpa);
        const mat = self.mat;
        var i = start_i;
        var j = start_j;
        var prv_dir = start_prv_dir;
        while (mat[i][j] != '.') {
            try path.append(self.gpa, .{ .i = i, .j = j });
            const dir = ( //
                if (dirs_by_piece[mat[i][j]][0] == prv_dir) dirs_by_piece[mat[i][j]][1] //
                else dirs_by_piece[mat[i][j]][0] //
            );
            const di = dir_i[dir];
            const dj = dir_j[dir];
            const ni = @as(i32, @intCast(i)) + di;
            const nj = @as(i32, @intCast(j)) + dj;
            if (ni < 0 or ni >= self.n) continue;
            if (nj < 0 or nj >= self.m) continue;
            i = @as(usize, @intCast(ni));
            j = @as(usize, @intCast(nj));
            prv_dir = (dir + 2) % 4;
        }
        return try path.toOwnedSlice(self.gpa);
    }
    fn buildTeleport(self: *Self) !void {
        self.teleport = try self.gpa.alloc([][3]Pos, self.n);
        for (self.teleport) |*line| {
            line.* = try self.gpa.alloc([3]Pos, self.m);
            for (line.*) |*a| {
                a.* = .{
                    .{ .i = self.n, .j = self.m },
                    .{ .i = self.n, .j = self.m },
                    .{ .i = self.n, .j = self.m },
                };
            }
        }
        var teleport = self.teleport;
        const mat = self.mat;
        for (0..self.n) |i| {
            for (0..self.m) |j| {
                if (mat[i][j] == '.' or mat[i][j] == '#') continue;
                if (teleport[i][j][0].i != self.n) continue;
                const prv_dir = for (dirs_by_piece[mat[i][j]]) |dir| {
                    const di = dir_i[dir];
                    const dj = dir_j[dir];
                    const ni = @as(i32, @intCast(i)) + di;
                    const nj = @as(i32, @intCast(j)) + dj;
                    if (ni < 0 or ni >= self.n) continue;
                    if (nj < 0 or nj >= self.m) continue;
                    const ii = @as(usize, @intCast(ni));
                    const jj = @as(usize, @intCast(nj));
                    if (mat[ii][jj] == '.') break dir;
                } else dir_count;
                if (prv_dir == dir_count) continue;

                const path = try self.buildPath(i, j, prv_dir);
                defer self.gpa.free(path);
                const start = path[0];
                const end = path[path.len - 1];
                for (path) |pi| {
                    teleport[pi.i][pi.j] = .{
                        start,
                        end,
                        .{ .i = path.len, .j = path.len },
                    };
                }
                // print("path: {any}\n", .{path});
            }
        }
    }
    fn reconstruct(self: *Self) !usize {
        const mat = self.mat;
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
        var changed = false;
        while (true) : (changed = false) {
            for (0..n) |i| {
                for (0..m) |j| {
                    if (mat[i][j] != '.') continue;

                    available_dirs.clearRetainingCapacity();
                    forced_dirs.clearRetainingCapacity();
                    partial_dirs.clearRetainingCapacity();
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
                }
            }
            if (!changed) break;
        }

        try self.buildTeleport();

        const visited = try self.gpa.alloc([]bool, n);
        defer self.gpa.free(visited);
        for (visited) |*line| {
            line.* = try self.gpa.alloc(bool, m);
        }
        defer {
            for (visited) |line| {
                self.gpa.free(line);
            }
        }
        var pending: usize = 0;
        for (0..n) |i| {
            for (0..m) |j| {
                if (mat[i][j] == '#') continue;
                pending += 1;
            }
        }
        print("pending: {}\n", .{pending});
        outer: for (0..n) |i| {
            for (0..m) |j| {
                if (mat[i][j] == '.' or mat[i][j] == '#') continue;
                const start = self.teleport[i][j][0];
                const end = self.teleport[i][j][1];
                // must be leaf to start!
                if (!((start.i == i and start.j == j) or (end.i == i and end.j == j))) continue;

                _ = try self.dfsFill(
                    i,
                    j,
                    dir_count,
                    pending,
                    visited,
                );
                // const result = self.dfsFill(i, j, 0, pending, visited);
                // if (!result) unreachable;
                break :outer;
            }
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
            var mainboard = Mainboard.init(gpa, try mat.toOwnedSlice(gpa));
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

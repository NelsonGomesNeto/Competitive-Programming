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
const allowed_by_dir: [dir_count][]const u8 = .{
    "|F7", // up
    "-7J", // right
    "|LJ", // down
    "-FL", // left
};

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

const Mainboard = struct {
    const Self = @This();

    gpa: Allocator,
    mat: [][]u8,

    fn init(gpa: Allocator, mat: [][]u8) Mainboard {
        return .{
            .gpa = gpa,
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
    fn reconstruct(self: *const Self) !usize {
        const mat = self.mat;
        const n = mat.len;
        const m = mat[0].len;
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
                                allowed_by_dir[dir],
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
                                    allowed_by_dir[dir],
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
            continue;
        }
        try mat.append(gpa, try gpa.dupe(u8, line));
    }
}

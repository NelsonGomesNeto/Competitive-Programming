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

const inf: usize = std.math.maxInt(usize);

const alpha_size = 256;
const dir_count = 4;
const dir_i: [dir_count]i32 = .{ -1, 0, 1, 0 };
const dir_j: [dir_count]i32 = .{ 0, 1, 0, -1 };

const Pos = struct {
    i: usize,
    j: usize,
    fn init(i: usize, j: usize) Pos {
        return .{ .i = i, .j = j };
    }
};

const Edge = struct {
    i: usize,
    j: usize,
    zi: usize,
    zj: usize,
    d: usize,
    fn init(i: usize, j: usize, zi: usize, zj: usize, d: usize) Edge {
        return .{ .i = i, .j = j, .zi = zi, .zj = zj, .d = d };
    }
};

const DjState = struct {
    i: usize,
    j: usize,
    zi: usize,
    zj: usize,
    sborder: usize,
    d: usize,
    fn init(
        i: usize,
        j: usize,
        zi: usize,
        zj: usize,
        sborder: usize,
        d: usize,
    ) DjState {
        return .{
            .i = i,
            .j = j,
            .zi = zi,
            .zj = zj,
            .sborder = sborder,
            .d = d,
        };
    }
    fn less(_: void, a: DjState, b: DjState) std.math.Order {
        return std.math.order(a.d, b.d);
    }
};

const Schematic = struct {
    const Self = @This();

    gpa: Allocator,
    n: usize,
    rooms: []u8,
    maps_by_room: [][][][]u8,
    border_by_pos: []usize,
    all_borders: []Pos,

    fn init(gpa: Allocator, input: []const u8) !Schematic {
        var lines_it = std.mem.tokenizeScalar(u8, input, '\n');
        // ignore "Room..."
        _ = lines_it.next();
        // ignore "\n"
        const n = lines_it.next().?.len;

        const maps_by_room = try gpa.alloc([][][]u8, alpha_size);
        var rooms = std.ArrayList(u8).empty;
        defer rooms.deinit(gpa);
        lines_it.reset();
        while (lines_it.next()) |room_line| {
            const room = room_line[room_line.len - 3];
            try rooms.append(gpa, room);
            maps_by_room[room] = try gpa.alloc([][]u8, 2);
            var maps = maps_by_room[room];
            for (maps) |*map| {
                map.* = try gpa.alloc([]u8, n);
            }

            for (0..2) |k| {
                for (0..n) |i| {
                    const line = lines_it.next().?;
                    maps[k][i] = try gpa.dupe(u8, line);
                }
            }
        }

        var border_by_pos = try gpa.alloc(usize, n * n);
        @memset(border_by_pos, std.math.maxInt(usize));
        var all_borders = std.ArrayList(Pos).empty;
        defer all_borders.deinit(gpa);
        for (0..n) |i| {
            border_by_pos[i * n + 0] = all_borders.items.len;
            try all_borders.append(gpa, .init(i, 0));
            border_by_pos[i * n + n - 1] = all_borders.items.len;
            try all_borders.append(gpa, .init(i, n - 1));
        }
        for (1..n - 1) |j| {
            border_by_pos[0 * n + j] = all_borders.items.len;
            try all_borders.append(gpa, .init(0, j));
            border_by_pos[(n - 1) * n + j] = all_borders.items.len;
            try all_borders.append(gpa, .init(n - 1, j));
        }

        return .{
            .gpa = gpa,
            .n = n,
            .rooms = try rooms.toOwnedSlice(gpa),
            .maps_by_room = maps_by_room,
            .all_borders = try all_borders.toOwnedSlice(gpa),
            .border_by_pos = border_by_pos,
        };
    }

    fn deinit(self: *Self) void {
        for (self.rooms) |room| {
            const maps = self.maps_by_room[room];
            for (maps) |map| {
                for (map) |line| {
                    self.gpa.free(line);
                }
                self.gpa.free(map);
            }
            self.gpa.free(maps);
        }
        self.gpa.free(self.maps_by_room);
        self.gpa.free(self.rooms);
        self.gpa.free(self.all_borders);
        self.gpa.free(self.border_by_pos);
        self.* = undefined;
    }

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        try writer.print("Rooms:\n", .{});
        for (self.rooms) |room| {
            const maps = self.maps_by_room[room];
            try writer.print("Room '{c}':\n\n", .{room});
            for (maps) |map| {
                for (map) |line| {
                    try writer.print("{s}\n", .{line});
                }
                try writer.print("\n", .{});
            }
            try writer.print("\n\n", .{});
        }
    }

    const DistByRoomBorderZBorderPos = [][][][]usize;
    const EdgesByRoomPosBorder = [][][]std.ArrayList(Edge);
    fn fillGraph(
        self: *const Self,
        // TODO: optimize these indexes to smaller uints?
        is_mundane: usize,
        dist_memo: DistByRoomBorderZBorderPos,
        graph: EdgesByRoomPosBorder,
    ) !void {
        const n = self.n;
        const gpa = self.gpa;
        for (graph) |gi| {
            for (gi) |gj| {
                for (gj) |*gk| gk.clearRetainingCapacity();
            }
        }
        for (self.rooms) |room| {
            const map = self.maps_by_room[room][is_mundane];
            for (0..n) |i| {
                for (0..n) |j| {
                    const ij = i * n + j;
                    if (is_mundane != 0) {
                        for (dir_i, dir_j) |di, dj| {
                            const idi = @as(i32, @intCast(i)) + di;
                            const jdj = @as(i32, @intCast(j)) + dj;
                            const out_of_bounds = ( //
                                idi < 0 or jdj < 0 //
                                or idi >= n or jdj >= n);
                            if (out_of_bounds) continue;
                            const ni: usize = @intCast(idi);
                            const nj: usize = @intCast(jdj);
                            if (map[ni][nj] == '#') continue;
                            // first recursion, just make it shortcut to a
                            // target border
                            const zi: usize = 0;
                            const zj: usize = n - 1;
                            const zizj = zi * n + zj;
                            const zborder = self.border_by_pos[zizj];
                            const d: usize = 1;
                            try graph[room][ij][zborder].append(
                                gpa,
                                .init(ni, nj, zi, zj, d),
                            );
                        }
                        continue;
                    }
                    // try all borders from `aroom` to `broom`.
                    for (self.all_borders) |sbor| {
                        const ar = map[i][j];
                        const a = self.maps_by_room[ar][0];
                        if (a[sbor.i][sbor.j] == '#') continue;
                        const sisj = sbor.i * n + sbor.j;
                        const sborp = self.border_by_pos[sisj];
                        for (self.all_borders) |zbor| {
                            if (a[zbor.i][zbor.j] == '#') continue;
                            for (dir_i, dir_j) |di, dj| {
                                var cidi = @as(i32, @intCast(zbor.i)) + di;
                                var cjdj = @as(i32, @intCast(zbor.j)) + dj;
                                var flipped = false;
                                if (cidi < 0) {
                                    cidi = @intCast(n - 1);
                                    flipped = true;
                                }
                                if (cjdj < 0) {
                                    cjdj = @intCast(n - 1);
                                    flipped = true;
                                }
                                if (cidi >= n) {
                                    cidi = 0;
                                    flipped = true;
                                }
                                if (cjdj >= n) {
                                    cjdj = 0;
                                    flipped = true;
                                }
                                if (!flipped) continue;
                                const still_border = ( //
                                    cidi == 0 or cidi == n - 1 //
                                    or cjdj == 0 or cjdj == n - 1);
                                if (!still_border) continue;
                                const ci: usize = @intCast(cidi);
                                const cj: usize = @intCast(cjdj);

                                const idi = @as(i32, @intCast(i)) + di;
                                const jdj = @as(i32, @intCast(j)) + dj;
                                const out_of_bounds = ( //
                                    idi < 0 or jdj < 0 //
                                    or idi >= n or jdj >= n);
                                if (out_of_bounds) continue;
                                const ni: usize = @intCast(idi);
                                const nj: usize = @intCast(jdj);

                                const br = map[ni][nj];
                                const b = self.maps_by_room[br][0];
                                if (b[ci][cj] == '#') continue;

                                const zizj = zbor.i * n + zbor.j;
                                const zborp = self.border_by_pos[zizj];
                                const d = dist_memo[ar][sborp][zborp][zizj];
                                if (d == inf) continue;
                                try graph[room][ij][sborp].append(
                                    gpa,
                                    .init(ni, nj, ci, cj, d + 1),
                                );
                            }
                        }
                    }
                }
            }
        }
    }
    const DijkstraQueue = std.PriorityQueue(DjState, void, DjState.less);
    fn dijkstra(
        self: *const Self,
        first_recursion: bool,
        room: u8,
        start: Pos,
        graph: EdgesByRoomPosBorder,
        pq: *DijkstraQueue,
        dist_memo: DistByRoomBorderZBorderPos,
    ) !void {
        const n = self.n;
        const startistartj = start.i * n + start.j;
        const gpa = self.gpa;
        const sborder = self.border_by_pos[start.i * n + start.j];
        var memo = dist_memo[room][sborder];
        if (first_recursion) {
            const zi: usize = 0;
            const zj: usize = n - 1;
            const zizj = zi * n + zj;
            // this needs to be different from below because in this case we
            // have no internal positions. Just start.i and start.j.
            const zborder = self.border_by_pos[zizj];
            try pq.push(gpa, .init(start.i, start.j, zi, zj, sborder, 0));
            memo[zborder][startistartj] = 0;
        } else {
            const zroom = self.maps_by_room[room][0][start.i][start.j];
            const map = self.maps_by_room[zroom][1];
            for (self.all_borders) |pos| {
                const zi = pos.i;
                const zj = pos.j;
                if (map[zi][zj] == '#') continue;
                const zizj = zi * n + zj;
                const zborder = self.border_by_pos[zizj];
                try pq.push(
                    gpa,
                    .init(start.i, start.j, zi, zj, sborder, 0),
                );
                memo[zborder][startistartj] = 0;
            }
        }
        while (pq.pop()) |state| {
            const i = state.i;
            const j = state.j;
            const ij = i * n + j;
            const zi = state.zi;
            const zj = state.zj;
            const border = self.border_by_pos[zi * n + zj];
            const d = state.d;
            // print("{} {} {} | {} {} {} || {} {}\n", .{ sborder, i, j, zi, zj, border, d, memo[sborder][border][ij] });

            for (graph[room][ij][border].items) |edge| {
                const ninj = edge.i * n + edge.j;
                const zborder = self.border_by_pos[edge.zi * n + edge.zj];
                const newd = d + edge.d;
                if (newd >= memo[zborder][ninj]) continue;
                memo[zborder][ninj] = newd;
                try pq.push(gpa, .init(
                    edge.i,
                    edge.j,
                    edge.zi,
                    edge.zj,
                    sborder,
                    newd,
                ));
            }
        }
    }
    fn recursiveDijkstra(
        self: *const Self,
        sroom: u8,
        recursion_limit: usize,
    ) !usize {
        const gpa = self.gpa;
        const n = self.n;
        const maps_by_room = self.maps_by_room;
        var pq = DijkstraQueue.empty;
        defer pq.deinit(gpa);
        var starts = std.ArrayList(Pos).empty;
        defer starts.deinit(gpa);
        const dist_memo: DistByRoomBorderZBorderPos = try gpa.alloc(
            [][][]usize,
            alpha_size,
        );
        defer {
            for (dist_memo) |by_border| {
                for (by_border) |by_zborder| {
                    for (by_zborder) |by_pos| {
                        gpa.free(by_pos);
                    }
                    gpa.free(by_zborder);
                }
                gpa.free(by_border);
            }
            gpa.free(dist_memo);
        }
        for (dist_memo) |*by_border| {
            by_border.* = try gpa.alloc([][]usize, self.all_borders.len);
            for (by_border.*) |*by_zborder| {
                by_zborder.* = try gpa.alloc([]usize, self.all_borders.len);
                for (by_zborder.*) |*by_pos| {
                    by_pos.* = try gpa.alloc(usize, n * n);
                }
            }
        }
        const graph: EdgesByRoomPosBorder = try gpa.alloc(
            [][]std.ArrayList(Edge),
            alpha_size,
        );
        defer {
            for (graph) |gi| {
                for (gi) |gj| {
                    for (gj) |*gk| gk.deinit(gpa);
                    gpa.free(gj);
                }
                gpa.free(gi);
            }
            gpa.free(graph);
        }
        for (graph) |*gi| {
            gi.* = try gpa.alloc([]std.ArrayList(Edge), n * n);
            for (gi.*) |*gj| {
                gj.* = try gpa.alloc(std.ArrayList(Edge), self.all_borders.len);
                @memset(gj.*, .empty);
            }
        }
        for (0..recursion_limit) |ri| {
            const is_mundane: usize = if (ri == 0) 1 else 0;
            try self.fillGraph(is_mundane, dist_memo, graph);
            for (self.rooms) |room| {
                const map = maps_by_room[room][is_mundane];
                for (dist_memo[room]) |memoi| {
                    for (memoi) |memoj| {
                        @memset(memoj, inf);
                    }
                }
                starts.clearRetainingCapacity();
                for (self.all_borders) |pos| {
                    const i = pos.i;
                    const j = pos.j;
                    if (map[i][j] != '#') try starts.append(gpa, pos);
                }
                for (starts.items) |start| {
                    try self.dijkstra(
                        ri == 0,
                        room,
                        start,
                        graph,
                        &pq,
                        dist_memo,
                    );
                }
            }
        }
        var ans: usize = std.math.maxInt(usize);
        for (0..n) |i| {
            const ij = i * n + 0;
            const sborder = self.border_by_pos[ij];
            for (0..n) |ti| {
                const titj = ti * n + n - 1;
                for (0..n) |zi| {
                    const zizj = zi * n + n - 1;
                    const zborder = self.border_by_pos[zizj];
                    const d = dist_memo[sroom][sborder][zborder][titj];
                    if (d > 1000) continue;
                    // print("\t{} {} {} | {}\n", .{ i, zi, ti, d });
                    ans = @min(ans, d);
                }
            }
        }
        return ans;
    }

    fn getCell(
        self: *const Self,
        sroom: u8,
        si: usize,
        sj: usize,
        recursion_limit: usize,
    ) u8 {
        const n = self.n;
        var room = sroom;
        var curr_size = std.math.pow(usize, n, recursion_limit - 1);
        var i = si;
        var j = sj;
        for (0..recursion_limit - 1) |_| {
            const ri = i / curr_size;
            const rj = j / curr_size;
            if (ri >= n or rj >= n) unreachable;
            const next_room = self.maps_by_room[room][0][ri][rj];
            room = next_room;
            i %= curr_size;
            j %= curr_size;
            curr_size /= n;
        }
        return self.maps_by_room[room][1][i][j];
    }
    fn recursivePrint(self: *const Self, room: u8, recursion_limit: usize) void {
        const n = self.n;
        const final_n = std.math.pow(usize, n, recursion_limit);
        for (0..final_n) |i| {
            for (0..final_n) |j| {
                print("{c}", .{self.getCell(room, i, j, recursion_limit)});
            }
            print("\n", .{});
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

    var schematic = try Schematic.init(gpa, input_string);
    defer schematic.deinit();
    print("schematic:\n{f}", .{schematic});

    const ans = try schematic.recursiveDijkstra('T', 2);
    print("ans: {}\n", .{ans});
}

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

const dir_count = 4;
const dir_i: [dir_count]i32 = .{ -1, 0, 1, 0 };
const dir_j: [dir_count]i32 = .{ 0, 1, 0, -1 };

const Schematic = struct {
    const Self = @This();

    gpa: Allocator,
    n: usize,
    rooms: []u8,
    maps_by_room: [][][][]u8,
    graph: [][256][256]std.AutoHashMap(usize, usize),
    exit_by_room: [][]usize,

    fn init(gpa: Allocator, input: []const u8) !Schematic {
        var lines_it = std.mem.tokenizeScalar(u8, input, '\n');
        // ignore "Room..."
        _ = lines_it.next();
        // ignore "\n"
        const n = lines_it.next().?.len;

        const maps_by_room = try gpa.alloc([][][]u8, 256);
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

        // Build graph
        const graph = try gpa.alloc(
            [256][256]std.AutoHashMap(usize, usize),
            n * n,
        );
        for (graph) |*g| {
            for (g) |*gi| {
                for (gi) |*gj| {
                    gj.* = .init(gpa);
                }
            }
        }

        const State = struct {
            i: usize,
            j: usize,
            d: usize,
            fn init(i: usize, j: usize, d: usize) @This() {
                return .{ .i = i, .j = j, .d = d };
            }
        };
        var queue = std.Deque(State).empty;
        defer queue.deinit(gpa);
        var starts_by_room = try gpa.alloc(std.ArrayList(usize), 256);
        @memset(starts_by_room, .empty);
        defer gpa.free(starts_by_room);
        defer for (starts_by_room) |*stars| stars.deinit(gpa);
        for (rooms.items) |room| {
            starts_by_room[room] = .empty;
            const starts = &starts_by_room[room];
            const map = maps_by_room[room][1];
            for (0..n) |i| {
                if (map[i][0] == '.') try starts.append(
                    gpa,
                    i * n + 0,
                );
                if (map[i][n - 1] == '.') try starts.append(
                    gpa,
                    i * n + n - 1,
                );
            }
            for (0..n) |j| {
                if (map[0][j] == '.') try starts.append(
                    gpa,
                    0 * n + j,
                );
                if (map[n - 1][j] == '.') try starts.append(
                    gpa,
                    (n - 1) * n + j,
                );
            }
        }
        var visited = try gpa.alloc(bool, n * n);
        defer gpa.free(visited);
        for (rooms.items) |room| {
            const starts = &starts_by_room[room];
            const map = maps_by_room[room][1];
            for (starts.items) |sisj| {
                while (queue.len > 0) {
                    _ = queue.popFront();
                }
                @memset(visited, false);
                const si = sisj / n;
                const sj = sisj % n;
                try queue.pushBack(gpa, .init(si, sj, 0));
                while (queue.popFront()) |state| {
                    const i = state.i;
                    const j = state.j;
                    const ij = i * n + j;
                    const d = state.d;

                    if (visited[ij]) continue;
                    visited[ij] = true;

                    const is_border = ( //
                        i == 0 or i == n - 1 //
                        or j == 0 or j == n - 1);
                    if (is_border) {
                        for (rooms.items) |other_room| {
                            for (dir_i, dir_j) |di, dj| {
                                var ii = @as(i32, @intCast(i)) + di;
                                var jj = @as(i32, @intCast(j)) + dj;
                                if (ii < 0) ii = @intCast(n - 1);
                                if (jj < 0) jj = @intCast(n - 1);
                                if (ii >= n) ii = 0;
                                if (jj >= n) jj = 0;
                                const ni: usize = @intCast(ii);
                                const nj: usize = @intCast(jj);
                                const still_border = ( //
                                    ni == 0 or ni == n - 1 //
                                    or nj == 0 or nj == n - 1);
                                const is_wall = ( //
                                    maps_by_room[other_room][1][ni][nj] == '#');
                                if (!still_border or is_wall) continue;
                                const ninj = ni * n + nj;
                                _ = try graph[sisj][room][other_room].getOrPutValue(
                                    ninj,
                                    d + 1,
                                );
                            }
                        }
                    }

                    for (dir_i, dir_j) |di, dj| {
                        const ii = @as(i32, @intCast(i)) + di;
                        const jj = @as(i32, @intCast(j)) + dj;
                        if (ii < 0 or ii >= n or jj < 0 or jj >= n) continue;
                        const ni: usize = @intCast(ii);
                        const nj: usize = @intCast(jj);
                        if (map[ni][nj] == '#') continue;
                        try queue.pushBack(gpa, .init(ni, nj, d + 1));
                    }
                }
            }
        }

        // Build exit_by_room
        const exit_by_room = try gpa.alloc([]usize, 256);
        for (exit_by_room) |*ei| {
            ei.* = try gpa.alloc(usize, n * n);
        }
        for (rooms.items) |room| {
            const map = maps_by_room[room][1];
            for (starts_by_room[room].items) |sisj| {
                while (queue.len > 0) {
                    _ = queue.popFront();
                }
                @memset(visited, false);
                const si = sisj / n;
                const sj = sisj % n;
                try queue.pushBack(gpa, .init(si, sj, 0));
                while (queue.popFront()) |state| {
                    const i = state.i;
                    const j = state.j;
                    const ij = i * n + j;
                    const d = state.d;

                    if (visited[ij]) continue;
                    visited[ij] = true;

                    if (j == n - 1) {
                        exit_by_room[room][sisj] = d;
                        break;
                    }

                    for (dir_i, dir_j) |di, dj| {
                        const ii = @as(i32, @intCast(i)) + di;
                        const jj = @as(i32, @intCast(j)) + dj;
                        if (ii < 0 or ii >= n or jj < 0 or jj >= n) continue;
                        const ni: usize = @intCast(ii);
                        const nj: usize = @intCast(jj);
                        if (map[ni][nj] == '#') continue;
                        try queue.pushBack(gpa, .init(ni, nj, d + 1));
                    }
                }
            }
        }

        return .{
            .gpa = gpa,
            .n = n,
            .rooms = try rooms.toOwnedSlice(gpa),
            .maps_by_room = maps_by_room,
            .graph = graph,
            .exit_by_room = exit_by_room,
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
        for (self.graph) |*g| {
            for (g) |*gi| {
                for (gi) |*gj| {
                    gj.deinit();
                }
            }
        }
        self.gpa.free(self.graph);
        for (self.exit_by_room) |ei| {
            self.gpa.free(ei);
        }
        self.gpa.free(self.exit_by_room);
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
        try writer.print("{c:-<39}\n", .{'-'});
        try writer.print("Graph:\n", .{});
        for (self.rooms) |room| {
            for (self.rooms) |other_room| {
                for (self.graph, 0..) |mat, ij| {
                    const si = ij / self.n;
                    const sj = ij % self.n;
                    var it = mat[room][other_room].iterator();
                    while (it.next()) |el| {
                        const i = el.key_ptr.* / self.n;
                        const j = el.key_ptr.* % self.n;
                        try writer.print("{c} ({},{}) -[{}]> {c} ({},{})\n", .{
                            room,           si,         sj,
                            el.value_ptr.*, other_room, i,
                            j,
                        });
                    }
                }
            }
        }
    }

    const DjState = struct {
        ei: usize,
        ej: usize,
        i: usize,
        j: usize,
        d: usize,
        fn init(ei: usize, ej: usize, i: usize, j: usize, d: usize) DjState {
            return .{ .ei = ei, .ej = ej, .i = i, .j = j, .d = d };
        }
        fn less(_: void, a: DjState, b: DjState) std.math.Order {
            return std.math.order(a.d, b.d);
        }
    };
    // fn buildGraph(
    //     self: *const Self,
    //     graph: [][256][256]std.AutoHashMap(usize, usize),
    // ) !void {
    //     const n = self.n;
    //     var new_graph = try self.gpa.alloc(
    //         [256][256]std.AutoHashMap(usize, usize),
    //         n * n,
    //     );
    //     defer self.gpa.free(new_graph);
    //     for (new_graph) |*g| {
    //         for (g) |*gi| {
    //             for (gi) |*gj| {
    //                 gj.* = .init(self.gpa);
    //             }
    //         }
    //     }
    //     defer for (new_graph) |*g| {
    //         for (g) |*gi| {
    //             for (gi) |*gj| {
    //                 gj.deinit();
    //             }
    //         }
    //     };

    //     const gpa = self.gpa;
    //     const maps_by_room = self.maps_by_room;
    //     const map = self.maps_by_room[sroom][0];
    //     var pq = std.PriorityQueue(DjState, void, DjState.less).empty;
    //     defer pq.deinit(gpa);
    //     for (0..n) |ei| {
    //         for (0..n) |i| {
    //             if (maps_by_room[map[ei][0]][1][i][0] == '#') continue;
    //             try pq.push(gpa, .init(ei, 0, i, 0, 0));
    //         }
    //     }
    //     while (pq.pop()) |state| {
    //         const ei = state.ei;
    //         const ej = state.ej;
    //         const room = map[ei][ej];
    //         const i = state.i;
    //         const j = state.j;
    //         const ij = i * n + j;
    //         const d = state.d;
    //         if (ej == n - 1) {
    //             // only add this at first recursion!
    //             return d + self.exit_by_room[room][ij];
    //         }

    //         for (dir_i, dir_j, 0..) |di, dj, dir| {
    //             const ii = @as(i32, @intCast(ei)) + di;
    //             const jj = @as(i32, @intCast(ej)) + dj;
    //             if (ii < 0 or ii >= n or jj < 0 or jj >= n) continue;
    //             const nei: usize = @intCast(ii);
    //             const nej: usize = @intCast(jj);
    //             const nroom = map[nei][nej];
    //             var it = graph[ij][room][nroom].iterator();
    //             while (it.next()) |el| {
    //                 const ni = el.key_ptr.* / n;
    //                 const nj = el.key_ptr.* % n;
    //                 const valid = switch (dir) {
    //                     0 => ni == n - 1, // up
    //                     1 => nj == 0, // right
    //                     2 => ni == 0, // down
    //                     3 => nj == n - 1, // left
    //                     else => unreachable,
    //                 };
    //                 if (!valid) continue;
    //                 const nd = d + el.value_ptr.*;
    //                 try pq.push(gpa, .init(nei, nej, ni, nj, nd));
    //             }
    //         }
    //     }
    // }
    fn recursiveDijkstra(
        self: *const Self,
        sroom: u8,
        _: usize,
    ) !usize {
        const gpa = self.gpa;
        const maps_by_room = self.maps_by_room;
        const graph = self.graph;
        const n = self.n;
        const map = self.maps_by_room[sroom][0];
        var pq = std.PriorityQueue(DjState, void, DjState.less).empty;
        defer pq.deinit(gpa);
        for (0..n) |ei| {
            for (0..n) |i| {
                if (maps_by_room[map[ei][0]][1][i][0] == '#') continue;
                try pq.push(gpa, .init(ei, 0, i, 0, 0));
            }
        }
        while (pq.pop()) |state| {
            const ei = state.ei;
            const ej = state.ej;
            const room = map[ei][ej];
            const i = state.i;
            const j = state.j;
            const ij = i * n + j;
            const d = state.d;
            if (ej == n - 1) {
                // only add this at first recursion!
                return d + self.exit_by_room[room][ij];
            }

            for (dir_i, dir_j, 0..) |di, dj, dir| {
                const ii = @as(i32, @intCast(ei)) + di;
                const jj = @as(i32, @intCast(ej)) + dj;
                if (ii < 0 or ii >= n or jj < 0 or jj >= n) continue;
                const nei: usize = @intCast(ii);
                const nej: usize = @intCast(jj);
                const nroom = map[nei][nej];
                var it = graph[ij][room][nroom].iterator();
                while (it.next()) |el| {
                    const ni = el.key_ptr.* / n;
                    const nj = el.key_ptr.* % n;
                    const valid = switch (dir) {
                        0 => ni == n - 1, // up
                        1 => nj == 0, // right
                        2 => ni == 0, // down
                        3 => nj == n - 1, // left
                        else => unreachable,
                    };
                    if (!valid) continue;
                    const nd = d + el.value_ptr.*;
                    try pq.push(gpa, .init(nei, nej, ni, nj, nd));
                }
            }
        }
        unreachable;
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

    const ans = try schematic.recursiveDijkstra('T', 1);
    print("ans: {}\n", .{ans});
}

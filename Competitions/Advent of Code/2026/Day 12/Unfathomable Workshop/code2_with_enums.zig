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

const alpha_size = 256;

const Direction = enum(u2) {
    const Self = @This();
    up = 0,
    right = 1,
    down = 2,
    left = 3,
    fn opposite(self: *const Self) Direction {
        return opposite_dir[@backingInt(self.*)];
    }
};
const directions = std.enums.values(Direction);
const dir_count = directions.len;
const dir_i: [dir_count]i32 = .{ -1, 0, 1, 0 };
const dir_j: [dir_count]i32 = .{ 0, 1, 0, -1 };
const opposite_dir: [dir_count]Direction = .{ .down, .left, .up, .right };

const pint = u32;
const Pos = struct {
    const Self = @This();
    i: pint,
    j: pint,
    fn init(i: pint, j: pint) Pos {
        return .{ .i = i, .j = j };
    }
    fn castInit(i: usize, j: usize) Pos {
        return .{ .i = @intCast(i), .j = @intCast(j) };
    }
    fn move(self: *const Self, dir: Direction, limit: pint) ?Pos {
        const dir_id = @backingInt(dir);
        const di = dir_i[dir_id];
        const dj = dir_j[dir_id];
        const ii = @as(i32, @intCast(self.i)) + di;
        const jj = @as(i32, @intCast(self.j)) + dj;
        if (ii < 0 or jj < 0 or ii >= limit or jj >= limit) return null;
        return .{ .i = @intCast(ii), .j = @intCast(jj) };
    }
};

const Schematic = struct {
    const Self = @This();

    gpa: Allocator,
    n: pint,
    rooms: []u8,
    maps_by_room: [][][][]u8,
    border_by_dir: [dir_count]Pos,

    fn init(gpa: Allocator, input: []const u8) !Schematic {
        var lines_it = std.mem.tokenizeScalar(u8, input, '\n');
        // ignore "Room..."
        _ = lines_it.next();
        // ignore "\n"
        const n: pint = @intCast(lines_it.next().?.len);

        lines_it.reset();
        var maps_by_room = try gpa.alloc([][][]u8, alpha_size);
        var rooms = std.ArrayList(u8).empty;
        defer rooms.deinit(gpa);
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

        const mid = n / 2;
        return .{
            .gpa = gpa,
            .n = n,
            .rooms = try rooms.toOwnedSlice(gpa),
            .maps_by_room = maps_by_room,
            .border_by_dir = .{
                .init(0, mid), // up
                .init(mid, n - 1), // right
                .init(n - 1, mid), // down
                .init(mid, 0), // left
            },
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

    fn getCell(
        self: *const Self,
        sroom: u8,
        si: usize,
        sj: usize,
        recursion_limit: u32,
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
    fn recursivePrint(self: *const Self, room: u8, recursion_limit: u32) void {
        print("recursivePrint({}):\n", .{recursion_limit});
        const n = self.n;
        const final_n = std.math.pow(usize, n, recursion_limit);
        for (0..final_n) |i| {
            for (0..final_n) |j| {
                print("{c}", .{self.getCell(room, i, j, recursion_limit)});
            }
            print("\n", .{});
        }
    }

    fn dfs(hehe: [][]u8, done: [][]bool, i: usize, j: usize, d: usize) bool {
        const is_border = i == 0 or j == 0 or i == hehe.len - 1 or j == hehe.len - 1;
        if (done[i][j]) return false;
        done[i][j] = true;
        if (is_border and d > 0) {
            hehe[i][j] = 'O';
            return true;
        }
        for (dir_i, dir_j) |di, dj| {
            const ii = @as(i32, @intCast(i)) + di;
            const jj = @as(i32, @intCast(j)) + dj;
            if (ii < 0 or jj < 0 or ii >= hehe.len or jj >= hehe.len) continue;
            const ni = @as(usize, @intCast(ii));
            const nj = @as(usize, @intCast(jj));
            if (hehe[ni][nj] == '#') continue;
            if (dfs(hehe, done, ni, nj, d + 1)) {
                hehe[i][j] = 'O';
                return true;
            }
        }
        return false;
    }
    fn playground(self: *const Self) !void {
        const gpa = self.gpa;
        const n = self.n;
        const recursion_limit = 2;
        const total_size = std.math.pow(usize, n, recursion_limit);
        // const maps_by_room = self.maps_by_room;
        for (self.rooms) |room| {
            print("room: {c}\n", .{room});
            const hehe = try gpa.alloc([]u8, total_size);
            for (hehe, 0..) |*line, i| {
                line.* = try gpa.alloc(u8, total_size);
                for (line.*, 0..) |*c, j| {
                    c.* = self.getCell(room, i, j, recursion_limit);
                }
            }
            defer {
                for (hehe) |line| gpa.free(line);
                gpa.free(hehe);
            }
            const done = try gpa.alloc([]bool, total_size);
            for (done) |*line| {
                line.* = try gpa.alloc(bool, total_size);
            }
            defer {
                for (done) |line| gpa.free(line);
                gpa.free(done);
            }
            for (hehe, 0..) |line, i| {
                for (line, 0..) |*c, j| {
                    const is_border = i == 0 or j == 0 or i == hehe.len - 1 or j == hehe.len - 1;
                    if (!is_border) continue;
                    if (c.* == '.' and dfs(hehe, done, i, j, 0)) {
                        c.* = 'O';
                    }
                }
            }
            for (hehe, 0..) |line, i| {
                for (line, 0..) |c, j| {
                    const is_border = i == 0 or j == 0 or i == hehe.len - 1 or j == hehe.len - 1;
                    if (!is_border) continue;
                    if (c != 'O') continue;
                    const mid = total_size / 2;
                    if (i == 0 and j == mid) continue;
                    if (i == total_size - 1 and j == mid) continue;
                    if (i == mid and j == 0) continue;
                    if (i == mid and j == total_size - 1) continue;
                    unreachable;
                }
            }
            for (hehe) |line| {
                print("{s}\n", .{line});
            }
            print("{c:-<79}\n", .{'-'});
        }
    }

    const DistMemoKey = struct {
        recursion: u32,
        room: u8,
        start_side: Direction,
        final_side: Direction,
        final_pos: Pos,
        fn init(
            recursion: u32,
            room: u8,
            start_side: Direction,
            final_side: Direction,
            final_pos: Pos,
        ) DistMemoKey {
            return .{
                .recursion = recursion,
                .room = room,
                .start_side = start_side,
                .final_side = final_side,
                .final_pos = final_pos,
            };
        }
    };
    const DistMemo = std.AutoHashMap(DistMemoKey, usize);
    const GraphKey = struct {
        recursion: u32,
        room: u8,
        side: Direction,
        pos: Pos,
        fn init(recursion: u32, room: u8, side: Direction, pos: Pos) GraphKey {
            return .{
                .recursion = recursion,
                .room = room,
                .side = side,
                .pos = pos,
            };
        }
    };
    const Edge = struct {
        dist: usize,
        side: Direction,
        pos: Pos,
        fn init(dist: usize, side: Direction, pos: Pos) Edge {
            return .{ .dist = dist, .side = side, .pos = pos };
        }
    };
    const Graph = std.AutoHashMap(GraphKey, std.ArrayList(Edge));
    const DijkstraState = struct {
        dist: usize,
        side: Direction,
        pos: Pos,
        fn init(dist: usize, side: Direction, pos: Pos) DijkstraState {
            return .{ .dist = dist, .side = side, .pos = pos };
        }
        fn less(_: void, a: DijkstraState, b: DijkstraState) std.math.Order {
            return std.math.order(a.dist, b.dist);
        }
    };
    fn dijkstra(
        self: *const Self,
        recursion: u32,
        room: u8,
        start_side: Direction,
        start_pos: Pos,
        graph: *Graph,
        dist_memo: *DistMemo,
    ) !void {
        const gpa = self.gpa;
        var pq = std.PriorityQueue(
            DijkstraState,
            void,
            DijkstraState.less,
        ).empty;
        try pq.push(gpa, .init(0, start_side, start_pos));
        try dist_memo.put(
            .init(recursion, room, start_side, start_side, start_pos),
            0,
        );
        defer pq.deinit(gpa);
        while (pq.pop()) |state| {
            const dist = state.dist;
            const side = state.side;
            const pos = state.pos;
            const edges = graph.get(
                .init(recursion, room, side, pos),
            ) orelse continue;
            for (edges.items) |edge| {
                const new_dist = dist + edge.dist;
                const it = try dist_memo.getOrPut(
                    .init(recursion, room, start_side, edge.side, edge.pos),
                );
                if (it.found_existing and it.value_ptr.* <= new_dist) continue;
                it.value_ptr.* = new_dist;
                try pq.push(gpa, .init(new_dist, edge.side, edge.pos));
            }
        }
    }
    fn buildGraph(
        self: *const Self,
        recursion: u32,
        room: u8,
        graph: *Graph,
        dist_memo: *DistMemo,
    ) !void {
        const gpa = self.gpa;
        const n = self.n;
        const is_mundane: u1 = if (recursion == 0) 1 else 0;
        const map = self.maps_by_room[room][is_mundane];
        for (0..n) |i| {
            for (0..n) |j| {
                if (map[i][j] == '#') continue;
                const pos = Pos.castInit(i, j);
                for (directions) |side| {
                    const edges = (try graph.getOrPutValue(
                        .init(recursion, room, side, pos),
                        .empty,
                    )).value_ptr;
                    // internal (side to side) edges
                    // This is where everything would explode if we didn't get
                    // the nice property of only having connections on 4 sides.
                    for (directions) |other_side| {
                        if (other_side == side) continue;
                        const dist = ( //
                            if (recursion > 0)
                                dist_memo.get(.init(
                                    recursion - 1,
                                    map[i][j],
                                    side,
                                    other_side,
                                    self.border_by_dir[@backingInt(other_side)],
                                )) orelse continue
                            else
                                0);
                        try edges.append(
                            gpa,
                            .init(dist, other_side, pos),
                        );
                    }

                    // external edges
                    const npos = Pos.castInit(i, j).move(
                        side,
                        n,
                    ) orelse continue;
                    if (map[npos.i][npos.j] == '#') continue;
                    const opposite_side = side.opposite();
                    try edges.append(
                        gpa,
                        .init(1, opposite_side, npos),
                    );
                }
            }
        }
    }
    fn recursiveDijkstra(
        self: *const Self,
        start_room: u8,
        recursion_limit: u32,
    ) !usize {
        const n = self.n;
        print(
            "recursiveDijkstra: iterations: {} | size: {} -> {}\n",
            .{ recursion_limit, n, std.math.pow(usize, n, recursion_limit) },
        );
        const gpa = self.gpa;
        const border_by_dir = self.border_by_dir;
        var dist_memo = DistMemo.init(gpa);
        defer dist_memo.deinit();
        var graph = Graph.init(gpa);
        defer {
            var vit = graph.valueIterator();
            while (vit.next()) |v| v.deinit(gpa);
            graph.deinit();
        }

        for (0..recursion_limit) |bri| {
            const ri: u32 = @intCast(bri);
            for (self.rooms) |room| {
                try self.buildGraph(ri, room, &graph, &dist_memo);
                for (border_by_dir, directions) |pos, side| {
                    try self.dijkstra(ri, room, side, pos, &graph, &dist_memo);
                }
            }
            const res = dist_memo.get(
                .init(ri, start_room, .left, .right, border_by_dir[1]),
            ) orelse unreachable;
            print(
                "\titeration {} | exit from {c} = {} steps\n",
                .{ ri, start_room, res },
            );
        }

        const ans = dist_memo.get(
            .init(
                recursion_limit - 1,
                start_room,
                .left,
                .right,
                border_by_dir[1],
            ),
        ) orelse unreachable;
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

    var schematic = try Schematic.init(gpa, input_string);
    defer schematic.deinit();
    print("schematic:\n{f}", .{schematic});
    schematic.recursivePrint('T', 2);

    // try schematic.playground();

    const recursion_limit: u32 = 10;
    const ans = try schematic.recursiveDijkstra('T', recursion_limit);
    print("ans: {}\n", .{ans});
}

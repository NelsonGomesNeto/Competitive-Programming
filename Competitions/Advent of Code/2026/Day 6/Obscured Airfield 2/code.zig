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

const LightingSystem = struct {
    const Self = @This();

    gpa: Allocator,
    graph: [][]const usize,

    fn expandToFit(
        gpa: Allocator,
        graph: *std.ArrayList(std.ArrayList(usize)),
        size: usize,
    ) !void {
        if (graph.items.len >= size) return;
        try graph.appendNTimes(
            gpa,
            .empty,
            size - graph.items.len,
        );
    }
    fn init(gpa: Allocator, input: []const u8) !LightingSystem {
        var graph = std.ArrayList(std.ArrayList(usize)).empty;
        defer graph.deinit(gpa);
        var lines_it = std.mem.tokenizeScalar(u8, input, '\n');
        while (lines_it.next()) |line| {
            var u_edges_it = std.mem.tokenizeScalar(u8, line, '-');
            const u = parseInt(usize, u_edges_it.next().?) - 1;
            try expandToFit(gpa, &graph, u + 1);
            var edges_it = std.mem.tokenizeScalar(u8, u_edges_it.next().?, ',');
            while (edges_it.next()) |v_str| {
                const v = parseInt(usize, v_str) - 1;
                try expandToFit(gpa, &graph, v + 1);
                try graph.items[u].append(gpa, @intCast(v));
                try graph.items[v].append(gpa, @intCast(u));
            }
        }
        const final_graph: [][]const usize = try gpa.alloc(
            []const usize,
            graph.items.len,
        );
        for (graph.items, final_graph) |*edges, *final_edges| {
            final_edges.* = try edges.toOwnedSlice(gpa);
        }
        return .{ .gpa = gpa, .graph = final_graph };
    }

    fn deinit(self: *Self) void {
        for (self.graph) |edges| {
            self.gpa.free(edges);
        }
        self.gpa.free(self.graph);
        self.* = undefined;
    }

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        try writer.print("graph:\n", .{});
        for (self.graph, 0..) |edges, u| {
            try writer.print("{}:", .{u});
            for (edges) |v| {
                try writer.print(" {}", .{v});
            }
            try writer.print("\n", .{});
        }
    }

    fn CenterLight(self: *const Self) !usize {
        print("CenterLight:\n", .{});
        const graph = self.graph;
        const inf = std.math.maxInt(usize);
        const dist: [][]usize = try self.gpa.alloc([]usize, graph.len);
        defer self.gpa.free(dist);
        for (dist) |*disti| {
            disti.* = try self.gpa.alloc(usize, graph.len);
            @memset(disti.*, inf);
        }
        defer {
            for (dist) |disti| {
                self.gpa.free(disti);
            }
        }

        for (graph, 0..) |edges, u| {
            dist[u][u] = 0;
            for (edges) |v| {
                dist[u][v] = 1;
            }
        }
        // Floyd-Warshall \o/
        // TODO: Understand why this works?
        // I mean, what if dist[u][w] is not ready by the time we need it at
        // dist[u][v]?
        // In this case, n*Dijkstras would be faster but oh well.
        for (0..graph.len) |w| {
            if (graph[w].len == 0) continue;
            for (0..graph.len) |u| {
                if (graph[u].len == 0) continue;
                for (0..graph.len) |v| {
                    if (graph[v].len == 0) continue;
                    // u->w->v
                    const is_path = ( //
                        dist[u][w] < inf //
                        and dist[w][v] < inf);
                    if (!is_path) continue;
                    dist[u][v] = @min(dist[u][v], dist[u][w] + dist[w][v]);
                }
            }
        }

        var ci: usize = 0;
        var corners: [4]usize = undefined;
        for (graph, 0..) |edges, u| {
            if (edges.len != 2) continue;
            corners[ci] = u;
            ci += 1;
        }
        const context = .{
            .fixed_corner = corners[0],
            .dist = dist,
        };
        std.mem.sort(usize, &corners, context, struct {
            fn lessThan(ctx: @TypeOf(context), a: usize, b: usize) bool {
                return ( //
                    ctx.dist[ctx.fixed_corner][a] //
                    < ctx.dist[ctx.fixed_corner][b]);
            }
        }.lessThan);
        print("\tcorners: {any}\n", .{corners});

        const vertices_with_connections = vertices_with_connections: {
            var cnt: usize = 0;
            for (graph) |edges| {
                cnt += if (edges.len > 0) 1 else 0;
            }
            break :vertices_with_connections cnt;
        };
        const box_size = std.math.sqrt(vertices_with_connections);
        print("\tbox_size: {} | vertices_with_connections {}\n", .{
            box_size,
            vertices_with_connections,
        });
        const box: [][]usize = try self.gpa.alloc([]usize, box_size);
        defer self.gpa.free(box);
        for (box) |*line| {
            line.* = try self.gpa.alloc(usize, box_size);
        }
        defer {
            for (box) |line| {
                self.gpa.free(line);
            }
        }
        box[0][0] = corners[0];
        box[0][box.len - 1] = corners[1];
        box[box.len - 1][0] = corners[2];
        box[box.len - 1][box.len - 1] = corners[3];
        for (box, 0..) |line, i| {
            for (line, 0..) |*p, j| {
                // which of the vertices is exactly at the expected distance
                // from the corners?
                const expected_dist: [4]usize = .{
                    i + j, // top_left
                    i + (box_size - j - 1), // top_right
                    (box_size - i - 1) + j, // bottom_left
                    (box_size - i - 1) + (box_size - j - 1), // bottom_right
                };
                p.* = for (0..graph.len) |u| {
                    const all_valid = for (corners, expected_dist) |c, d| {
                        if (dist[c][u] != d) break false;
                    } else true;
                    if (all_valid) break u;
                } else unreachable;
            }
        }
        print("\tbox:\n", .{});
        const Pos = struct { i: usize, j: usize };
        var required_pieces: []Pos = try self.gpa.alloc(Pos, graph.len);
        defer self.gpa.free(required_pieces);
        for (box, 0..) |line, i| {
            for (line, 0..) |u, j| {
                required_pieces[u] = .{ .i = i, .j = j };
                if (j > 0) print("|", .{});
                print("{d: >4}", .{u + 1});
            }
            print("\n", .{});
        }
        print("\trequired_pieces: {any}\n", .{required_pieces[0..3]});
        print("\ttarget (2026): {any}\n", .{required_pieces[2025]});
        const center = box[@divTrunc(box_size, 2)][@divTrunc(box_size, 2)];
        return center;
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

    var lighting_system = try LightingSystem.init(gpa, input_string);
    defer lighting_system.deinit();
    print("lighting_system:\n{f}", .{lighting_system});
    const ans = try lighting_system.CenterLight() + 1;
    print("ans: {}\n", .{ans});
}

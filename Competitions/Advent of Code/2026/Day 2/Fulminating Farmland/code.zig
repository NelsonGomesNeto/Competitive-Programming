const std = @import("std");
const Allocator = std.mem.Allocator;

var stdout_buffer: [4096]u8 = undefined;
var stdout: *std.Io.Writer = undefined;

var stdin_buffer: [4096]u8 = undefined;
var stdin: *std.Io.Reader = undefined;

const waypoints: []const u8 = "roygbv";
const distance: [256][256]i32 = buildDistance();
fn buildDistance() [256][256]i32 {
    var position_by_waypoint: [256]i32 = undefined;
    for (waypoints, 0..) |w, i| {
        position_by_waypoint[w] = @as(i32, i);
    }
    var dist: [256][256]i32 = undefined;
    for (waypoints) |current| {
        for (waypoints) |next| {
            var d = position_by_waypoint[next] - position_by_waypoint[current];
            if (d <= 0) d = @as(i32, waypoints.len) + d;
            dist[current][next] = d;
        }
    }
    return dist;
}

fn print(comptime format: []const u8, args: anytype) void {
    stdout.print(format, args) catch unreachable;
    stdout.flush() catch unreachable;
}

fn parseInt(comptime T: type, string: []const u8) T {
    return std.fmt.parseInt(T, string, 10) catch unreachable;
}

const Robot = struct {
    const Self = @This();

    instructions: []const u8,

    fn init(instructions: []const u8) Robot {
        return .{ .instructions = instructions };
    }

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        try writer.print("instructions: {s}\n", .{self.instructions});
    }

    fn walk(self: *const Self) i32 {
        var current: u8 = 'r';
        var d: i32 = 0;
        for (self.instructions) |next| {
            d += distance[current][next];
            current = next;
        }
        return d;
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

    var lines_it = std.mem.tokenizeScalar(u8, input_string, '\n');
    while (lines_it.next()) |instructions| {
        const robot = Robot.init(instructions);
        print("robot:\n{f}", .{robot});

        const ans = robot.walk();
        print("ans: {d}\n", .{ans});

        const separator: [80]u8 = @splat('-');
        print("{s}\n", .{separator});
    }
}

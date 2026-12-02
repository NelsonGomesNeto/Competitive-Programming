const std = @import("std");
const Allocator = std.mem.Allocator;

var stdout_buffer: [4096]u8 = undefined;
var stdout: *std.Io.Writer = undefined;

var stdin_buffer: [4096]u8 = undefined;
var stdin: *std.Io.Reader = undefined;

const waypoints: []const u8 = "roygbv";
const position_by_waypoint = buildPositionByWaitpoint();
fn buildPositionByWaitpoint() [256]i32 {
    var pw: [256]i32 = undefined;
    for (waypoints, 0..) |w, i| {
        pw[w] = @as(i32, i);
    }
    return pw;
}
const distance = buildDistance();
fn buildDistance() [256][256]i32 {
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
const prev_by_waypoint = buildPrevByWaitpoint();
fn buildPrevByWaitpoint() [256]u8 {
    var pw: [256]u8 = undefined;
    for (waypoints, 0..) |w, i| {
        var prev = @as(i32, i) - 1;
        if (prev < 0) prev = @as(i32, waypoints.len) - 1;
        pw[w] = waypoints[prev];
    }
    return pw;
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

    fn walk(self: *const Self, gpa: Allocator) i32 {
        var cnt_by_instruction: [256]i32 = @splat(0);
        for (self.instructions) |i| {
            cnt_by_instruction[i] += 1;
        }
        // TODO: bubble error up?
        var new_instructions = gpa.alloc(
            u8,
            self.instructions.len,
        ) catch unreachable;
        defer gpa.free(new_instructions);

        var current: u8 = 'r';
        var d: i32 = 0;
        for (0..self.instructions.len) |i| {
            var next = current;
            while (cnt_by_instruction[next] == 0) {
                next = prev_by_waypoint[next];
            }
            d += distance[current][next];
            cnt_by_instruction[next] -= 1;
            new_instructions[i] = next;
            current = next;
        }
        print("\tnew_instructions: {s}\n", .{new_instructions});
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

        const ans = robot.walk(gpa);
        print("ans: {d}\n", .{ans});

        const separator: [80]u8 = @splat('-');
        print("{s}\n", .{separator});
    }
}

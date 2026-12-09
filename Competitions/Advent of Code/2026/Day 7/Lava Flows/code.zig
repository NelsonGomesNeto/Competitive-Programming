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

const Pos = struct {
    const Self = @This();

    x: i32,
    y: i32,

    fn init(input: []const u8) Pos {
        var value_it = std.mem.tokenizeScalar(u8, input, ',');
        return .{
            .x = parseInt(i32, value_it.next().?),
            .y = parseInt(i32, value_it.next().?),
        };
    }

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        try writer.print("{},{}", .{ self.x, self.y });
    }

    fn add(self: *const Self, other: Pos) Pos {
        return .{ .x = self.x + other.x, .y = self.y + other.y };
    }
    fn div(self: *const Self, d: i32) Pos {
        return .{ .x = @divTrunc(self.x, d), .y = @divTrunc(self.y, d) };
    }
};
const Point = struct {
    const Self = @This();

    name: []const u8,
    instruction: *Instruction = undefined,
    pos: ?Pos = null,
};
const Instruction = struct {
    const Self = @This();
    const Op = enum {
        equal,
        delta,
        between,
    };

    p: *Point,
    delta: ?Pos = null,
    a: ?*Point = null,
    b: ?*Point = null,
    op: Op = undefined,

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        try writer.print("{s} ", .{self.p.name});
        switch (self.op) {
            .equal => try writer.print("is at {f}", .{self.p.pos.?}),
            .delta => try writer.print("is {f} from {s}", .{
                self.delta.?,
                self.a.?.name,
            }),
            .between => try writer.print("is between {s} and {s}", .{
                self.a.?.name,
                self.b.?.name,
            }),
        }
    }
};
const Map = struct {
    const Self = @This();

    gpa: Allocator,
    instructions: []Instruction,
    point_by_name: std.StringHashMap(*Point),
    points: []Point,

    fn init(gpa: Allocator, input: []const u8) !Map {
        // Add all names.
        var names = std.StringHashMap(void).init(gpa);
        defer names.deinit();
        var lines_it = std.mem.tokenizeScalar(u8, input, '\n');
        var instructions_count: usize = 0;
        while (lines_it.next()) |line| : (instructions_count += 1) {
            var instruction_it = std.mem.tokenizeScalar(u8, line, ' ');

            _ = try names.getOrPutValue(instruction_it.next().?, {});

            // skip "is"
            _ = instruction_it.next();

            const op = instruction_it.next().?;
            if (op[0] == 'a') {
                // no points to add
            } else if (op[0] == 'b') {
                _ = try names.getOrPutValue(instruction_it.next().?, {});
                // skip "and"
                _ = instruction_it.next();
                _ = try names.getOrPutValue(instruction_it.next().?, {});
            } else { // delta
                // skip "from"
                _ = instruction_it.next();
                _ = try names.getOrPutValue(instruction_it.next().?, {});
            }
        }

        // Add all points.
        var points = try gpa.alloc(Point, names.count());
        var names_it = names.keyIterator();
        var pi: usize = 0;
        while (names_it.next()) |name| : (pi += 1) {
            points[pi] = .{ .name = name.* };
        }
        var point_by_name = std.StringHashMap(*Point).init(gpa);
        for (points) |*point| {
            try point_by_name.put(point.name, point);
        }

        // Add instructions.
        var instructions = try gpa.alloc(Instruction, instructions_count);
        var ii: usize = 0;
        lines_it.reset();
        while (lines_it.next()) |line| : (ii += 1) {
            var instruction_it = std.mem.tokenizeScalar(u8, line, ' ');

            var p = point_by_name.get(instruction_it.next().?).?;
            var instruction: Instruction = .{ .p = p };

            // skip "is"
            _ = instruction_it.next();

            const op = instruction_it.next().?;
            if (op[0] == 'a') {
                p.pos = Pos.init(instruction_it.next().?);
                instruction.op = .equal;
            } else if (op[0] == 'b') {
                const a = point_by_name.get(instruction_it.next().?).?;
                // skip "and"
                _ = instruction_it.next();
                const b = point_by_name.get(instruction_it.next().?).?;
                instruction.a = a;
                instruction.b = b;
                instruction.op = .between;
            } else { // delta
                const delta = Pos.init(op);
                // skip "from"
                _ = instruction_it.next();
                const a = point_by_name.get(instruction_it.next().?).?;
                instruction.delta = delta;
                instruction.a = a;
                instruction.op = .delta;
            }

            instructions[ii] = instruction;
            p.instruction = &instructions[ii];
        }

        return .{
            .gpa = gpa,
            .instructions = instructions,
            .point_by_name = point_by_name,
            .points = points,
        };
    }

    fn deinit(self: *Self) void {
        self.gpa.free(self.instructions);
        self.point_by_name.deinit();
        self.gpa.free(self.points);
        self.* = undefined;
    }

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        try writer.print("instructions:\n", .{});
        for (self.instructions) |instruction| {
            try writer.print("\t{f}\n", .{instruction});
        }
    }

    fn getPos(self: *const Self, p: *Point) Pos {
        if (p.pos) |pos| return pos;
        p.pos = switch (p.instruction.op) {
            .equal => unreachable,
            .delta => self.getPos(p.instruction.a.?).add(p.instruction.delta.?),
            .between => between: {
                const a = self.getPos(p.instruction.a.?);
                const b = self.getPos(p.instruction.b.?);
                break :between a.add(b).div(2);
            },
        };
        return p.pos.?;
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

    var map = try Map.init(gpa, input_string);
    defer map.deinit();
    print("map:\n{f}", .{map});
    const shovel = map.point_by_name.get("SHOVEL").?;
    const ans = map.getPos(shovel);
    print("ans: {f}\n", .{ans});
}

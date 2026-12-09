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
    fn sub(self: *const Self, other: Pos) Pos {
        return .{ .x = self.x - other.x, .y = self.y - other.y };
    }
    fn div(self: *const Self, d: i32) Pos {
        return .{ .x = @divTrunc(self.x, d), .y = @divTrunc(self.y, d) };
    }
};
const Point = struct {
    const Self = @This();

    name: []const u8,
    instructions: std.ArrayList(*Instruction) = .empty,
    pos: ?Pos = null,
    rev_instructions: std.ArrayList(*Instruction) = .empty,
    i: usize,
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
            points[pi] = .{ .name = name.*, .i = pi };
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
            instructions[ii] = .{ .p = p };
            var instruction = &instructions[ii];
            try p.instructions.append(gpa, instruction);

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
                try a.rev_instructions.append(gpa, instruction);
                instruction.b = b;
                try b.rev_instructions.append(gpa, instruction);
                instruction.op = .between;
            } else { // delta
                const delta = Pos.init(op);
                // skip "from"
                _ = instruction_it.next();
                const a = point_by_name.get(instruction_it.next().?).?;
                instruction.delta = delta;
                instruction.a = a;
                try a.rev_instructions.append(gpa, instruction);
                instruction.op = .delta;
            }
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
        for (self.points) |*point| {
            point.rev_instructions.deinit(self.gpa);
            point.instructions.deinit(self.gpa);
        }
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

    fn resolveAllPos(self: *const Self) !void {
        // var pending = std.Deque(*Point).empty;
        // defer pending.deinit(self.gpa);
        // for (self.points) |*point| {
        //     try pending.pushBack(self.gpa, point);
        // }
        const points = self.points;
        var pending_count: usize = points.len;
        for (points) |*p| {
            if (p.pos == null) continue;
            pending_count -= 1;
        }
        var prev_pending_count = pending_count;
        while (pending_count > 0) {
            print("pending_count: {}\n", .{pending_count});
            for (points) |*p| {
                for (p.instructions.items) |instruction| {
                    if (p.pos) |pos| {
                        switch (instruction.op) {
                            .equal => break,
                            .delta => {
                                const a = instruction.a.?;
                                if (a.pos != null) continue;
                                a.pos = pos.sub(instruction.delta.?);
                                pending_count -= 1;
                            },
                            .between => {
                                var a = instruction.a.?;
                                var b = instruction.b.?;
                                if (a.pos == null and b.pos == null) continue;
                                if (a.pos != null and b.pos != null) continue;
                                if (a.pos == null) std.mem.swap(*Point, &a, &b);
                                const delta = p.pos.?.sub(a.pos.?);
                                b.pos = p.pos.?.add(delta);
                                pending_count -= 1;
                            },
                        }
                    } else {
                        p.pos = switch (instruction.op) {
                            .equal => break,
                            .delta => delta: {
                                if (instruction.a.?.pos) |a| {
                                    break :delta a.add(instruction.delta.?);
                                } else {
                                    break :delta null;
                                }
                            },
                            .between => between: {
                                if (instruction.a.?.pos == null) {
                                    break :between null;
                                }
                                if (instruction.b.?.pos == null) {
                                    break :between null;
                                }
                                const a = instruction.a.?.pos.?;
                                const b = instruction.b.?.pos.?;
                                break :between a.add(b).div(2);
                            },
                        };
                        if (p.pos != null) pending_count -= 1;
                    }
                }
            }
            if (pending_count == prev_pending_count) break;
            prev_pending_count = pending_count;
        }

        // const x = self.point_by_name.get("X").?;
        // var visited = std.StringHashMap(void).init(self.gpa);
        // defer visited.deinit();
        // try self.dfsPrint(&visited, x, 0);

        try self.printEquations();
    }
    fn printEquations(self: *const Self) !void {
        for (self.instructions) |i| {
            switch (i.op) {
                .equal => {
                    print("{s} = {{{f}}}\n", .{ i.p.name, i.p.pos.? });
                },
                .delta => {
                    print("{s} = {s} + {{{f}}}\n", .{
                        i.p.name,
                        i.a.?.name,
                        i.delta.?,
                    });
                },
                .between => {
                    print("{s} = ({s} + {s}) / 2\n", .{
                        i.p.name,
                        i.a.?.name,
                        i.b.?.name,
                    });
                },
            }
        }
        const results = try self.gpa.alloc(Pos, self.instructions.len);
        defer self.gpa.free(results);
        for (self.instructions, results) |i, *r| {
            const hehe = try self.gpa.alloc(i32, self.points.len);
            defer self.gpa.free(hehe);
            @memset(hehe, 0);
            switch (i.op) {
                .equal => {
                    hehe[i.p.i] = 1;
                    r.* = i.p.pos.?;
                },
                .delta => {
                    hehe[i.p.i] = 1;
                    hehe[i.a.?.i] = -1;
                    r.* = i.delta.?;
                },
                .between => {
                    hehe[i.p.i] = 2;
                    hehe[i.a.?.i] = -1;
                    hehe[i.b.?.i] = -1;
                    r.* = .{ .x = 0, .y = 0 };
                },
            }
            for (hehe, 0..) |a, fuck| {
                if (fuck > 0) print(" ", .{});
                print("{}", .{a});
            }
            print("\n", .{});
        }
        for (results, 0..) |a, fuck| {
            if (fuck > 0) print(" ", .{});
            print("({},{})", .{ a.x, a.y });
        }
        print("\n", .{});
    }
    fn dfsPrint(
        self: *const Self,
        visited: *std.StringHashMap(void),
        p: *Point,
        depth: usize,
    ) !void {
        const it = try visited.getOrPut(p.name);
        if (it.found_existing) return;

        for (0..depth) |_| print("\t", .{});
        print("{s}", .{p.name});
        if (p.pos) |pos| print(" ({f})", .{pos});
        print(" | {}", .{p.instructions.items.len});
        print("\n", .{});

        // if (p.pos != null) return;

        for (p.instructions.items) |instruction| {
            switch (instruction.op) {
                .equal => {},
                .delta => {
                    try self.dfsPrint(visited, instruction.a.?, depth + 1);
                },
                .between => {
                    try self.dfsPrint(visited, instruction.a.?, depth + 1);
                    try self.dfsPrint(visited, instruction.b.?, depth + 1);
                },
            }
        }

        for (0..depth) |_| print("\t", .{});
        print("rev {s}", .{p.name});
        if (p.pos) |pos| print(" ({f})", .{pos});
        print(" | {}", .{p.rev_instructions.items.len});
        print("\n", .{});
        for (p.rev_instructions.items) |i| {
            try self.dfsPrint(visited, i.p, depth + 1);
        }
    }

    // fn getPos(self: *const Self, p: *Point) Pos {
    //     if (p.pos) |pos| return pos;
    //     if (p.instruction == null) {
    //         print("wtf: {s}\n", .{p.name});
    //     }
    //     const instruction = p.instruction.?;
    //     p.pos = switch (instruction.op) {
    //         .equal => unreachable,
    //         .delta => self.getPos(instruction.a.?).add(instruction.delta.?),
    //         .between => between: {
    //             const a = self.getPos(instruction.a.?);
    //             const b = self.getPos(instruction.b.?);
    //             break :between a.add(b).div(2);
    //         },
    //     };
    //     return p.pos.?;
    // }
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

    try map.resolveAllPos();
    const shovel = map.point_by_name.get("SHOVEL").?;
    // const shovel_pos = map.getPos(shovel);
    print("shovel id: {}\n", .{shovel.i});
    const x = map.point_by_name.get("X").?;
    print("x id: {}", .{x.i});
    // const x_pos = map.getPos(x);
    // print("x_pos: {f}\n", .{x_pos});
    // const ans = x_pos;
    // print("ans: {f}\n", .{ans});
}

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

const max_display_value = 10_000;

const Microwave = struct {
    const Self = @This();
    const Button = struct {
        const ButtonSelf = @This();
        const Op = enum { append, multiply, divide, replace, oct, bksp };

        op: Op,
        a: ?i32 = null,
        b: ?i32 = null,

        fn init(input: []const u8) Button {
            const button_str = input[1 .. input.len - 1];
            if (button_str.len == 1) {
                return .{ .op = .append, .a = parseInt(i32, button_str[0..1]) };
            } else if (button_str[0] == '*') {
                return .{
                    .op = .multiply,
                    .a = parseInt(i32, button_str[1..2]),
                };
            } else if (button_str[0] == '/') {
                return .{ .op = .divide, .a = parseInt(i32, button_str[1..2]) };
            } else if (button_str[0] == 'o') {
                return .{ .op = .oct };
            } else if (button_str[0] == 'b') {
                return .{ .op = .bksp };
            } else {
                return .{
                    .op = .replace,
                    .a = parseInt(i32, button_str[0..1]),
                    .b = parseInt(i32, button_str[3..4]),
                };
            }
        }

        pub fn format(
            self: *const ButtonSelf,
            writer: *std.Io.Writer,
        ) !void {
            try writer.print("[", .{});
            switch (self.op) {
                Op.append => try writer.print("{}", .{self.a.?}),
                Op.multiply => try writer.print("*{}", .{self.a.?}),
                Op.divide => try writer.print("/{}", .{self.a.?}),
                Op.replace => try writer.print("{}->{}", .{
                    self.a.?,
                    self.b.?,
                }),
                Op.oct => try writer.print("oct", .{}),
                Op.bksp => try writer.print("bksp", .{}),
            }
            try writer.print("]", .{});
        }

        fn Press(self: *const ButtonSelf, curr: i32) i32 {
            const next = switch (self.op) {
                Op.append => curr * 10 + self.a.?,
                Op.multiply => curr * self.a.?,
                Op.divide => @divFloor(curr, self.a.?),
                Op.replace => rep: {
                    if (curr == 0 and self.a.? == 0) {
                        break :rep self.b.?;
                    }
                    var result = curr;
                    var tmp = curr;
                    var p: i32 = 1;
                    while (tmp != 0) : ({
                        tmp = @divFloor(tmp, 10);
                        p *= 10;
                    }) {
                        if (@rem(tmp, 10) != self.a.?) continue;
                        result -= p * self.a.?;
                        result += p * self.b.?;
                    }
                    break :rep result;
                },
                Op.oct => oct: {
                    var result: i32 = 0;
                    var p: i32 = 1;
                    var tmp = curr;
                    while (tmp != 0) : ({
                        tmp = @divFloor(tmp, 8);
                        p *= 10;
                    }) {
                        result += p * @rem(tmp, 8);
                    }
                    break :oct result;
                },
                Op.bksp => @divFloor(curr, 10),
            };
            return if (next < max_display_value) next else curr;
        }
    };

    gpa: Allocator,
    buttons: []const Button,

    fn init(gpa: Allocator, input: []const u8) !Microwave {
        var button_it = std.mem.tokenizeScalar(u8, input, ' ');
        var buttons = std.ArrayList(Button).empty;
        while (button_it.next()) |button| {
            try buttons.append(gpa, .init(button));
        }
        return .{ .gpa = gpa, .buttons = try buttons.toOwnedSlice(gpa) };
    }

    fn deinit(self: *Self) void {
        self.gpa.free(self.buttons);
        self.* = undefined;
    }

    pub fn format(
        self: *const Self,
        writer: *std.Io.Writer,
    ) !void {
        try writer.print("\tbuttons:", .{});
        for (self.buttons) |button| {
            try writer.print(" {f}", .{button});
        }
        try writer.print("\n", .{});
    }

    const Combinations = std.ArrayList(std.ArrayList(*const Button));
    const NumberToCombinations = std.AutoHashMap(
        i32,
        Combinations,
    );
    fn numberToCombinationsEntryLess(
        _: void,
        a: NumberToCombinations.Entry,
        b: NumberToCombinations.Entry,
    ) bool {
        return a.key_ptr.* < b.key_ptr.*;
    }
    fn TryAll(
        self: *const Self,
        number_to_combinations: *NumberToCombinations,
    ) !void {
        const State = struct {
            curr: i32,
            combination: std.ArrayList(*const Button),
        };
        var queue = std.Deque(State).empty;
        defer queue.deinit(self.gpa);
        defer {
            while (queue.popBack()) |state| {
                var hehe = state.combination;
                defer hehe.deinit(self.gpa);
            }
        }
        try queue.pushBack(self.gpa, .{ .curr = 0, .combination = .empty });
        while (queue.popFront()) |state| {
            const curr = state.curr;
            var combination = state.combination;
            defer combination.deinit(self.gpa);

            // Save how to each `curr` or return if we already found a faster
            // way.
            const combinations = try number_to_combinations.getOrPutValue(
                curr,
                .empty,
            );
            if (combinations.value_ptr.items.len > 0) continue;
            try combinations.value_ptr.append(
                self.gpa,
                try combination.clone(self.gpa),
            );

            for (self.buttons) |*button| {
                try combination.append(self.gpa, button);
                defer _ = combination.pop();
                const next = button.Press(curr);
                if (next == curr) continue;
                try queue.pushBack(self.gpa, .{
                    .curr = next,
                    .combination = try combination.clone(self.gpa),
                });
            }
        }
    }
    fn AllNumbers(self: *const Self) !i32 {
        print("AllNumbers:\n", .{});

        var number_to_combinations = NumberToCombinations.init(self.gpa);
        defer number_to_combinations.deinit();
        defer {
            var combinations_it = number_to_combinations.valueIterator();
            while (combinations_it.next()) |combination| {
                for (combination.items) |*buttons| {
                    buttons.deinit(self.gpa);
                }
                combination.deinit(self.gpa);
            }
        }
        try self.TryAll(
            &number_to_combinations,
        );

        var number_to_combinations_it = number_to_combinations.iterator();
        var sorted_ntc = std.ArrayList(NumberToCombinations.Entry).empty;
        defer sorted_ntc.deinit(self.gpa);
        while (number_to_combinations_it.next()) |entry| {
            try sorted_ntc.append(self.gpa, entry);
        }
        std.mem.sort(
            NumberToCombinations.Entry,
            sorted_ntc.items,
            {},
            numberToCombinationsEntryLess,
        );

        var ans: i32 = 0;
        for (sorted_ntc.items) |entry| {
            const number = entry.key_ptr.*;
            const combinations = entry.value_ptr.*;
            const combination = combinations.items[0].items;
            print("{}: ({}) ", .{ number, combination.len });
            for (combination[0..@min(20, combination.len)]) |button| {
                print("{f}", .{button.*});
            }
            if (combination.len > 20) print("...{} presses", .{combination.len});
            print("\n", .{});
            ans += number;
        }
        for (0..max_display_value) |i| {
            if (number_to_combinations.getEntry(@intCast(i))) |_| {
                continue;
            }
            print("missing: {}\n", .{i});
        }
        return ans;
    }
};

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    var stdout_writer = std.Io.File.stdout().writer(io, &stdout_buffer);
    stdout = &stdout_writer.interface;
    var stdin_reader = std.Io.File.stdin().reader(io, &stdin_buffer);
    stdin = &stdin_reader.interface;

    const input_string = try stdin.allocRemaining(gpa, .unlimited);
    defer gpa.free(input_string);

    var microwave = try Microwave.init(gpa, input_string);
    defer microwave.deinit();
    print("microwave:\n{f}", .{microwave});
    const ans = try microwave.AllNumbers();
    print("ans: {}\n", .{ans});
}

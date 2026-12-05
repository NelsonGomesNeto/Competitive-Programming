const std = @import("std");
const Allocator = std.mem.Allocator;

var stdout_buffer: [4096]u8 = undefined;
var stdout: *std.Io.Writer = undefined;

var stdin_buffer: [4096]u8 = undefined;
var stdin: *std.Io.Reader = undefined;

const max_button_presses: i32 = 3;

fn print(comptime format: []const u8, args: anytype) void {
    stdout.print(format, args) catch unreachable;
    stdout.flush() catch unreachable;
}

fn parseInt(comptime T: type, string: []const u8) T {
    return std.fmt.parseInt(T, string, 10) catch unreachable;
}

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
            switch (self.op) {
                Op.append => try writer.print("|{}|", .{self.a.?}),
                Op.multiply => try writer.print("|*{}|", .{self.a.?}),
                Op.divide => try writer.print("|/{}|", .{self.a.?}),
                Op.replace => try writer.print("|{}->{}|", .{
                    self.a.?,
                    self.b.?,
                }),
                Op.oct => try writer.print("|oct|", .{}),
                Op.bksp => try writer.print("|bksp|", .{}),
            }
        }

        fn Press(self: *const ButtonSelf, curr: i32) i32 {
            switch (self.op) {
                Op.append => {
                    return curr * 10 + self.a.?;
                },
                Op.multiply => {
                    return curr * self.a.?;
                },
                Op.divide => {
                    return @divFloor(curr, self.a.?);
                },
                Op.replace => {
                    if (curr == 0 and self.a.? == 0) {
                        return self.b.?;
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
                    return result;
                },
                Op.oct => {
                    var result: i32 = 0;
                    var p: i32 = 1;
                    var tmp = curr;
                    while (tmp != 0) : ({
                        tmp = @divFloor(tmp, 8);
                        p *= 10;
                    }) {
                        result += p * @rem(tmp, 8);
                    }
                    return result;
                },
                Op.bksp => {
                    return @divFloor(curr, 10);
                },
            }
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
        i: i32,
        curr: i32,
        combination: *std.ArrayList(*const Button),
        number_to_combinations: *NumberToCombinations,
    ) !void {
        const combinations = try number_to_combinations.getOrPutValue(
            curr,
            .empty,
        );
        try combinations.value_ptr.append(
            self.gpa,
            try combination.clone(self.gpa),
        );
        if (i == max_button_presses) {
            return;
        }
        for (self.buttons) |*button| {
            try combination.append(self.gpa, button);
            try self.TryAll(
                i + 1,
                button.Press(curr),
                combination,
                number_to_combinations,
            );
            _ = combination.pop();
        }
    }
    // A BFS would be much better but I wanted to give recursion a try.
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
        var tmp_combination = std.ArrayList(*const Button).empty;
        defer tmp_combination.deinit(self.gpa);
        try self.TryAll(
            0,
            0,
            &tmp_combination,
            &number_to_combinations,
        );
        var number_to_combinations_it = number_to_combinations.iterator();
        var ans: i32 = 0;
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
        for (sorted_ntc.items) |entry| {
            const number = entry.key_ptr.*;
            const combinations = entry.value_ptr.*;
            print("{}:\n", .{number});
            for (combinations.items) |combination| {
                print("\t", .{});
                for (combination.items, 0..) |button, i| {
                    if (i > 0) print(" ", .{});
                    print("{f}", .{button.*});
                }
                print("\n", .{});
            }
            ans += number;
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

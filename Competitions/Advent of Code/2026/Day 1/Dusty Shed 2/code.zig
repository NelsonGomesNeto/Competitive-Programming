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

const Inventory = struct {
    const Self = @This();

    gpa: Allocator,
    items: std.ArrayList(i32),

    pub fn init(gpa: Allocator, input_string: []const u8) Inventory {
        var lines_it = std.mem.tokenizeScalar(u8, input_string, '\n');
        var items = std.ArrayList(i32).empty;
        while (lines_it.next()) |item| {
            items.append(gpa, parseInt(i32, item)) catch unreachable;
        }
        return .{ .gpa = gpa, .items = items };
    }

    pub fn deinit(self: *Self) void {
        self.items.deinit(self.gpa);
        self.* = undefined;
    }

    // pub fn toString(self: *const Self) []const u8 {
    // }

    const CountAndId = struct {
        count: i32,
        id: i32,
        pub fn asc(_: void, l: CountAndId, r: CountAndId) bool {
            return l.count < r.count;
        }
        pub fn desc(_: void, l: CountAndId, r: CountAndId) bool {
            return l.count > r.count;
        }
    };
    pub fn ThreeMostFrequent(self: *const Self) i32 {
        var count_by_id = std.AutoHashMap(i32, i32).init(self.gpa);
        defer count_by_id.deinit();
        for (self.items.items) |id| {
            // TODO: bubble errors up?
            const count = count_by_id.getOrPutValue(id, 0) catch unreachable;
            count.value_ptr.* += 1;
        }

        var count_and_ids = std.ArrayList(CountAndId).empty;
        defer count_and_ids.deinit(self.gpa);
        var iterator = count_by_id.iterator();
        while (iterator.next()) |it| {
            // TODO: bubble errors up?
            count_and_ids.append(self.gpa, .{
                .count = it.value_ptr.*,
                .id = it.key_ptr.*,
            }) catch unreachable;
        }
        std.mem.sort(CountAndId, count_and_ids.items, {}, CountAndId.asc);

        print("\tthree_most_frequent: {any}\n", .{count_and_ids.items[0..3]});
        var ans: i32 = 1;
        for (count_and_ids.items[0..3]) |count_and_id| {
            ans *= count_and_id.id;
        }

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

    var inventory = Inventory.init(gpa, input_string);
    // TODO: to string?
    print("inventory:\n\titems: {any}\n", .{inventory.items.items});
    const ans = inventory.ThreeMostFrequent();
    print("ans: {}\n", .{ans});
    defer inventory.deinit();

    // var array = try readArray(io, gpa);
    // defer gpa.free(array);
}

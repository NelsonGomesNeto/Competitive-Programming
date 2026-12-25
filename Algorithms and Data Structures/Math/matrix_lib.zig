const std = @import("std");
const Allocator = std.mem.Allocator;

pub fn Matrix(comptime T: type, comptime dimensions_count: usize) type {
    if (dimensions_count < 2) {
        unreachable;
    }
    return struct {
        const Self = @This();

        data: []T,
        dimensions: [dimensions_count]usize,
        offset_mult: [dimensions_count]usize,

        pub fn init(
            gpa: Allocator,
            dimensions: [dimensions_count]usize,
            value: T,
        ) !Self {
            var offset_mult: [dimensions_count]usize = undefined;
            var size: usize = 1;
            var i: usize = dimensions.len;
            while (i > 0) {
                i -= 1;
                offset_mult[i] = size;
                size *= dimensions[i];
            }

            const data = try gpa.alloc(T, size);
            @memset(data, value);

            return .{
                .data = data,
                .dimensions = dimensions,
                .offset_mult = offset_mult,
            };
        }
        pub fn deinit(self: *Self, gpa: Allocator) void {
            gpa.free(self.data);
            self.* = undefined;
        }
        fn calcOffset(
            self: *const Self,
            indices: [dimensions_count]usize,
        ) usize {
            var offset: usize = 0;
            inline for (indices, self.offset_mult) |i, mult| {
                offset += i * mult;
            }
            return offset;
        }
        pub fn get(self: *const Self, indices: [dimensions_count]usize) T {
            return self.data[self.calcOffset(indices)];
        }
        pub fn set(
            self: *const Self,
            indices: [dimensions_count]usize,
            value: T,
        ) void {
            self.data[self.calcOffset(indices)] = value;
        }
        pub fn getSlice(
            self: *const Self,
            comptime slice_dim: usize,
            indices: [slice_dim]usize,
        ) []T {
            var tmp_indices: [dimensions_count]usize = undefined;
            @memcpy(tmp_indices[0..slice_dim], &indices);
            @memset(tmp_indices[slice_dim..], 0);
            const lo = self.calcOffset(tmp_indices);
            inline for (slice_dim..dimensions_count) |i| {
                tmp_indices[i] = self.dimensions[i] - 1;
            }
            const hi = self.calcOffset(tmp_indices);
            return self.data[lo .. hi + 1];
        }
    };
}

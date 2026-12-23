//! Extensions to the standard library.

const std = @import("std");
const assert = std.debug.assert;

/// An array with a compile-time known capacity. This is meant for smallish
/// arrays that are fine to be copied by value and can be allocated on
/// the stack.
pub fn BoundedArray(comptime T: type, comptime buffer_capacity: u16) type {
    return struct {
        items: [buffer_capacity]T = undefined,
        len: u16 = 0,

        const capacity = buffer_capacity;
        const Self = @This();

        /// Return the slice of the allocated slices.
        pub fn constSlice(self: *const Self) []const T {
            return self.items[0..self.len];
        }

        /// Return the slice of the allocated slices.
        pub fn slice(self: *Self) []T {
            return self.items[0..self.len];
        }

        /// Push adds the given item to the list. This asserts the list has
        /// enough remaining capacity.
        pub fn push(self: *Self, item: T) void {
            assert(self.len < buffer_capacity);
            self.items[self.len] = item;
            self.len += 1;
        }

        /// Return the last item in the list. This asserts the list has at
        /// least one item.
        pub fn pop(self: *Self) T {
            assert(self.len > 0);
            self.len -= 1;

            return self.items[self.len];
        }

        /// Reset the array so that it has no elements.
        pub fn reset(self: *Self) void {
            self.len = 0;
        }
    };
}

/// Return `a - b`.
pub fn subDuration(a: std.Io.Duration, b: std.Io.Duration) std.Io.Duration {
    return .fromNanoseconds(a.nanoseconds - b.nanoseconds);
}

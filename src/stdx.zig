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

/// Strip all whitespace from the given string. Whitespace includes spaces,
/// tabs and newlines.
pub fn strip(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, &[_]u8{ ' ', '\t', '\n' });
}

/// Report if the given strings are equal.
pub fn streql(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}

/// Get the union's enum type from the given string.
pub fn stringToUnionEnum(comptime T: type, tag_name: []const u8) ?UnionEnum(T) {
    const Tag = UnionEnum(T);

    return std.meta.stringToEnum(Tag, tag_name);
}

fn UnionEnum(comptime T: type) type {
    return @typeInfo(T).@"union".tag_type.?;
}

/// A writer that can be shared across threads. The caller is responsible
/// for acquiring and releasing the lock before using the actual writer.
pub const SharedWriter = struct {
    mu: std.Io.Mutex,
    inner: *std.Io.Writer,

    pub fn init(w: *std.Io.Writer) SharedWriter {
        return .{
            .inner = w,
            .mu = .init,
        };
    }

    pub fn lock(w: *SharedWriter, io: std.Io) !void {
        try w.mu.lock(io);
    }

    pub fn lockUnancelable(w: *SharedWriter, io: std.Io) !void {
        try w.mu.lockUncancelable(io);
    }

    pub fn unlock(w: *SharedWriter, io: std.Io) void {
        w.mu.unlock(io);
    }

    pub fn toManaged(w: *SharedWriter, io: std.Io) SharedWriterManaged {
        return .{
            .inner = w,
            .io = io,
        };
    }
};

/// The same as `SharedWriter` except the `io` is stored within the writer.
pub const SharedWriterManaged = struct {
    io: std.Io,
    inner: *SharedWriter,

    pub fn lock(w: SharedWriterManaged) !void {
        try w.inner.lock(w.io);
    }

    pub fn lockUnancelable(w: SharedWriterManaged) !void {
        try w.inner.lockUnancelable(w.io);
    }

    pub fn unlock(w: SharedWriterManaged) void {
        w.inner.unlock(w.io);
    }
};

const std = @import("std");
const assert = std.debug.assert;
const testing = std.testing;

const t = @import("types.zig");

const Bitboard = @This();

const Bitset = std.bit_set.Integer(64);

bitset: Bitset = .empty,

/// Return a Bitboard with the square marked as occupied.
pub fn initSquare(sq: t.Square) Bitboard {
    var bb = Bitboard{};
    bb.set(sq);

    return bb;
}

/// Return a Bitboard with all the squares in the given file marked as occupied.
fn initFile(f: t.File) Bitboard {
    var bb = Bitboard{};
    for (t.Rank.values) |r| {
        bb.set(.init(r, f));
    }

    return bb;
}

pub fn initRank(r: t.Rank) Bitboard {
    var bb = Bitboard{};
    for (t.File.values) |f| {
        bb.set(.init(r, f));
    }

    return bb;
}

fn initMask(m: Bitset.MaskInt) Bitboard {
    return .{ .bitset = .{ .mask = m } };
}

pub fn set(bb: *Bitboard, sq: t.Square) void {
    bb.bitset.set(@backingInt(sq));
}

pub fn unset(bb: *Bitboard, sq: t.Square) void {
    bb.bitset.unset(@backingInt(sq));
}

pub fn isSet(bb: Bitboard, sq: t.Square) bool {
    return bb.bitset.isSet(@backingInt(sq));
}

pub fn firstSquare(bb: Bitboard) ?t.Square {
    if (bb.bitset.findFirstSet()) |sq| {
        return @fromBackingInt(@truncate(sq));
    }

    return null;
}

/// Return the first occupied square, if any and mark it as unocuppied.
pub fn pop(bb: *Bitboard) ?t.Square {
    if (bb.bitset.mask == 0) return null;

    const next = @ctz(bb.bitset.mask);
    bb.bitset.mask &= bb.bitset.mask - 1;

    return @fromBackingInt(@truncate(next));
}

pub fn and_(bb: Bitboard, other: Bitboard) Bitboard {
    return .{ .bitset = bb.bitset.intersectWith(other.bitset) };
}

pub fn or_(bb: Bitboard, other: Bitboard) Bitboard {
    return .{ .bitset = bb.bitset.unionWith(other.bitset) };
}

pub fn not(bb: Bitboard) Bitboard {
    return .{ .bitset = bb.bitset.complement() };
}

pub fn count(bb: Bitboard) u8 {
    return @truncate(bb.bitset.count());
}

pub fn isEmpty(bb: Bitboard) bool {
    return bb.bitset.mask == 0;
}

pub fn isNotEmpty(bb: Bitboard) bool {
    return bb.bitset.mask != 0;
}

pub fn eql(bb: Bitboard, other: Bitboard) bool {
    return bb.bitset.eql(other.bitset);
}

/// Shift the bitboard in the given direction without overflowing.
pub fn shift(bb: Bitboard, comptime dir: t.Direction) Bitboard {
    const a_file_not = comptime Bitboard.initFile(.a).not();
    const h_file_not = comptime Bitboard.initFile(.h).not();
    const rank_1_not = comptime Bitboard.initRank(.one).not();
    const rank_8_not = comptime Bitboard.initRank(.eight).not();

    return switch (dir) {
        .north => .initMask(bb.bitset.mask << 8),
        .east => Bitboard.initMask(bb.bitset.mask << 1).and_(a_file_not),
        .south => .initMask(bb.bitset.mask >> 8),
        .west => Bitboard.initMask(bb.bitset.mask >> 1).and_(h_file_not),
        .northeast => Bitboard.initMask(bb.bitset.mask << 9).and_(comptime rank_1_not.and_(a_file_not)),
        .northwest => Bitboard.initMask(bb.bitset.mask << 7).and_(comptime rank_1_not.and_(h_file_not)),
        .southeast => Bitboard.initMask(bb.bitset.mask >> 7).and_(comptime rank_8_not.and_(a_file_not)),
        .southwest => Bitboard.initMask(bb.bitset.mask >> 9).and_(comptime rank_8_not.and_(h_file_not)),
    };
}

pub fn format(bb: Bitboard, writer: *std.Io.Writer) !void {
    const ranks = t.Rank.values;
    const files = t.File.values;

    var rank_index: u8 = ranks.len - 1;
    while (rank_index < ranks.len) : (rank_index -%= 1) {
        const rank = ranks[rank_index];
        try writer.print("{d}: ", .{@as(u8, @backingInt(rank)) + 1});

        for (files) |file| {
            const square = t.Square.init(rank, file);
            const char: u8 = if (bb.isSet(square)) 'x' else '.';
            try writer.print("{c} ", .{char});
        }
        try writer.print("\n", .{});
    }

    try writer.print("   a b c d e f g h", .{});
}

fn expectEqual(expected: Bitboard, actual: Bitboard) !void {
    const expected_str = try testing.allocator.print("{f}", .{expected});
    defer testing.allocator.free(expected_str);

    const actual_str = try testing.allocator.print("{f}", .{actual});
    defer testing.allocator.free(actual_str);

    try testing.expectEqualStrings(expected_str, actual_str);
}

test "shift: north" {
    {
        const bb = Bitboard.initSquare(.a1);
        try expectEqual(Bitboard.initSquare(.a2), bb.shift(.north));
    }

    {
        const bb = Bitboard.initSquare(.a8);
        try expectEqual(Bitboard{}, bb.shift(.north));
    }
}

test "shift: east" {
    {
        const bb = Bitboard.initSquare(.a1);
        try expectEqual(Bitboard.initSquare(.b1), bb.shift(.east));
    }

    {
        const bb = Bitboard.initSquare(.h1);
        try expectEqual(Bitboard{}, bb.shift(.east));
    }
}

test "shift: south" {
    {
        const bb = Bitboard.initSquare(.a8);
        try expectEqual(Bitboard.initSquare(.a7), bb.shift(.south));
    }

    {
        const bb = Bitboard.initSquare(.a1);
        try expectEqual(Bitboard{}, bb.shift(.south));
    }
}

test "shift: west" {
    {
        const bb = Bitboard.initSquare(.h1);
        try expectEqual(Bitboard.initSquare(.g1), bb.shift(.west));
    }

    {
        const bb = Bitboard.initSquare(.a1);
        try expectEqual(Bitboard{}, bb.shift(.west));
    }
}

test "shift: northeast" {
    {
        const bb = Bitboard.initSquare(.a1);
        try expectEqual(Bitboard.initSquare(.b2), bb.shift(.northeast));
    }

    {
        const bb = Bitboard.initSquare(.h7);
        try expectEqual(Bitboard{}, bb.shift(.northeast));
    }

    {
        const bb = Bitboard.initSquare(.g8);
        try expectEqual(Bitboard{}, bb.shift(.northeast));
    }
}

test "shift: northwest" {
    {
        const bb = Bitboard.initSquare(.h1);
        try expectEqual(Bitboard.initSquare(.g2), bb.shift(.northwest));
    }

    {
        const bb = Bitboard.initSquare(.h8);
        try expectEqual(Bitboard{}, bb.shift(.northwest));
    }

    {
        const bb = Bitboard.initSquare(.a7);
        try expectEqual(Bitboard{}, bb.shift(.northwest));
    }
}

test "shift: southeast" {
    {
        const bb = Bitboard.initSquare(.c3);
        try expectEqual(Bitboard.initSquare(.d2), bb.shift(.southeast));
    }

    {
        const bb = Bitboard.initSquare(.c1);
        try expectEqual(Bitboard{}, bb.shift(.southeast));
    }

    {
        const bb = Bitboard.initSquare(.h8);
        try expectEqual(Bitboard{}, bb.shift(.southeast));
    }
}

test "shift: southwest" {
    {
        const bb = Bitboard.initSquare(.c3);
        try expectEqual(Bitboard.initSquare(.b2), bb.shift(.southwest));
    }

    {
        const bb = Bitboard.initSquare(.c1);
        try expectEqual(Bitboard{}, bb.shift(.southwest));
    }

    {
        const bb = Bitboard.initSquare(.a7);
        try expectEqual(Bitboard{}, bb.shift(.southwest));
    }
}

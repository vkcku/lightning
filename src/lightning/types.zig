//! A set of common types used throughout the engine.

const std = @import("std");
const assert = std.debug.assert;
const testing = std.testing;

pub const Direction = enum {
    north,
    east,
    south,
    west,
    northeast,
    northwest,
    southeast,
    southwest,

    pub const values = std.enums.values(Direction);

    pub fn opposite(dir: Direction) Direction {
        return switch (dir) {
            .north => .south,
            .south => .north,
            .east => .west,
            .west => .east,
            .northwest => .southeast,
            .northeast => .southwest,
            .southwest => .northeast,
            .southeast => .northwest,
        };
    }
};

pub const Side = enum {
    white,
    black,

    pub const values = std.enums.values(Side);

    pub fn forward(s: Side) Direction {
        return switch (s) {
            .white => .north,
            .black => .south,
        };
    }

    pub fn backward(s: Side) Direction {
        return switch (s) {
            .white => .south,
            .black => .north,
        };
    }

    pub fn pawnCaptures(s: Side) [2]Direction {
        return switch (s) {
            .white => [2]Direction{ .northeast, .northwest },
            .black => [2]Direction{ .southeast, .southwest },
        };
    }

    pub fn opposite(s: Side) Side {
        return switch (s) {
            .white => .black,
            .black => .white,
        };
    }

    /// Return the rank from the perspective of the current side.
    pub fn rank(s: Side, comptime r: Rank) Rank {
        return switch (s) {
            .white => r,
            .black => @fromBackingInt(@backingInt(Rank.eight) - @backingInt(r)),
        };
    }
};

pub const Piece = enum {
    pawn,
    knight,
    bishop,
    rook,
    queen,
    king,

    pub const values = std.enums.values(Piece);

    pub fn fromChar(c: u8) ?Piece {
        return switch (std.ascii.toLower(c)) {
            'p' => .pawn,
            'n' => .knight,
            'b' => .bishop,
            'r' => .rook,
            'q' => .queen,
            'k' => .king,
            else => null,
        };
    }

    pub fn toChar(p: Piece, s: Side) u8 {
        const c: u8 = switch (p) {
            .pawn => 'p',
            .knight => 'n',
            .bishop => 'b',
            .rook => 'r',
            .queen => 'q',
            .king => 'k',
        };

        return switch (s) {
            .white => std.ascii.toUpper(c),
            .black => c,
        };
    }
};

pub const Rank = enum {
    one,
    two,
    three,
    four,
    five,
    six,
    seven,
    eight,

    pub const values = std.enums.values(Rank);

    pub fn notation(r: Rank) u8 {
        return '1' + @as(u8, @backingInt(r));
    }

    pub fn fromNotation(c: u8) ?Rank {
        return std.enums.fromInt(Rank, c - '1');
    }
};

pub const File = enum {
    a,
    b,
    c,
    d,
    e,
    f,
    g,
    h,

    pub const values = std.enums.values(File);

    pub fn fromNotation(c: u8) ?File {
        return std.enums.fromInt(File, c - 'a');
    }

    pub fn notation(f: File) u8 {
        return 'a' + @as(u8, @backingInt(f));
    }
};

/// Square represents a single square on the board. The value of a1 is zero
/// while the value of h8 is 63.
pub const Square = enum(u6) {
    // The board is shown in the reverse order where white is at the top and
    // black is at the bottom. When creating an EnumArray with the Square,
    // a sorting is done when creating the type at compile time. If the
    // enum is not *defined* in an already sorted manner the sorting ends
    // up exceeding the evaluation quota.

    // zig fmt: off
    a1 = 0, b1 = 1, c1 = 2, d1 = 3, e1 = 4, f1 = 5, g1 = 6, h1 = 7,
    a2 = 8, b2 = 9, c2 = 10, d2 = 11, e2 = 12, f2 = 13, g2 = 14, h2 = 15,
    a3 = 16, b3 = 17, c3 = 18, d3 = 19, e3 = 20, f3 = 21, g3 = 22, h3 = 23,
    a4 = 24, b4 = 25, c4 = 26, d4 = 27, e4 = 28, f4 = 29, g4 = 30, h4 = 31,
    a5 = 32, b5 = 33, c5 = 34, d5 = 35, e5 = 36, f5 = 37, g5 = 38, h5 = 39,
    a6 = 40, b6 = 41, c6 = 42, d6 = 43, e6 = 44, f6 = 45, g6 = 46, h6 = 47,
    a7 = 48, b7 = 49, c7 = 50, d7 = 51, e7 = 52, f7 = 53, g7 = 54, h7 = 55,
    a8 = 56, b8 = 57, c8 = 58, d8 = 59, e8 = 60, f8 = 61, g8 = 62, h8 = 63,
    // zig fmt: on

    comptime {
        assert(@backingInt(Square.a1) == 0);
        assert(@backingInt(Square.h8) == 63);
    }

    pub fn init(r: Rank, f: File) Square {
        return @fromBackingInt(@as(u6, @backingInt(r)) * 8 + @as(u6, @backingInt(f)));
    }

    pub fn fromNotation(s: []const u8) ?Square {
        if (s.len < 2) return null;

        const r = Rank.fromNotation(s[1]) orelse return null;
        const f = File.fromNotation(s[0]) orelse return null;

        return .init(r, f);
    }

    pub fn notation(sq: Square) [2]u8 {
        return [2]u8{ sq.file().notation(), sq.rank().notation() };
    }

    pub fn rank(sq: Square) Rank {
        const r = @backingInt(sq) / 8;

        return @fromBackingInt(@truncate(r));
    }

    pub fn file(sq: Square) File {
        const f = @backingInt(sq) % 8;

        return @fromBackingInt(@truncate(f));
    }

    pub fn toRank(sq: Square, r: Rank) Square {
        return .init(r, sq.file());
    }

    pub fn shift(sq: Square, comptime dir: Direction) Square {
        return switch (dir) {
            .north => @fromBackingInt(@backingInt(sq) + 8),
            .south => @fromBackingInt(@backingInt(sq) - 8),
            .northeast => @fromBackingInt(@backingInt(sq) + 9),
            .northwest => @fromBackingInt(@backingInt(sq) + 7),
            .southeast => @fromBackingInt(@backingInt(sq) - 7),
            .southwest => @fromBackingInt(@backingInt(sq) - 9),
            else => @compileError("cannot shift square in direction: " ++ @tagName(dir)),
        };
    }

    pub const values = std.enums.values(Square);
};

test "square: rank, file and init" {
    try testing.expectEqual(.one, Square.a1.rank());
    try testing.expectEqual(.a, Square.a1.file());

    for (Square.values) |sq| {
        try testing.expectEqual(sq, Square.init(sq.rank(), sq.file()));
    }
}

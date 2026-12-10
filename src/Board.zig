const std = @import("std");
const assert = std.debug.assert;

const Bitboard = @import("Bitboard.zig");
const stdx = @import("stdx.zig");
const t = @import("types.zig");

const Board = @This();

const CastlingRights = packed struct(u4) {
    white_kingside: bool = false,
    white_queenside: bool = false,
    black_kingside: bool = false,
    black_queenside: bool = false,
};

const State = struct {
    active: t.Side = .white,
    castling: CastlingRights = .{},
    en_passant: ?t.Square = null,
    captured: ?t.Piece = null,

    halfmove_clock: u8 = 0,
    fullmove_clock: u16 = 0,

    zobrist_key: u64 = 0,

    const History = stdx.BoundedArray(State, 1024 * 2);
};

pieces: std.EnumArray(t.Piece, Bitboard) = .initFill(Bitboard{}),
sides: std.EnumArray(t.Side, Bitboard) = .initFill(Bitboard{}),
state: State = .{},
history: State.History = State.History{},

/// Initialize the board after the pieces have been set up. This also checks
/// that the invariants all hold. If the invariants do not hold, this panics.
pub fn init(b: *Board) void {
    _ = b;
    // TODO: Set the zobrist key here.
    // TODO: Check the invariants all hold.
}

pub fn setPiece(b: *Board, side: t.Side, piece: t.Piece, square: t.Square) void {
    {
        var bb = b.sides.getPtr(side);
        assert(bb.isSet(square) == false);
        bb.set(square);
    }

    {
        var bb = b.pieces.getPtr(piece);
        assert(bb.isSet(square) == false);
        bb.set(square);
    }
}

/// Return the piece at the given square for the given side.
fn pieceAt(b: *const Board, side: t.Side, square: t.Square) ?t.Piece {
    if (b.sides.getPtrConst(side).isSet(square) == false) return null;

    inline for (t.Piece.values) |p| {
        if (b.pieces.getPtrConst(p).isSet(square)) return p;
    }

    // One of the pieces MUST be present since the side bitboard indicates
    // that a piece exists on that square.
    unreachable;
}

pub fn format(b: *const Board, w: *std.Io.Writer) !void {
    const ranks = t.Rank.values;
    const files = t.File.values;

    var rank_index: u8 = ranks.len - 1;
    while (rank_index < ranks.len) : (rank_index -%= 1) {
        const rank = ranks[rank_index];
        try w.print("{d}: ", .{@as(u8, @backingInt(rank)) + 1});

        for (files) |file| {
            const square = t.Square.init(rank, file);
            const char: u8 = blk: {
                for (t.Side.values) |s| {
                    if (b.pieceAt(s, square)) |p| {
                        break :blk p.toChar(s);
                    }
                }

                break :blk '.';
            };
            try w.print("{c} ", .{char});
        }
        try w.print("\n", .{});
    }

    try w.print("   a b c d e f g h\n\n", .{});
    try w.print("state:\n", .{});
    inline for (@typeInfo(State).@"struct".field_names) |name| {
        try w.print("  {s}: {any}\n", .{ name, @field(b.state, name) });
    }
}

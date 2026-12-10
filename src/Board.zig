const std = @import("std");
const assert = std.debug.assert;
const builtin = @import("builtin");

const Bitboard = @import("Bitboard.zig");
const stdx = @import("stdx.zig");
const t = @import("types.zig");
const zobrist = @import("zobrist.zig");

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

const check_invariants = builtin.optimize == .debug or builtin.optimize == .safe or builtin.is_test;

pieces: std.EnumArray(t.Piece, Bitboard) = .initFill(Bitboard{}),
sides: std.EnumArray(t.Side, Bitboard) = .initFill(Bitboard{}),
state: State = .{},
history: State.History = State.History{},

/// Initialize the board after the pieces have been set up. This also checks
/// that the invariants all hold. If the invariants do not hold, this panics.
pub fn init(b: *Board) void {
    defer b.checkInvariantsMaybe();

    b.state.zobrist_key = b.zobristKey();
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

    b.state.zobrist_key ^= zobrist.pieceKey(side, piece, square);
}

pub fn sidePiece(b: *const Board, side: t.Side, piece: t.Piece) Bitboard {
    return b.sides.getPtrConst(side).and_(b.pieces.getPtrConst(piece).*);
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

/// Return the zobrist key for the board by calculating it from scratch.
fn zobristKey(b: *const Board) zobrist.Key {
    var key: zobrist.Key = 0;

    for (t.Side.values) |s| {
        for (t.Piece.values) |p| {
            var piece_bb = b.sidePiece(s, p);
            while (piece_bb.pop()) |sq| {
                key ^= zobrist.pieceKey(s, p, sq);
            }
        }
    }

    key ^= zobrist.castlingKey(@backingInt(b.state.castling));
    key ^= zobrist.enPassantKey(b.state.en_passant);
    key ^= zobrist.sideKey(b.state.active);

    return key;
}

/// Check the invariants if it's been enabled.
inline fn checkInvariantsMaybe(b: *const Board) void {
    if (check_invariants) b.checkInvariants();
}

/// Check the invariants are all held. If the invariants are not held, this
/// panics with `std.debug.panic`. To check the invariants only if it's
/// enabled, see `checkInvariantsMaybe`.
noinline fn checkInvariants(b: *const Board) void {
    // TODO: Check the side that just moved is not in check.

    invariant(b.state.zobrist_key == b.zobristKey());

    // piece counts
    {
        for (t.Side.values) |s| {
            for (t.Piece.values) |p| {
                const count = b.sidePiece(s, p).count();
                switch (p) {
                    .pawn => invariant(count <= 8),
                    .king => invariant(count == 1),
                    .queen => invariant(count <= 9),
                    .bishop, .knight, .rook => invariant(count <= 10),
                }
            }
        }
    }

    // side and piece bitboards are in sync
    {
        const occupancy = b.sides.getPtrConst(.white).or_(b.sides.getPtrConst(.black).*);
        var all_pieces = Bitboard{};
        for (b.pieces.values) |bb| {
            all_pieces = all_pieces.or_(bb);
        }

        invariant(occupancy.eql(all_pieces));
    }

    // pieces don't overlap
    {
        var all_pieces = Bitboard{};
        for (b.pieces.values) |bb| {
            all_pieces = all_pieces.and_(bb);
        }

        invariant(all_pieces.isEmpty());
    }

    // pawns are never on first or last rank
    {
        const pawns = b.pieces.getPtrConst(.pawn).*;
        const first_and_last_rank = comptime Bitboard.initRank(.one).or_(.initRank(.eight));

        invariant(pawns.and_(first_and_last_rank).isEmpty());
    }

    // kings are not on adjacent squares
    {
        const white_king = b.sidePiece(.white, .king);
        const black_king = b.sidePiece(.black, .king);

        var white_king_adjacent_bb = white_king;
        inline for (t.Direction.values) |dir| {
            white_king_adjacent_bb = white_king_adjacent_bb.shift(dir);
        }

        invariant(white_king_adjacent_bb.and_(black_king).isEmpty());
    }

    return;
}

noinline fn invariant(cond: bool) void {
    // By not inlining this, combined with the `@returnAddress`, the panic
    // will print the exact invariant call that failed.
    if (!cond) {
        @branchHint(.cold);
        std.debug.panicExtra(@returnAddress(), "invariant failed\n", .{});
    }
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

const std = @import("std");
const assert = std.debug.assert;
const builtin = @import("builtin");

const stdx = @import("stdx");

const attacks = @import("attacks.zig");
const Bitboard = @import("Bitboard.zig");
const Move = @import("move.zig").Move;
const movegen = @import("movegen.zig");
const t = @import("types.zig");
const zobrist = @import("zobrist.zig");

const Board = @This();

const GameOver = enum {
    draw_by_halfmove,
    draw_by_repitition,
    stalemate,
    white_win,
    black_win,
};

const CastlingRights = packed struct(u4) {
    white_kingside: bool = false,
    white_queenside: bool = false,
    black_kingside: bool = false,
    black_queenside: bool = false,

    fn update(c: CastlingRights, square: t.Square) CastlingRights {
        const mask: CastlingRights = switch (square) {
            // white king moved
            .e1 => .{
                .white_kingside = false,
                .white_queenside = false,
                .black_kingside = true,
                .black_queenside = true,
            },
            // white kingside rook moved
            .h1 => .{
                .white_kingside = false,
                .white_queenside = true,
                .black_kingside = true,
                .black_queenside = true,
            },
            // white queenside rook moved
            .a1 => .{
                .white_kingside = true,
                .white_queenside = false,
                .black_kingside = true,
                .black_queenside = true,
            },
            // black king moved
            .e8 => .{
                .white_kingside = true,
                .white_queenside = true,
                .black_kingside = false,
                .black_queenside = false,
            },
            // black kingside rook moved
            .h8 => .{
                .white_kingside = true,
                .white_queenside = true,
                .black_kingside = false,
                .black_queenside = true,
            },
            // black queenside rook moved
            .a8 => .{
                .white_kingside = true,
                .white_queenside = true,
                .black_kingside = true,
                .black_queenside = false,
            },
            else => .{
                .white_kingside = true,
                .white_queenside = true,
                .black_kingside = true,
                .black_queenside = true,
            },
        };

        return @fromBackingInt(@backingInt(c) & @backingInt(mask));
    }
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

pieces: std.EnumArray(t.Piece, Bitboard) = .initFill(.{}),
sides: std.EnumArray(t.Side, Bitboard) = .initFill(.{}),
state: State = .{},
history: State.History = .{},

/// Initialize the board after the pieces have been set up. This also checks
/// that the invariants all hold. If the invariants do not hold, this panics.
pub fn init(b: *Board) void {
    defer b.checkInvariantsMaybe();

    b.state.zobrist_key = b.zobristKey();
}

/// Make the given move and report if it is a legal move. If the move
/// is illegal, then this is effectively a no-op and does not change the
/// board state.
pub fn makeMove(b: *Board, move: Move) bool {
    defer b.checkInvariantsMaybe();

    b.makeMoveUnsafe(move);

    // TODO: Optimize move legality check. This can be done even before making
    // the move removing the need for unecessary making and undoing moves.
    if (b.inCheck(b.state.active.opposite())) {
        b.undoMoveInternal(move);

        return false;
    }

    return true;
}

fn makeMoveUnsafe(b: *Board, move: Move) void {
    b.history.push(b.state);

    const us = b.state.active;
    const them = us.opposite();
    const from = move.from;

    // swap side
    b.state.zobrist_key ^= zobrist.sideKey(us);
    b.state.active = them;
    b.state.zobrist_key ^= zobrist.sideKey(them);

    b.updateCastling(from);
    b.updateEnPassant(null);
    b.state.fullmove_clock += @intFromBool(us == .black);
    b.state.halfmove_clock += 1;

    switch (move.kind) {
        .quiet => {
            const piece = b.pieceAtMust(from);
            b.movePiece(us, piece, from, move.to);

            if (piece == .pawn) {
                b.state.halfmove_clock = 0;
            }
        },
        .double_pawn_push => {
            b.movePiece(us, .pawn, from, move.to);

            const ep_square = t.Square.init(us.rank(.three), from.file());
            b.updateEnPassant(ep_square);
            b.state.halfmove_clock = 0;
        },
        .king_castle => {
            switch (us) {
                .white => {
                    b.movePiece(.white, .king, .e1, .g1);
                    b.movePiece(.white, .rook, .h1, .f1);
                },
                .black => {
                    b.movePiece(.black, .king, .e8, .g8);
                    b.movePiece(.black, .rook, .h8, .f8);
                },
            }
        },
        .queen_castle => {
            switch (us) {
                .white => {
                    b.movePiece(.white, .king, .e1, .c1);
                    b.movePiece(.white, .rook, .a1, .d1);
                },
                .black => {
                    b.movePiece(.black, .king, .e8, .c8);
                    b.movePiece(.black, .rook, .a8, .d8);
                },
            }
        },
        .capture => {
            const to = move.to;
            const captured = b.pieceAtMust(to);
            const piece = b.pieceAtMust(from);
            b.removePiece(them, captured, to);
            b.movePiece(us, piece, from, to);

            b.state.halfmove_clock = 0;
            b.state.captured = captured;
            b.updateCastling(move.to);
        },
        .en_passant_capture => {
            const to = move.to;
            const captured_square = t.Square.init(them.rank(.four), to.file());
            b.movePiece(us, .pawn, move.from, to);
            b.removePiece(them, .pawn, captured_square);

            b.state.halfmove_clock = 0;
        },
        .knight_promo => b.makePromotion(.knight, us, from, move.to),
        .bishop_promo => b.makePromotion(.bishop, us, from, move.to),
        .rook_promo => b.makePromotion(.rook, us, from, move.to),
        .queen_promo => b.makePromotion(.queen, us, from, move.to),
        .knight_promo_capture => b.makePromotionCapture(.knight, us, them, from, move.to),
        .bishop_promo_capture => b.makePromotionCapture(.bishop, us, them, from, move.to),
        .rook_promo_capture => b.makePromotionCapture(.rook, us, them, from, move.to),
        .queen_promo_capture => b.makePromotionCapture(.queen, us, them, from, move.to),
    }

    return;
}

inline fn makePromotion(b: *Board, comptime piece: t.Piece, us: t.Side, from: t.Square, to: t.Square) void {
    assert(piece != .king);
    assert(piece != .pawn);
    assert(from.rank() == us.rank(.seven));
    assert(to.rank() == us.rank(.eight));

    b.removePiece(us, .pawn, from);
    b.setPiece(us, piece, to);

    b.state.halfmove_clock = 0;
}

inline fn makePromotionCapture(b: *Board, comptime piece: t.Piece, us: t.Side, them: t.Side, from: t.Square, to: t.Square) void {
    const captured = b.pieceAtMust(to);
    b.removePiece(them, captured, to);
    b.makePromotion(piece, us, from, to);

    b.state.captured = captured;
    b.updateCastling(to);
}

fn updateCastling(b: *Board, square: t.Square) void {
    const updated = b.state.castling.update(square);

    b.state.zobrist_key ^= zobrist.castlingKey(@backingInt(b.state.castling));
    b.state.zobrist_key ^= zobrist.castlingKey(@backingInt(updated));
    b.state.castling = updated;
}

fn updateEnPassant(b: *Board, en_passant: ?t.Square) void {
    b.state.zobrist_key ^= zobrist.enPassantKey(b.state.en_passant);
    b.state.zobrist_key ^= zobrist.enPassantKey(en_passant);
    b.state.en_passant = en_passant;
}

pub fn undoMove(b: *Board, move: Move) void {
    defer b.checkInvariantsMaybe();

    b.undoMoveInternal(move);
}

fn undoMoveInternal(b: *Board, move: Move) void {
    const us = b.state.active.opposite();
    const from = move.from;
    const to = move.to;

    switch (move.kind) {
        .quiet => {
            const piece = b.pieceAtMust(to);
            b.movePiece(us, piece, to, from);
        },
        .double_pawn_push => b.movePiece(us, .pawn, to, from),
        .king_castle => {
            switch (us) {
                .white => {
                    b.movePiece(.white, .king, .g1, .e1);
                    b.movePiece(.white, .rook, .f1, .h1);
                },
                .black => {
                    b.movePiece(.black, .king, .g8, .e8);
                    b.movePiece(.black, .rook, .f8, .h8);
                },
            }
        },
        .queen_castle => {
            switch (us) {
                .white => {
                    b.movePiece(.white, .king, .c1, .e1);
                    b.movePiece(.white, .rook, .d1, .a1);
                },
                .black => {
                    b.movePiece(.black, .king, .c8, .e8);
                    b.movePiece(.black, .rook, .d8, .a8);
                },
            }
        },
        .capture => {
            const piece = b.pieceAtMust(to);
            b.movePiece(us, piece, to, from);
            b.setPiece(us.opposite(), b.state.captured.?, to);
        },
        .en_passant_capture => {
            const them = us.opposite();
            b.movePiece(us, .pawn, to, from);
            b.setPiece(them, .pawn, to.toRank(them.rank(.four)));
        },
        .knight_promo => b.undoPromotion(.knight, us, from, to),
        .bishop_promo => b.undoPromotion(.bishop, us, from, to),
        .rook_promo => b.undoPromotion(.rook, us, from, to),
        .queen_promo => b.undoPromotion(.queen, us, from, to),
        .knight_promo_capture => b.undoPromotionCapture(.knight, us, from, to),
        .bishop_promo_capture => b.undoPromotionCapture(.bishop, us, from, to),
        .rook_promo_capture => b.undoPromotionCapture(.rook, us, from, to),
        .queen_promo_capture => b.undoPromotionCapture(.queen, us, from, to),
    }

    b.state = b.history.pop();

    return;
}

inline fn undoPromotion(b: *Board, comptime piece: t.Piece, us: t.Side, from: t.Square, to: t.Square) void {
    b.removePiece(us, piece, to);
    b.setPiece(us, .pawn, from);
}

inline fn undoPromotionCapture(b: *Board, comptime piece: t.Piece, us: t.Side, from: t.Square, to: t.Square) void {
    b.undoPromotion(piece, us, from, to);
    b.setPiece(us.opposite(), b.state.captured.?, to);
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

pub fn removePiece(b: *Board, side: t.Side, piece: t.Piece, square: t.Square) void {
    {
        var bb = b.sides.getPtr(side);
        assert(bb.isSet(square));
        bb.unset(square);
    }

    {
        var bb = b.pieces.getPtr(piece);
        assert(bb.isSet(square));
        bb.unset(square);
    }

    b.state.zobrist_key ^= zobrist.pieceKey(side, piece, square);
}

fn movePiece(b: *Board, side: t.Side, piece: t.Piece, from: t.Square, to: t.Square) void {
    b.removePiece(side, piece, from);
    b.setPiece(side, piece, to);
}

pub fn getPiece(b: *const Board, side: t.Side, piece: t.Piece) Bitboard {
    return b.sides.getPtrConst(side).and_(b.pieces.getPtrConst(piece).*);
}

/// Report if the game is over. A null value implies the game is not over.
pub fn isGameOver(b: *Board) ?GameOver {
    // halfmove
    {
        if (b.state.halfmove_clock >= 50) return .draw_by_halfmove;
    }

    // check for repititions
    {
        const zobrist_key = b.state.zobrist_key;
        var repititions: u8 = 0;
        for (b.history.constSlice()) |*h| {
            if (h.zobrist_key == zobrist_key) repititions += 1;
        }

        // TODO: Check for collisions.
        if (repititions >= 3) return .draw_by_repitition;
    }

    {
        // TODO: Implement a legal move generator to make this API nicer or
        // maybe creating the legal move check API is enough instead?
        var moves = Move.List{};
        movegen.generate(b, &moves);

        for (moves.constSlice()) |mv| {
            if (b.makeMove(mv)) {
                b.undoMove(mv);

                return null;
            }
        }
    }

    if (b.inCheck(b.state.active)) {
        return switch (b.state.active) {
            .white => .black_win,
            .black => .white_win,
        };
    }

    return .stalemate;
}

pub fn inCheck(b: *const Board, side: t.Side) bool {
    const king_square = b.getPiece(side, .king).firstSquare().?;

    return b.isAttacked(side, king_square);
}

/// Report if the given square is attacked. The given side is considered to be
/// "us" i.e. the defending side.
pub fn isAttacked(b: *const Board, side: t.Side, square: t.Square) bool {
    return b.getAttackers(side, square).isNotEmpty();
}

fn getAttackers(b: *const Board, side: t.Side, square: t.Square) Bitboard {
    const them = side.opposite();
    const occupancy = b.sides.getPtrConst(.white).or_(b.sides.getPtrConst(.black).*);

    const pawn_attacks = attacks.pawn(side, square).and_(b.getPiece(them, .pawn));

    const knight_attacks = attacks.knight(square).and_(b.getPiece(them, .knight));

    const bishop_attacks_maybe = attacks.bishop(square, occupancy);
    const bishop_attacks = bishop_attacks_maybe.and_(b.getPiece(them, .bishop));

    const rook_attacks_maybe = attacks.rook(square, occupancy);
    const rook_attacks = rook_attacks_maybe.and_(b.getPiece(them, .rook));

    const queen_attacks = rook_attacks_maybe.or_(bishop_attacks_maybe).and_(b.getPiece(them, .queen));

    const king_attacks = attacks.king(square).and_(b.getPiece(them, .king));

    return pawn_attacks
        .or_(knight_attacks)
        .or_(rook_attacks)
        .or_(bishop_attacks)
        .or_(queen_attacks)
        .or_(king_attacks);
}

/// Return the piece at the given square for the given side.
pub fn pieceAt(b: *const Board, side: t.Side, square: t.Square) ?t.Piece {
    if (b.sides.getPtrConst(side).isSet(square) == false) return null;

    return b.pieceAtMust(square);
}

fn pieceAtMust(b: *const Board, square: t.Square) t.Piece {
    inline for (t.Piece.values) |p| {
        if (b.pieces.getPtrConst(p).isSet(square)) return p;
    }

    unreachable;
}

/// Return the zobrist key for the board by calculating it from scratch.
fn zobristKey(b: *const Board) zobrist.Key {
    var key: zobrist.Key = 0;

    for (t.Side.values) |s| {
        for (t.Piece.values) |p| {
            var piece_bb = b.getPiece(s, p);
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
    invariant(b.inCheck(b.state.active.opposite()) == false);
    invariant(b.state.zobrist_key == b.zobristKey());

    // piece counts
    {
        for (t.Side.values) |s| {
            for (t.Piece.values) |p| {
                const count = b.getPiece(s, p).count();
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
        const white_king = b.getPiece(.white, .king);
        const black_king = b.getPiece(.black, .king);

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

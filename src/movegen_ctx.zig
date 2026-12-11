//! An internal implementation detail of movegen. Use `./movegen.zig` instead.

const attacks = @import("attacks.zig");
const Bitboard = @import("Bitboard.zig");
const Move = @import("move.zig").Move;
const Board = @import("Board.zig");
const t = @import("types.zig");

const Context = @This();

board: *const Board,
us: t.Side,
us_bb: Bitboard,
them_bb: Bitboard,
occupancy: Bitboard,
/// The squares that are free to be occupied.
free: Bitboard,

pub fn init(b: *const Board) Context {
    const us = b.state.active;
    const us_bb = b.sides.getPtrConst(us).*;
    const them_bb = b.sides.getPtrConst(us.opposite()).*;
    const occupancy = us_bb.or_(them_bb);

    return .{
        .board = b,
        .us = us,
        .us_bb = us_bb,
        .them_bb = them_bb,
        .occupancy = occupancy,
        .free = occupancy.not(),
    };
}

pub fn knightMoves(ctx: *const Context, moves: *Move.List) void {
    var knights = ctx.board.sidePiece(ctx.us, .knight);
    while (knights.pop()) |from| {
        const knight_moves = attacks.knight(from);
        ctx.addMoves(moves, from, knight_moves);
    }
}

pub fn kingMoves(ctx: *const Context, moves: *Move.List) void {
    const from = ctx.board.sidePiece(ctx.us, .king).firstSquare().?;
    var king_moves = attacks.king(from).and_(ctx.free);
    while (king_moves.pop()) |to| {
        moves.push(.{ .from = from, .to = to, .kind = .quiet });
    }

    switch (ctx.us) {
        inline else => |s| {
            ctx.castling(s, true, moves);
            ctx.castling(s, false, moves);
        },
    }
}

inline fn castling(ctx: *const Context, comptime side: t.Side, comptime is_kingside: bool, moves: *Move.List) void {
    if (is_kingside) {
        switch (side) {
            .white => if (ctx.board.state.castling.white_kingside == false) return,
            .black => if (ctx.board.state.castling.black_kingside == false) return,
        }
    } else {
        switch (side) {
            .white => if (ctx.board.state.castling.white_queenside == false) return,
            .black => if (ctx.board.state.castling.black_queenside == false) return,
        }
    }

    const king_transit_squares = comptime [2]t.Square{ .f1, .g1 };
    const rook_transit_squares = comptime if (is_kingside) king_transit_squares else [3]t.Square{ .b1, .c1, .d1 };
    const mask = comptime blk: {
        var bb = Bitboard{};
        for (&rook_transit_squares) |sq| {
            const sq_adjusted = sq.toRank(side.rank(.one));
            const sq_bb = Bitboard.initSquare(sq_adjusted);
            bb = bb.or_(sq_bb);
        }
        break :blk bb;
    };

    if (ctx.occupancy.and_(mask).isNotEmpty()) return;

    if (ctx.board.sideInCheck(side)) return;

    inline for (&king_transit_squares) |sq| {
        const sq_adjusted = sq.toRank(side.rank(.one));
        if (ctx.board.isAttacked(side, sq_adjusted)) return;
    }

    moves.push(.{
        .from = comptime t.Square.e1.toRank(side.rank(.one)),
        .to = comptime t.Square.h1.toRank(side.rank(.one)),
        .kind = comptime if (is_kingside) .king_castle else .queen_castle,
    });
}

fn addMoves(ctx: *const Context, moves: *Move.List, from: t.Square, moves_bb: Bitboard) void {
    var quiet = moves_bb.and_(ctx.free);
    while (quiet.pop()) |to| {
        moves.push(.{ .from = from, .to = to, .kind = .quiet });
    }

    var captures = moves_bb.and_(ctx.them_bb);
    while (captures.pop()) |to| {
        moves.push(.{ .from = from, .to = to, .kind = .capture });
    }
}

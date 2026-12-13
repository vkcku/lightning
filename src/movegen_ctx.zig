//! An internal implementation detail of movegen. Use `./movegen.zig` instead.

const std = @import("std");
const assert = std.debug.assert;

const attacks = @import("attacks.zig");
const Bitboard = @import("Bitboard.zig");
const Board = @import("Board.zig");
const Move = @import("move.zig").Move;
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

pub fn slidingPieceMoves(ctx: *const Context, moves: *Move.List) void {
    inline for (&[_]t.Piece{ .rook, .bishop, .queen }) |p| {
        var piece = ctx.board.sidePiece(ctx.us, p);
        while (piece.pop()) |from| {
            const rook_moves = attacks.slidingPiece(p, from, ctx.occupancy);

            const quiet = rook_moves.and_(ctx.free);
            ctx.addMoves(moves, from, quiet);

            var captures = rook_moves.and_(ctx.them_bb);
            while (captures.pop()) |to| {
                moves.push(.{ .from = from, .to = to, .kind = .capture });
            }
        }
    }
}

pub fn pawnMoves(ctx: *const Context, moves: *Move.List) void {
    switch (ctx.us) {
        inline else => |s| ctx.generatePawnMoves(s, moves),
    }
}

fn generatePawnMoves(ctx: *const Context, comptime side: t.Side, moves: *Move.List) void {
    // pawns are annoying af

    const backward = comptime side.backward();
    const forward = comptime side.forward();
    const rank_three_bb = comptime Bitboard.initRank(side.rank(.three));
    const rank_seven_bb = comptime Bitboard.initRank(side.rank(.seven));

    const pawns = ctx.board.sidePiece(ctx.us, .pawn);
    var single_pushes = pawns.and_(rank_seven_bb.not()).shift(forward).and_(ctx.free);
    var double_pushes = single_pushes.and_(rank_three_bb).shift(forward).and_(ctx.free);

    while (single_pushes.pop()) |to| {
        const from = to.shift(backward);
        moves.push(.{ .from = from, .to = to, .kind = .quiet });
    }

    while (double_pushes.pop()) |to| {
        const from = to.toRank(side.rank(.two));
        moves.push(.{ .from = from, .to = to, .kind = .double_pawn_push });
    }

    var promos = pawns.and_(rank_seven_bb).shift(forward).and_(ctx.free);
    while (promos.pop()) |to| {
        const from = to.shift(backward);
        assert(to.rank() == side.rank(.eight));
        assert(from.rank() == side.rank(.seven));

        moves.push(.{ .from = from, .to = to, .kind = .knight_promo });
        moves.push(.{ .from = from, .to = to, .kind = .bishop_promo });
        moves.push(.{ .from = from, .to = to, .kind = .rook_promo });
        moves.push(.{ .from = from, .to = to, .kind = .queen_promo });
    }

    inline for (comptime &side.pawnCaptures()) |dir| {
        const rank_eight_bb = comptime Bitboard.initRank(side.rank(.eight));
        const captures = pawns.shift(dir).and_(ctx.them_bb);

        var promo_captures = captures.and_(rank_eight_bb);
        while (promo_captures.pop()) |to| {
            const from = to.shift(dir.opposite());
            assert(to.rank() == side.rank(.eight));
            assert(from.rank() == side.rank(.seven));

            moves.push(.{ .from = from, .to = to, .kind = .knight_promo_capture });
            moves.push(.{ .from = from, .to = to, .kind = .bishop_promo_capture });
            moves.push(.{ .from = from, .to = to, .kind = .rook_promo_capture });
            moves.push(.{ .from = from, .to = to, .kind = .queen_promo_capture });
        }

        var regular_captures = captures.and_(rank_eight_bb.not());
        while (regular_captures.pop()) |to| {
            const from = to.shift(dir.opposite());
            moves.push(.{ .from = from, .to = to, .kind = .capture });
        }
    }

    if (ctx.board.state.en_passant) |ep_sq| {
        @branchHint(.unlikely);

        const bb = Bitboard.initSquare(ep_sq);
        var ep_bb = Bitboard{};
        inline for (comptime &side.pawnCaptures()) |dir| {
            ep_bb = ep_bb.or_(bb.shift(dir.opposite()));
        }
        ep_bb = ep_bb.and_(pawns);

        while (ep_bb.pop()) |from| {
            moves.push(.{ .from = from, .to = ep_sq, .kind = .en_passant_capture });
        }
    }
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
    const king_moves = attacks.king(from);
    ctx.addMoves(moves, from, king_moves);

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

    const king_transit_squares = comptime if (is_kingside) [2]t.Square{ .f1, .g1 } else [2]t.Square{ .d1, .c1 };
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

    const rank_one = comptime side.rank(.one);
    moves.push(.{
        .from = comptime t.Square.e1.toRank(rank_one),
        .to = comptime if (is_kingside) t.Square.g1.toRank(rank_one) else t.Square.c1.toRank(rank_one),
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

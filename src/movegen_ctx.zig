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
        .free = occupancy.not(),
    };
}

pub fn kingMoves(ctx: *const Context, moves: *Move.List) void {
    const from = ctx.board.sidePiece(ctx.us, .king).firstSquare().?;
    var king_moves = attacks.king(from).and_(ctx.free);
    while (king_moves.pop()) |to| {
        moves.push(.{ .from = from, .to = to, .kind = .quiet });
    }
}

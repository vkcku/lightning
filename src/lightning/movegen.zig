const Board = @import("Board.zig");
const Context = @import("movegen_ctx.zig");
const Move = @import("move.zig").Move;

/// Generate all psuedo-legal moves at the given position.
pub fn generate(b: *const Board, moves: *Move.List) void {
    const ctx = Context.init(b);
    ctx.kingMoves(moves);
    ctx.knightMoves(moves);
    ctx.pawnMoves(moves);
    ctx.slidingPieceMoves(moves);
}

const std = @import("std");

const Board = @import("Board.zig");
const evaluate = @import("evaluate.zig").evaluate;
const Move = @import("move.zig").Move;
const movegen = @import("movegen.zig");

/// Return the best move, if any. If null is returned, then that implies
/// game over.
pub fn search(b: *Board, depth: u16) ?Move {
    var best: ?Move = null;
    var max: i32 = std.math.minInt(i32);
    var moves = Move.List{};
    movegen.generate(b, &moves);

    for (moves.constSlice()) |move| {
        if (b.makeMove(move)) {
            const score = -1 * negamax(b, depth - 1);
            if (score > max) {
                max = score;
                best = move;
            }
            b.undoMove(move);
        }
    }

    return best;
}

fn negamax(b: *Board, depth: u16) i32 {
    if (depth == 0) return evaluate(b);

    var max: i32 = std.math.minInt(i32);
    var moves = Move.List{};
    movegen.generate(b, &moves);

    for (moves.constSlice()) |move| {
        if (b.makeMove(move)) {
            max = @max(max, -1 * negamax(b, depth - 1));
            b.undoMove(move);
        }
    }

    return max;
}

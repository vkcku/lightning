const std = @import("std");
const assert = std.debug.assert;

const Board = @import("Board.zig");
const eval = @import("eval.zig");
const Move = @import("move.zig").Move;
const movegen = @import("movegen.zig");

const State = struct {
    nodes_searched: u64,
};

pub const Result = struct {
    best_move: ?Move,
    nodes_searched: u64,
};

/// Return the best move, if any. If null is returned, then that implies
/// game over.
pub fn search(b: *Board, depth: u16) Result {
    assert(depth > 0);

    var state: State = .{ .nodes_searched = 1 };
    var best: ?Move = null;
    var max: i32 = std.math.minInt(i32);
    var moves = Move.List{};
    movegen.generate(b, &moves);

    for (moves.constSlice()) |move| {
        if (b.makeMove(move)) {
            const score = -1 * negamax(&state, b, depth - 1);
            if (score > max) {
                max = score;
                best = move;
            }
            b.undoMove(move);
        }
    }

    return .{
        .best_move = best,
        .nodes_searched = state.nodes_searched,
    };
}

fn negamax(state: *State, b: *Board, depth: u16) i32 {
    state.nodes_searched += 1;

    if (depth == 0) return eval.evaluate(b);

    var max: i32 = std.math.minInt(i32);
    var moves = Move.List{};
    movegen.generate(b, &moves);

    for (moves.constSlice()) |move| {
        if (b.makeMove(move)) {
            max = @max(max, -1 * negamax(state, b, depth - 1));
            b.undoMove(move);
        }
    }

    // This implies game over.
    if (max == std.math.minInt(i32)) {
        // TODO: Is this the best way to handle the evaluation in the case of game
        // over? Can't this somehow be encoded into the evaluate function itself?
        return eval.evaluateGameOver(b);
    }

    return max;
}

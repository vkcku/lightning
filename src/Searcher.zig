const std = @import("std");
const assert = std.debug.assert;

const movegen = @import("movegen.zig");
const eval = @import("eval.zig");
const Board = @import("Board.zig");
const Move = @import("move.zig").Move;

const Searcher = @This();

io: std.Io,
board: *Board,
max_depth: u16,
stop_time: std.Io.Timestamp,
/// Used to indicate from another thread to the search thread that search
/// should be stopped as early as possible.
stopped: std.atomic.Value(bool),
nodes_searched: u64 = 0,

pub const Results = struct {
    nodes_searched: u64,
    best_move: ?Move,
};

const Error = error{ Timeout, Stopped };

/// Initialize the searcher. This does not start the search.
pub fn init(
    board: *Board,
    limits: struct {
        /// The base time left for the current player to move. If this is zero,
        /// then search goes on until either the provided max depth is reached
        /// or the search is stopped via `Searcher.stop`.
        base_time_left: std.Io.Duration,
        increment_time: std.Io.Duration = .zero,
        max_depth: u16 = 10,
    },
    io: std.Io,
) Searcher {
    // base / 20 + increment / 2
    return .{
        .board = board,
        .io = io,
        .max_depth = limits.max_depth,
        .stopped = .init(false),
        .stop_time = blk: {
            if (limits.base_time_left.nanoseconds == 0) break :blk .zero;

            // base / 20 + increment / 2
            const search_duration = @as(u64, @bitCast(limits.base_time_left.toMicroseconds())) / 20 + @as(u64, @bitCast(limits.increment_time.toMicroseconds())) / 2;
            const now = std.Io.Timestamp.now(io, .boot);

            break :blk now.addDuration(.fromMicroseconds(@bitCast(search_duration)));
        },
    };
}

/// Run the search and return the results.
pub fn search(searcher: *Searcher) Results {
    const max_depth = @max(searcher.max_depth, 1);
    var depth: u16 = 1;
    var best_move: ?Move = null;
    var moves: Move.List = .{};
    var max = eval.MIN_SCORE;

    search_loop: while (depth <= max_depth) : (depth += 1) {
        moves.reset();

        movegen.generate(searcher.board, &moves);

        for (moves.constSlice()) |move| {
            if (searcher.board.makeMove(move)) {
                const maybe_score = searcher.negamax(depth - 1);
                searcher.board.undoMove(move);

                const score = -1 * (maybe_score catch break :search_loop);
                if (score > max) {
                    max = score;
                    best_move = move;
                }
            }
        }
    }

    return .{
        .best_move = best_move,
        .nodes_searched = searcher.nodes_searched,
    };
}

/// Notify the searcher to stop searching as soon as possible.
pub fn stop(searcher: *Searcher) void {
    searcher.stopped.store(true, .unordered);
}

fn negamax(searcher: *Searcher, depth: u16) Error!i32 {
    try searcher.checkIfStopped();

    searcher.nodes_searched += 1;

    if (depth == 0) return eval.evaluate(searcher.board);

    var max: i32 = std.math.minInt(i32);
    var moves = Move.List{};
    movegen.generate(searcher.board, &moves);

    for (moves.constSlice()) |move| {
        if (searcher.board.makeMove(move)) {
            const score = searcher.negamax(depth - 1);
            searcher.board.undoMove(move);
            max = @max(max, -1 * try score);
        }
    }

    // This implies game over.
    if (max == std.math.minInt(i32)) {
        // TODO: Is this the best way to handle the evaluation in the case of game
        // over? Can't this somehow be encoded into the evaluate function itself?
        return eval.evaluateGameOver(searcher.board);
    }

    return max;
}

fn checkIfStopped(searcher: *Searcher) Error!void {
    const skip_check = searcher.nodes_searched % 1024 != 0;
    if (skip_check) return;

    const stopped = searcher.stopped.load(.unordered);
    if (stopped) return Error.Stopped;

    const no_timeout = searcher.stop_time.nanoseconds == 0;
    if (no_timeout) return;

    const now = std.Io.Timestamp.now(searcher.io, .boot);
    const time_exceeded = now.compare(.gte, searcher.stop_time);
    if (time_exceeded) return Error.Timeout;
}

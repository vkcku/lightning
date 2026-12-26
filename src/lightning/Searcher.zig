const std = @import("std");
const testing = std.testing;
const assert = std.debug.assert;

const stdx = @import("stdx");

const Board = @import("Board.zig");
const eval = @import("eval.zig");
const Move = @import("move.zig").Move;
const movegen = @import("movegen.zig");

const Searcher = @This();

io: std.Io,
stdout: ?*stdx.SharedWriter,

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
    stdout: ?*stdx.SharedWriter,
    io: std.Io,
) Searcher {
    // base / 20 + increment / 2
    return .{
        .board = board,
        .stdout = stdout,
        .io = io,
        .max_depth = limits.max_depth,
        .stopped = .init(false),
        .stop_time = blk: {
            if (limits.base_time_left.nanoseconds == 0) break :blk .zero;

            // base / 20 + increment / 2
            const search_duration = @as(u64, @bitCast(limits.base_time_left.toMicroseconds())) / 20 + @as(u64, @bitCast(limits.increment_time.toMicroseconds())) / 2;
            const now_t = getNow(io);

            break :blk now_t.addDuration(.fromMicroseconds(@bitCast(search_duration)));
        },
    };
}

/// Run the search and return the results.
pub fn search(searcher: *Searcher) !Results {
    const max_depth = @max(searcher.max_depth, 1);
    var depth: u16 = 1;
    var best_move: ?Move = null;
    var moves: Move.List = .{};
    var max = eval.MIN_SCORE;

    var search_start: std.Io.Timestamp = .zero;
    if (searcher.stdout != null) {
        search_start = searcher.now();
    }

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

        if (searcher.stdout) |stdout| {
            const time_taken = search_start.durationTo(searcher.now());
            try stdout.lock(searcher.io);
            defer stdout.unlock(searcher.io);

            if (best_move) |move| {
                try stdout.inner.print(
                    "info depth {d} score cp {d} bestmove {s} time {d} nodes {d}\n",
                    .{
                        depth,
                        max,
                        move.notation(),
                        time_taken.toMilliseconds(),
                        searcher.nodes_searched,
                    },
                );
            }

            try stdout.inner.flush();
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

    const time_exceeded = searcher.now().compare(.gte, searcher.stop_time);
    if (time_exceeded) return Error.Timeout;
}

fn now(searcher: *Searcher) std.Io.Timestamp {
    return getNow(searcher.io);
}

fn getNow(io: std.Io) std.Io.Timestamp {
    return .now(io, .boot);
}

test "Searcher: search" {
    // The point is to go through 1 game with a level of randonmess to make
    // sure there are no obvious issues with search such as it selecting an
    // illegal move etc.

    // TODO: Integrate starting on a random opening position using opening
    // books?

    // TODO: Integrate known ending positions where a specific side is supposed
    // to win and make sure that side wins? If that doesn't happen then there's
    // something seriously wrong with the eval function. This may need to wait
    // until the engine is decently strong enough to figure out such endings.

    const fenstring = @import("fenstring.zig");

    var prng = std.Random.DefaultPrng.init(@intCast(testing.random_seed));
    var random = prng.random();
    var board = fenstring.parse(fenstring.STARTING_POSITION) catch unreachable;

    while (board.isGameOver() == null) {
        // Add a bit of randomness to the time left and the depth to make
        // the game itself a bit more random.
        var searcher = Searcher.init(
            &board,
            .{
                .base_time_left = .fromSeconds(@intCast(random.intRangeAtMost(u8, 1, 3))),
                .max_depth = random.intRangeAtMost(u16, 1, 10),
            },
            null,
            testing.io,
        );
        const result = try searcher.search();
        if (result.best_move) |best_move| {
            const is_legal = board.makeMove(best_move);
            try testing.expect(is_legal);
        } else {
            break;
        }
    }

    try testing.expect(board.isGameOver() != null);
}

const std = @import("std");
const assert = std.debug.assert;
const testing = std.testing;

const Board = @import("Board.zig");
const fenstring = @import("fenstring.zig");
const Move = @import("move.zig").Move;
const movegen = @import("movegen.zig");
const stdx = @import("stdx.zig");

pub fn perft(b: *Board, depth: u16) u64 {
    if (depth == 0) return 1;

    var nodes: u64 = 0;
    var moves = Move.List{};
    movegen.generate(b, &moves);

    for (moves.constSlice()) |move| {
        if (b.makeMove(move)) {
            nodes += perft(b, depth - 1);
        }
        b.undoMove(move);
    }

    return nodes;
}

pub const DivideMove = struct {
    move: Move,
    nodes: u64,
};

pub const DivideResults = stdx.BoundedArray(DivideMove, 256);

pub fn divide(b: *Board, depth: u16) DivideResults {
    assert(depth > 0);

    var res = DivideResults{};
    var moves = Move.List{};
    movegen.generate(b, &moves);

    for (moves.constSlice()) |move| {
        if (b.makeMove(move)) {
            res.push(.{
                .move = move,
                .nodes = perft(b, depth - 1),
            });
        }
        b.undoMove(move);
    }

    return res;
}

pub const FEN_STARTING_POSITION = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";

test "perft" {
    const InnerCase = struct {
        depth: u16,
        nodes: u64,
    };

    const Case = struct {
        fen: []const u8,
        inner_cases: []const InnerCase,
    };

    const cases = &[_]Case{
        .{
            .fen = FEN_STARTING_POSITION,
            .inner_cases = &[_]InnerCase{
                .{
                    .depth = 1,
                    .nodes = 20,
                },
            },
        },
    };

    for (cases) |tc| {
        for (tc.inner_cases) |inner_tc| {
            var b: Board = .{};
            try fenstring.parseInto(&b, tc.fen);
            const got = perft(&b, inner_tc.depth);
            testing.expectEqual(inner_tc.nodes, got) catch |err| {
                testing.failPrint("fen = {s}; depth = {d};\n", .{ tc.fen, inner_tc.depth });

                return err;
            };
        }
    }
}

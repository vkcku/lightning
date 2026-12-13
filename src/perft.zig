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
            b.undoMove(move);
        }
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
            b.undoMove(move);
        }
    }

    return res;
}

pub const FEN_STARTING_POSITION = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
pub const FEN_KIWIPETE = "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1";
pub const FEN_POSITION_3 = "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1";
pub const FEN_POSITION_4 = "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1";
pub const FEN_POSITION_5 = "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8";
pub const FEN_POSITION_6 = "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10";

const TestCase = struct {
    depth: u16,
    nodes: u64,
};

fn runPerftCases(fen: []const u8, cases: []const TestCase) !void {
    for (cases) |tc| {
        var b: Board = .{};
        try fenstring.parseInto(&b, fen);
        const got = perft(&b, tc.depth);
        testing.expectEqual(tc.nodes, got) catch |err| {
            testing.failPrint("fen = {s}; depth = {d};\n", .{ fen, tc.depth });

            return err;
        };
    }
}

test "perft starting position" {
    try runPerftCases(FEN_STARTING_POSITION, &.{
        .{ .depth = 1, .nodes = 20 },
        .{ .depth = 2, .nodes = 400 },
        .{ .depth = 3, .nodes = 8_902 },
        .{ .depth = 4, .nodes = 197_281 },
        .{ .depth = 5, .nodes = 4_865_609 },
        .{ .depth = 6, .nodes = 119_060_324 },
    });
}

test "perft kiwipete" {
    try runPerftCases(FEN_KIWIPETE, &.{
        .{ .depth = 1, .nodes = 48 },
        .{ .depth = 2, .nodes = 2_039 },
        .{ .depth = 3, .nodes = 97_862 },
        .{ .depth = 4, .nodes = 4_085_603 },
        .{ .depth = 5, .nodes = 193_690_690 },
    });
}

test "perft position 3" {
    try runPerftCases(FEN_POSITION_3, &.{
        .{ .depth = 1, .nodes = 14 },
        .{ .depth = 2, .nodes = 191 },
        .{ .depth = 3, .nodes = 2_812 },
        .{ .depth = 4, .nodes = 43_238 },
        .{ .depth = 5, .nodes = 674_624 },
        .{ .depth = 6, .nodes = 11_030_083 },
        .{ .depth = 7, .nodes = 178_633_661 },
    });
}

test "perft position 4" {
    try runPerftCases(FEN_POSITION_4, &.{
        .{ .depth = 1, .nodes = 6 },
        .{ .depth = 2, .nodes = 264 },
        .{ .depth = 3, .nodes = 9_467 },
        .{ .depth = 4, .nodes = 422_333 },
        .{ .depth = 5, .nodes = 15_833_292 },
        .{ .depth = 6, .nodes = 706_045_033 },
    });
}

test "perft position 5" {
    try runPerftCases(FEN_POSITION_5, &.{
        .{ .depth = 1, .nodes = 44 },
        .{ .depth = 2, .nodes = 1_486 },
        .{ .depth = 3, .nodes = 62_379 },
        .{ .depth = 4, .nodes = 2_103_487 },
        .{ .depth = 5, .nodes = 89_941_194 },
    });
}

test "perft position 6" {
    try runPerftCases(FEN_POSITION_6, &.{
        .{ .depth = 1, .nodes = 46 },
        .{ .depth = 2, .nodes = 2_079 },
        .{ .depth = 3, .nodes = 89_890 },
        .{ .depth = 4, .nodes = 3_894_594 },
        .{ .depth = 5, .nodes = 164_075_551 },
    });
}

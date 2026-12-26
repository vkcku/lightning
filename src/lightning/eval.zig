const std = @import("std");
const assert = std.debug.assert;

const Board = @import("Board.zig");
const t = @import("types.zig");

pub const MIN_SCORE: i32 = std.math.minInt(i32) + 1;
pub const MAX_SCORE: i32 = std.math.maxInt(i32);

const SquareArray = std.EnumArray(t.Square, i32);
const PieceArray = std.EnumArray(t.Piece, SquareArray);
const PieceSquareTable = std.EnumArray(t.Side, PieceArray);

const PIECE_SQUARE_TABLE = blk: {
    @setEvalBranchQuota(5_000);

    // These scores are oriented towards the opening/middlegame. The endgame
    // would need another one.
    //
    // Note that the squares are defined in reverse order with rank 1 at
    // the top. This is due to how the Square type is defined.
    //
    // TODO: Figure out how to improve the values for these score tables. The
    // current scores are just random scores I came up with.
    var pst = std.mem.zeroes(PieceSquareTable);

    const pawn_scores: [t.Square.values.len]i32 = .{
        // zig fmt: off
        //  a   b   c   d   e   f   g   h
            0,  0,  0,  0,  0,  0,  0,  0, // 1
            5,  5,  5,  5,  5,  5,  5,  5, // 2
           10, 15, 10, 10, 10, 10, 15, 10, // 3
           10, 10, 10, 20, 20, 10, 10, 10, // 4
           10, 10, 10, 20, 20, 10, 10, 10, // 5
           10, 15, 10, 10, 10, 10, 15, 10, // 6
            5,  5,  5,  5,  5,  5,  5,  5, // 7
            0,  0,  0,  0,  0,  0,  0,  0, // 8
        // zig fmt: on
    };
    addScores(&pst, .pawn, &pawn_scores);

    const knight_scores: [t.Square.values.len]i32 = .{
        // zig fmt: off
        //  a   b   c   d   e   f   g   h
            3,  3,  3,  3,  3,  3,  3,  3, // 1
            3,  5,  5,  5,  5,  5,  5,  3, // 2
            3, 10, 10, 10, 10, 10, 10,  3, // 3
            3, 10, 20, 20, 20, 20, 10,  3, // 4
            3, 10, 20, 20, 20, 20, 10,  3, // 5
            3, 10, 15, 10, 10, 15, 10,  3, // 6
            3,  5,  5,  5,  5,  5,  5,  3, // 7
            3,  3,  3,  3,  3,  3,  3,  3, // 8
        // zig fmt: on
    };
    addScores(&pst, .knight, &knight_scores);

    const bishop_scores: [t.Square.values.len]i32 = .{
        // zig fmt: off
        //   a   b   c   d   e   f   g   h
            15, 10,  0,  0,  0,  0, 10, 15, // 1
             0, 20,  0,  0,  0,  0, 20,  0, // 2
             0,  0,  0,  0,  0,  0,  0,  0, // 3
             0,  0, 10,  5,  5,  5, 10,  0, // 4
             0,  0, 10,  5,  5,  5,  0,  0, // 5
             0, 10, 10,  0,  0, 10, 10,  0, // 6
             0, 20,  0,  0,  0,  0, 20,  0, // 7
            15, 10,  0,  0,  0,  0, 10, 15, // 8
        // zig fmt: on
    };
    addScores(&pst, .bishop, &bishop_scores);

    const rook_scores: [t.Square.values.len]i32 = .{
        // zig fmt: off
        //   a   b   c   d   e   f   g   h
            10, 10, 10, 10, 10, 10, 10, 10, // 1
            20, 20, 20, 20, 20, 20, 20, 20, // 2
            10, 10, 10, 10, 10, 10, 10, 10, // 3
            10, 10, 10, 10, 10, 10, 10, 10, // 4
            10, 10, 10, 10, 10, 10, 10, 10, // 5
            10, 10, 10, 10, 10, 10, 10, 10, // 6
            20, 20, 20, 20, 20, 20, 20, 20, // 7
            10, 10, 10, 10, 10, 10, 10, 10, // 8
        // zig fmt: on
    };
    addScores(&pst, .rook, &rook_scores);

    const king_scores: [t.Square.values.len]i32 = .{
        // zig fmt: off
        //   a   b   c   d   e   f   g   h
             0, 20, 15,  0,  0,  0, 20,  0, // 1
             0,  0,  0,  0,  0,  0,  0,  0, // 2
             0,  0,  0,  0,  0,  0,  0,  0, // 3
             0,  0,  0,  0,  0,  0,  0,  0, // 4
             0,  0,  0,  0,  0,  0,  0,  0, // 5
             0,  0,  0,  0,  0,  0,  0,  0, // 6
             0,  0,  0,  0,  0,  0,  0,  0, // 7
             0, 20, 15,  0,  0,  0, 20,  0, // 8
        // zig fmt: on
    };
    addScores(&pst, .king, &king_scores);

    // NOTE: No queen scores since queens are equally good at all squares.

    break :blk pst;
};

fn addScores(pst: *PieceSquareTable, piece: t.Piece, scores: []const i32) void {
    assert(scores.len == t.Square.values.len);

    for (0.., scores) |i, score| {
        const square: t.Square = @fromBackingInt(@intCast(i));
        pst.getPtr(.white).getPtr(piece).set(square, score);
        pst.getPtr(.black).getPtr(piece).set(square, score);
    }
}

fn pieceValue(comptime piece: t.Piece) i32 {
    return switch (piece) {
        .pawn => 100,
        .knight => 300,
        .bishop => 300,
        .rook => 500,
        .queen => 1_000,
        .king => 10_000,
    };
}

pub fn evaluateGameOver(b: *Board) i32 {
    const score = switch (b.isGameOver().?) {
        .black_win => MIN_SCORE,
        .white_win => MAX_SCORE,
        .draw_by_halfmove, .draw_by_repitition, .stalemate => 0,
    };

    return scoreForSide(b.state.active, score);
}

pub fn evaluate(b: *const Board) i32 {
    var score: i32 = 0;

    inline for (t.Piece.values) |p| {
        const white_count: i32 = @intCast(b.getPiece(.white, p).count());
        const black_count: i32 = @intCast(b.getPiece(.black, p).count());
        score += (white_count - black_count) * pieceValue(p);

        // PST value for queens is always 0.
        if (p == .queen) continue;

        inline for (t.Side.values) |s| {
            var piece_bb = b.getPiece(s, p);
            // DOUBT: Can this be optimized somehow instead of having to
            // loop over the squares one by one??
            while (piece_bb.pop()) |square| {
                score += PIECE_SQUARE_TABLE.getPtrConst(s).getPtrConst(p).get(square);
            }
        }
    }

    return scoreForSide(b.state.active, score);
}

fn scoreForSide(side: t.Side, score: i32) i32 {
    return switch (side) {
        .white => score,
        .black => -1 * score,
    };
}

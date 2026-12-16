const std = @import("std");

const Board = @import("Board.zig");
const t = @import("types.zig");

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

/// The maximum score for the given side.
pub fn maxScore(side: t.Side) i32 {
    return switch (side) {
        .white => std.math.maxInt(i32),
        .black => std.math.minInt(i32) + 1,
    };
}

pub fn evaluate(b: *const Board) i32 {
    var score: i32 = 0;

    inline for (t.Piece.values) |p| {
        const white_count = @as(i32, @truncate(@as(isize, @bitCast(b.getPiece(.white, p).count()))));
        const black_count = @as(i32, @truncate(@as(isize, @bitCast(b.getPiece(.white, p).count()))));
        score += (white_count - black_count) * pieceValue(p);
    }

    return switch (b.state.active) {
        .white => score,
        .black => -1 * score,
    };
}

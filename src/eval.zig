const std = @import("std");

const Board = @import("Board.zig");
const t = @import("types.zig");

pub const MIN_SCORE: i32 = std.math.minInt(i32) + 1;
pub const MAX_SCORE: i32 = std.math.maxInt(i32);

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
        const white_count = @as(i32, @truncate(@as(isize, @bitCast(b.getPiece(.white, p).count()))));
        const black_count = @as(i32, @truncate(@as(isize, @bitCast(b.getPiece(.white, p).count()))));
        score += (white_count - black_count) * pieceValue(p);
    }

    return scoreForSide(b.state.active, score);
}

fn scoreForSide(side: t.Side, score: i32) i32 {
    return switch (side) {
        .white => score,
        .black => -1 * score,
    };
}

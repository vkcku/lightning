const std = @import("std");

const t = @import("types.zig");
const Bitboard = @import("Bitboard.zig");

const KING_ATTACKS = blk: {
    @setEvalBranchQuota(120_000);

    var attacks: std.EnumArray(t.Square, Bitboard) = .initUndefined();

    for (t.Square.values) |sq| {
        var bb = Bitboard{};
        for (t.Direction.values) |dir| {
            bb = bb.or_(Bitboard.initSquare(sq).shift(dir));
        }

        attacks.set(sq, bb);
    }

    break :blk attacks;
};

pub fn king(square: t.Square) Bitboard {
    return KING_ATTACKS.getPtrConst(square).*;
}

const KNIGHT_ATTACKS = blk: {
    @setEvalBranchQuota(400_000);

    var attacks: std.EnumArray(t.Square, Bitboard) = .initUndefined();

    for (t.Square.values) |sq| {
        const sq_bb = Bitboard.initSquare(sq);

        var bb = Bitboard{};

        // up two, left 1
        bb = bb.or_(sq_bb.shift(.north).shift(.north).shift(.west));
        // up two, right 1
        bb = bb.or_(sq_bb.shift(.north).shift(.north).shift(.east));
        // down two, left 1
        bb = bb.or_(sq_bb.shift(.south).shift(.south).shift(.west));
        // down two, right 1
        bb = bb.or_(sq_bb.shift(.south).shift(.south).shift(.east));
        // left 2, up 1
        bb = bb.or_(sq_bb.shift(.west).shift(.west).shift(.north));
        // left 2, down 1
        bb = bb.or_(sq_bb.shift(.west).shift(.west).shift(.south));
        // right 2, up 1
        bb = bb.or_(sq_bb.shift(.east).shift(.east).shift(.north));
        // right 2, down 1
        bb = bb.or_(sq_bb.shift(.east).shift(.east).shift(.south));

        attacks.set(sq, bb);
    }

    break :blk attacks;
};

pub fn knight(square: t.Square) Bitboard {
    return KNIGHT_ATTACKS.getPtrConst(square).*;
}

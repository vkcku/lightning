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

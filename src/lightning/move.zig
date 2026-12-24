const std = @import("std");

const stdx = @import("stdx");

const t = @import("types.zig");

pub const Move = packed struct {
    from: t.Square,
    to: t.Square,
    kind: Kind,

    pub const Kind = enum(u4) {
        quiet,
        double_pawn_push,
        king_castle,
        queen_castle,
        capture,
        en_passant_capture,
        knight_promo,
        bishop_promo,
        rook_promo,
        queen_promo,
        knight_promo_capture,
        bishop_promo_capture,
        rook_promo_capture,
        queen_promo_capture,
    };

    comptime {
        std.debug.assert(@sizeOf(Move) == 2);
    }

    pub const List = stdx.BoundedArray(Move, 256);
};

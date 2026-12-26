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

    pub fn notation(move: Move) [5]u8 {
        var n: [5]u8 = undefined;

        @memcpy(n[0..2], &move.from.notation());
        @memcpy(n[2..4], &move.to.notation());

        n[4] = switch (move.kind) {
            .knight_promo, .knight_promo_capture => 'k',
            .bishop_promo, .bishop_promo_capture => 'b',
            .rook_promo, .rook_promo_capture => 'r',
            .queen_promo, .queen_promo_capture => 'q',
            else => ' ',
        };

        return n;
    }

    comptime {
        std.debug.assert(@sizeOf(Move) == 2);
    }

    pub const List = stdx.BoundedArray(Move, 256);
};

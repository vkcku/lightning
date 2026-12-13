const std = @import("std");

const t = @import("types.zig");
const Bitboard = @import("Bitboard.zig");

const PAWN_ATTACKS = blk: {
    @setEvalBranchQuota(60_000);

    var attacks: std.EnumArray(t.Side, std.EnumArray(t.Square, Bitboard)) = .initUndefined();

    for (t.Side.values) |s| {
        for (t.Square.values) |sq| {
            const sq_bb = Bitboard.initSquare(sq);
            var bb = Bitboard{};
            for (s.pawnCaptures()) |dir| {
                bb = bb.or_(sq_bb.shift(dir));
            }
            attacks.getPtr(s).set(sq, bb);
        }
    }

    break :blk attacks;
};

pub fn pawn(side: t.Side, square: t.Square) Bitboard {
    return PAWN_ATTACKS.getPtrConst(side).getPtrConst(square).*;
}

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

pub fn rook(square: t.Square, occupancy: Bitboard) Bitboard {
    return slidingPieceMoves(&[_]t.Direction{ .north, .south, .east, .west }, square, occupancy);
}

pub fn bishop(square: t.Square, occupancy: Bitboard) Bitboard {
    return slidingPieceMoves(&[_]t.Direction{ .northeast, .northwest, .southeast, .southwest }, square, occupancy);
}

pub fn queen(square: t.Square, occupancy: Bitboard) Bitboard {
    return rook(square, occupancy).or_(bishop(square, occupancy));
}

pub fn slidingPiece(comptime p: t.Piece, square: t.Square, occupancy: Bitboard) Bitboard {
    return switch (p) {
        .rook => rook(square, occupancy),
        .bishop => bishop(square, occupancy),
        .queen => queen(square, occupancy),
        else => @compileError("not a sliding piece: " ++ @tagName(p)),
    };
}

fn slidingPieceMoves(comptime directions: []const t.Direction, square: t.Square, occupancy: Bitboard) Bitboard {
    // TODO: Implement PEXT based lookup table.
    // TODO: Implement magic bitboards.
    var bb = Bitboard{};

    inline for (directions) |dir| {
        var curr = Bitboard.initSquare(square).shift(dir);

        while (true) : (curr = curr.shift(dir)) {
            const reached_edge = curr.isEmpty();
            if (reached_edge) break;

            bb = bb.or_(curr);

            const found_blocker = curr.and_(occupancy).isNotEmpty();
            if (found_blocker) break;
        }
    }

    return bb;
}

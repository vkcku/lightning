const std = @import("std");

const t = @import("types.zig");

const SEED = 10;

pub const Key = u64;

const Randoms = struct {
    pieces: std.EnumArray(t.Side, std.EnumArray(t.Piece, std.EnumArray(t.Square, Key))) = .initUndefined(),
    castling: [16]Key = undefined,
    en_passant: std.EnumArray(t.Square, Key) = .initUndefined(),
    en_passant_null: Key = 0,
    sides: std.EnumArray(t.Side, Key) = .initUndefined(),
};

const randoms = blk: {
    @setEvalBranchQuota(30_000);

    var prng = std.Random.Xoshiro256.init(SEED);
    var r = prng.random();
    var zr: Randoms = .{};

    for (t.Side.values) |s| {
        for (t.Piece.values) |p| {
            for (t.Square.values) |sq| {
                zr.pieces.getPtr(s).getPtr(p).set(sq, r.int(Key));
            }
        }
    }

    for (0..zr.castling.len) |i| {
        zr.castling[i] = r.int(Key);
    }

    zr.en_passant_null = r.int(Key);
    for (t.Square.values) |sq| {
        zr.en_passant.set(sq, r.int(Key));
    }

    for (t.Side.values) |s| {
        zr.sides.set(s, r.int(Key));
    }

    break :blk zr;
};

pub fn pieceKey(side: t.Side, piece: t.Piece, square: t.Square) Key {
    return randoms.pieces.getPtrConst(side).getPtrConst(piece).getPtrConst(square).*;
}

pub fn castlingKey(rights: u4) Key {
    return randoms.castling[rights];
}

pub fn enPassantKey(square: ?t.Square) Key {
    if (square) |sq| {
        return randoms.en_passant.getPtrConst(sq).*;
    }

    return randoms.en_passant_null;
}

pub fn sideKey(side: t.Side) Key {
    return randoms.sides.get(side);
}

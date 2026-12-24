const std = @import("std");

const Board = @import("Board.zig");
const t = @import("types.zig");

pub const ParseError = error{Invalid};

pub const STARTING_POSITION = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";

/// Return a new Board after parsing the given FEN string.
pub fn parse(fen: []const u8) ParseError!Board {
    var b: Board = .{};
    try parseInto(&b, fen);

    return b;
}

/// Parse the given FEN string and write it to the board. If the given
/// fenstring is invalid, the board may be left in an invalid state as well.
pub fn parseInto(b: *Board, fen: []const u8) ParseError!void {
    var iter = std.mem.splitScalar(u8, fen, ' ');

    // piece positions
    {
        const piece_positions = iter.next() orelse return ParseError.Invalid;

        var rank: i8 = 7;
        var file: u8 = 0;

        for (piece_positions) |c| {
            switch (c) {
                'P', 'N', 'B', 'R', 'Q', 'K' => {
                    const square = t.Square.init(
                        @fromBackingInt(@intCast(rank)),
                        @fromBackingInt(@intCast(file)),
                    );
                    b.setPiece(.white, t.Piece.fromChar(c).?, square);
                    file += 1;
                },
                'p', 'n', 'b', 'r', 'q', 'k' => {
                    const square = t.Square.init(
                        @fromBackingInt(@intCast(rank)),
                        @fromBackingInt(@intCast(file)),
                    );
                    b.setPiece(.black, t.Piece.fromChar(c).?, square);
                    file += 1;
                },
                '1'...'8' => file += (c - '0'),
                '/' => {
                    file = 0;
                    rank -= 1;
                },
                else => |c2| {
                    std.debug.print("invalid char: {c}\n", .{c2});
                    return ParseError.Invalid;
                },
            }
        }

        if (rank != 0) return ParseError.Invalid;
    }

    // active color
    {
        const active_color = iter.next() orelse return ParseError.Invalid;
        if (active_color.len != 1) return ParseError.Invalid;

        b.state.active = switch (active_color[0]) {
            'w' => .white,
            'b' => .black,
            else => return ParseError.Invalid,
        };
    }

    // castling
    {
        const castling = iter.next() orelse return ParseError.Invalid;
        if (castling.len < 1) return ParseError.Invalid;
        if (castling.len > 4) return ParseError.Invalid;

        for (castling) |c| {
            switch (c) {
                '-' => if (castling.len != 1) return ParseError.Invalid,
                'K' => b.state.castling.white_kingside = true,
                'Q' => b.state.castling.white_queenside = true,
                'k' => b.state.castling.black_kingside = true,
                'q' => b.state.castling.black_queenside = true,
                else => return ParseError.Invalid,
            }
        }
    }

    // en passant
    {
        const en_passant = iter.next() orelse return ParseError.Invalid;
        switch (en_passant.len) {
            1 => {
                if (en_passant[0] != '-') return ParseError.Invalid;

                b.state.en_passant = null;
            },
            2 => b.state.en_passant = t.Square.fromNotation(en_passant) orelse return ParseError.Invalid,
            else => return ParseError.Invalid,
        }
    }

    // halfmove clock
    {
        const halfmove = iter.next() orelse return ParseError.Invalid;
        b.state.halfmove_clock = std.fmt.parseInt(
            @TypeOf(b.state.halfmove_clock),
            halfmove,
            10,
        ) catch return ParseError.Invalid;
    }

    // fullmove clock
    {
        const fullmove = iter.next() orelse return ParseError.Invalid;
        b.state.fullmove_clock = std.fmt.parseInt(
            @TypeOf(b.state.fullmove_clock),
            fullmove,
            10,
        ) catch return ParseError.Invalid;
    }

    b.init();
}

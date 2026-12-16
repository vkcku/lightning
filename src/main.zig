const std = @import("std");
const assert = std.debug.assert;

const fenstring = @import("fenstring.zig");
const search = @import("search.zig").search;

pub fn main() !void {
    var board = try fenstring.parse(fenstring.STARTING_POSITION);
    while (board.isGameOver() == null) {
        const res = search(&board, 3);
        std.debug.print("{any}\n", .{res});
        assert(board.makeMove(res.best_move.?));
    }

    std.debug.print("{f}\n", .{board});
}

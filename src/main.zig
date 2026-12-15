const std = @import("std");
const assert = std.debug.assert;

const fenstring = @import("fenstring.zig");
const search = @import("search.zig").search;

pub fn main() !void {
    var board = try fenstring.parse(fenstring.STARTING_POSITION);
    if (search(&board, 4)) |move| {
        assert(board.makeMove(move));
    }

    std.debug.print("{f}\n", .{board});
}

const std = @import("std");
const assert = std.debug.assert;

const fenstring = @import("fenstring.zig");
const Searcher = @import("Searcher.zig");
const stdx = @import("stdx.zig");

const ONE_SECOND = 1;
const ONE_MINUTE = 60 * ONE_SECOND;

pub fn main(init: std.process.Init) !void {
    var board = try fenstring.parse(fenstring.STARTING_POSITION);
    var white_time = std.Io.Duration.fromSeconds(ONE_MINUTE * 5);
    var black_time = std.Io.Duration.fromSeconds(ONE_MINUTE * 5);

    while (board.isGameOver() == null) {
        const active = board.state.active;
        const start = std.Io.Timestamp.now(init.io, .boot);
        var searcher = Searcher.init(
            &board,
            .{
                .base_time_left = switch (active) {
                    .white => white_time,
                    .black => black_time,
                },
            },
            init.io,
        );
        const res = searcher.search();
        assert(board.makeMove(res.best_move.?));
        const end = std.Io.Timestamp.now(init.io, .boot);
        const time_taken = start.durationTo(end);

        switch (active) {
            .white => white_time = stdx.subDuration(white_time, time_taken),
            .black => black_time = stdx.subDuration(black_time, time_taken),
        }

        std.debug.print("{any}: {any} ({f})\n", .{ active, res, time_taken });
    }

    std.debug.print("status: {any}\n{f}\n", .{ board.isGameOver(), board });
}

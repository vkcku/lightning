//! A tool to help debug the engine's move generation by comparing perft
//! results against those of stockfish.
//!
//! The user can give a FEN string and a depth which is then used to find the
//! move that the engine generates that Stockfish does not generate or the
//! move that Stockfish generates but the engine does NOT generate. This will
//! run perft (divide to be more precise) at the given depth, then find the
//! first move that has a different number of nodes than that of Stockfish
//! and then make that move and then run it again with `depth - 1`. This
//! continues until we hit the case where depth is 1 at which point all the
//! generated moves should have a perft value of 1. Then this set of moves
//! can be compared between the two engines to find the extra or missing move.

const std = @import("std");
const assert = std.debug.assert;

const Board = @import("Board.zig");
const fenstring = @import("fenstring.zig");
const Move = @import("move.zig").Move;
const perft = @import("perft.zig");
const t = @import("types.zig");

const Stockfish = struct {
    reader_buf: [1024 * 2]u8,
    writer_buf: [1024 * 2]u8,

    writer: std.Io.File.Writer,
    reader: std.Io.File.Reader,

    io: std.Io,
    child: std.process.Child,

    /// Start the Stockfish child process and initialize all the required
    /// buffers. The given io is used throughout the lifetime.
    fn init(sf: *Stockfish, io: std.Io) !void {
        sf.child = try std.process.spawn(io, .{
            .argv = &[_][]const u8{"stockfish"},
            .stdin = .pipe,
            .stdout = .pipe,
            .stderr = .inherit,
        });

        sf.writer = sf.child.stdin.?.writerStreaming(io, &sf.writer_buf);
        sf.reader = sf.child.stdout.?.readerStreaming(io, &sf.reader_buf);
        sf.io = io;
    }

    /// Send the given command to Stockfish. A newline is not necessary.
    fn send(sf: *Stockfish, command: []const u8) !void {
        try sf.sendPartial(command);
        try sf.sendFinish();
    }

    /// Send a partial command to Stockfish without completing the command with
    /// a newline.
    fn sendPartial(sf: *Stockfish, command: []const u8) !void {
        _ = try sf.writer.interface.write(command);
    }

    /// Finish the send to Stockfish by sending a newline. This ensures the
    /// command is fully sent to the Stockfish process including any buffered
    /// partial commands.
    fn sendFinish(sf: *Stockfish) !void {
        _ = try sf.writer.interface.writeByte('\n');
        try sf.writer.interface.flush();
    }

    /// Wait until a line with the given prefix is found from Stockfish. This
    /// consumes any lines sent by Stockfish until then, including the matching
    /// line.
    fn waitUntil(sf: *Stockfish, prefix: []const u8) !void {
        while (true) {
            const line = try sf.reader.interface.takeDelimiterInclusive('\n');
            if (std.mem.startsWith(u8, line, prefix)) return;
        }
    }

    /// Read into the given writer until a line matching the given prefix is
    /// found. The matching line (including the newline) is also written into
    /// the writer. No flushing of the writer is done by this method.
    fn readInto(sf: *Stockfish, writer: *std.Io.Writer, prefix: []const u8) !void {
        while (true) {
            const line = try sf.reader.interface.takeDelimiterInclusive('\n');
            try writer.writeAll(line);
            if (std.mem.startsWith(u8, line, prefix)) return;
        }
    }

    /// Wait until Stockfish responds with `readyok` to `isready`.
    fn waitForReady(sf: *Stockfish) !void {
        try sf.send("isready");
        try sf.waitUntil("readyok");
    }

    /// Stop Stockfish gracefully and wait for it to stop. This also releases
    /// all the allocated memory. It is safe to call this multiple times.
    fn deinit(sf: *Stockfish) !void {
        if (sf.child.id == null) return;

        try sf.send("quit");
        _ = try sf.child.wait(sf.io);
    }

    /// Kill Stockfish without waiting for it to stop. This is safe to call after
    /// `deinit`.
    fn kill(sf: *Stockfish) void {
        sf.child.kill(sf.io);
    }
};

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len != 3) {
        std.debug.print(
            "usage: {s} <fen> <depth>\n",
            .{try std.process.executablePathAlloc(init.io, init.arena.allocator())},
        );
        std.process.exit(1);
    }

    const fen =
        if (streql(args[1], "start"))
            perft.FEN_STARTING_POSITION
        else if (streql(args[1], "kiwipete"))
            perft.FEN_KIWIPETE
        else if (streql(args[1], "pos3"))
            perft.FEN_POSITION_3
        else if (streql(args[1], "pos4"))
            perft.FEN_POSITION_4
        else if (streql(args[1], "pos5"))
            perft.FEN_POSITION_5
        else if (streql(args[1], "pos6"))
            perft.FEN_POSITION_6
        else
            args[1];

    var sf: Stockfish = undefined;
    try sf.init(init.io);
    defer sf.kill();
    defer sf.deinit() catch {};

    try sf.waitForReady();

    var writer = std.Io.Writer.Allocating.init(init.gpa);
    defer writer.deinit();

    var moves = Move.List{};
    var sf_results = perft.DivideResults{};
    var depth: u16 = try std.fmt.parseInt(u16, args[2], 10);

    while (depth > 0) : (depth -= 1) {
        sf_results.reset();
        writer.clearRetainingCapacity();

        try sf.sendPartial("position fen ");
        try sf.sendPartial(fen);
        if (moves.len > 0) {
            try sf.sendPartial(" moves ");
            for (moves.constSlice()) |mv| {
                try sf.sendPartial(&mv.from.notation());
                try sf.sendPartial(&mv.to.notation());
                try sf.sendPartial(" ");
            }
        }
        try sf.sendFinish();
        try sf.waitForReady();

        var perft_buf: ["go perft ".len + 5]u8 = undefined;
        const perft_cmd = try std.mem.print(&perft_buf, "go perft {d}", .{depth});

        try sf.send(perft_cmd);
        try sf.readInto(&writer.writer, "Nodes searched:");

        var iter = std.mem.splitScalar(u8, writer.written(), '\n');
        while (iter.next()) |line| {
            if (std.mem.startsWith(u8, line, "info")) continue;
            if (std.mem.startsWith(u8, line, "Nodes searched:")) continue;
            if (strip(line).len == 0) continue;

            // expected format: <from><to>: <nodes>
            const colon_index = std.mem.findScalar(u8, line, ':').?;
            const notation = line[0..colon_index];
            const nodes = line[colon_index + 1 ..];
            const kind: @TypeOf(moves.items[0].kind) = switch (notation.len) {
                4 => .quiet,
                5 => switch (notation[4]) {
                    'n' => .knight_promo,
                    'b' => .bishop_promo,
                    'r' => .rook_promo,
                    'q' => .queen_promo,
                    else => std.debug.panic("unexpected promotion: {s}", .{notation}),
                },
                else => std.debug.panic("unexpected notation character length: {s}", .{notation}),
            };

            sf_results.push(.{
                .move = .{
                    .from = t.Square.fromNotation(notation[0..2]).?,
                    .to = t.Square.fromNotation(notation[2..4]).?,
                    .kind = kind,
                },
                .nodes = try std.fmt.parseInt(u64, strip(nodes), 10),
            });
        }

        var board = try fenstring.parse(fen);
        for (moves.constSlice()) |mv| {
            assert(board.makeMove(mv));
        }
        const game_results = perft.divide(&board, depth);

        // Find the first one that differs, if any.
        for (game_results.constSlice()) |move| {
            if (findMove(&sf_results, move)) |sf_move| {
                if (move.nodes != sf_move.nodes) {
                    // At depth 1, the value for perft should be 1. If
                    // there's an issue, then it must be that either there's
                    // an extra move in our move generation or a missing move.
                    assert(depth > 1);
                    moves.push(move.move);
                    break;
                }
            } else {
                std.debug.print(
                    "error: extra move in game: {s}{s}\n\n{f}\nmoves played from the beginning:",
                    .{ move.move.from.notation(), move.move.to.notation(), board },
                );

                for (moves.constSlice()) |mv| {
                    std.debug.print("{any}\n", .{mv});
                }

                std.debug.print("\n\n", .{});

                return error.ExtraMove;
            }
        }

        for (sf_results.constSlice()) |sf_move| {
            if (findMove(&game_results, sf_move) == null) {
                std.debug.print(
                    "error: missing move in game, but found in stockfish: {s}{s}\n\n{f}\nmoves played from the beginning:",
                    .{ sf_move.move.from.notation(), sf_move.move.to.notation(), board },
                );

                for (moves.constSlice()) |mv| {
                    std.debug.print("{any}\n", .{mv});
                }

                std.debug.print("\n\n", .{});

                return error.MissingMove;
            }
        }
    }

    std.debug.print("no differing moves found at this depth :)\n", .{});
}

fn strip(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, &[_]u8{' '});
}

fn streql(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}

fn findMove(results: *const perft.DivideResults, move: perft.DivideMove) ?perft.DivideMove {
    for (results.constSlice()) |mv| {
        if (mv.move.from != move.move.from) continue;
        if (mv.move.to != move.move.to) continue;
        switch (move.move.kind) {
            .bishop_promo, .bishop_promo_capture => if (mv.move.kind == .bishop_promo or mv.move.kind == .bishop_promo_capture) return mv,
            .knight_promo, .knight_promo_capture => if (mv.move.kind == .knight_promo or mv.move.kind == .knight_promo_capture) return mv,
            .rook_promo, .rook_promo_capture => if (mv.move.kind == .rook_promo or mv.move.kind == .rook_promo_capture) return mv,
            .queen_promo, .queen_promo_capture => if (mv.move.kind == .queen_promo or mv.move.kind == .queen_promo_capture) return mv,
            else => return mv,
        }
    }

    return null;
}

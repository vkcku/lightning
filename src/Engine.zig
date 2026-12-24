const std = @import("std");
const assert = std.debug.assert;

const lightning = @import("lightning");
const stdx = @import("stdx");
const uci_options = @import("uci_options");

const Engine = @This();

const TimeLeft = struct {
    base: std.Io.Duration = .zero,
    increment: ?std.Io.Duration = null,
};

io: std.Io,
stdin: *std.Io.Reader,
stdout: *std.Io.Writer,
stdout_mu: std.Io.Mutex = .init,

board: lightning.Board = .{},
wtime: TimeLeft = .{},
btime: TimeLeft = .{},
searcher: lightning.Searcher = undefined,
search_thread: ?std.Thread = null,

pub fn run(engine: *Engine) !void {
    defer engine.stopSearch();

    engine.board = lightning.fenstring.parse(lightning.fenstring.STARTING_POSITION) catch unreachable;

    main_loop: while (true) {
        // TODO: Allocate the memory for the line so that there's no reliance
        // on the reader's buffer being large enough for a line.
        const line = try engine.stdin.takeDelimiter('\n') orelse return error.EndOfStream;
        const command = Command.parse(line) catch |err| {
            switch (err) {
                Command.Error.UnknownCommand => try engine.reportError("error: unknown command: '{s}'", .{line}),
                Command.Error.Invalid => try engine.reportError("error: invalid command: '{s}'", .{line}),
                Command.Error.EmptyCommand => {},
            }

            continue :main_loop;
        };

        switch (command) {
            .position => |p| {
                // Need to stop any current search to ensure the board is
                // not modified mid-search.
                engine.stopSearch();

                engine.board = lightning.fenstring.parse(p.fen) catch {
                    try engine.reportError("error: invalid FEN string: '{s}'", .{p.fen});
                    continue :main_loop;
                };

                // In case of an error in parsing the move or if the move
                // is illegal, the board state is in a weird state where
                // some of the moves may have been made. This is fine since
                // this usually means a bug from the GUI and if it's a user
                // doing this, then they would naturally send the corrected
                // `position <fen> moves <moves>` command again which would
                // put the board into a known state.
                if (p.moves) |moves| {
                    var iter = std.mem.splitScalar(u8, moves, ' ');
                    while (iter.next()) |notation| {
                        const move = parseNotation(&engine.board, notation) orelse {
                            try engine.reportError("error: invalid move: '{s}'", .{notation});
                            continue :main_loop;
                        };

                        if (engine.board.makeMove(move) == false) {
                            try engine.reportError("error: illegal move: '{s}'", .{notation});
                            continue :main_loop;
                        }
                    }
                }
            },
            .go => |go| {
                if (go.wtime) |wtime| {
                    engine.wtime.base = .fromMilliseconds(@bitCast(wtime));
                }

                if (go.winc) |winc| {
                    engine.wtime.increment = .fromMilliseconds(@bitCast(winc));
                }

                if (go.btime) |btime| {
                    engine.btime.base = .fromMilliseconds(@bitCast(btime));
                }

                if (go.binc) |binc| {
                    engine.btime.increment = .fromMilliseconds(@bitCast(binc));
                }

                // stop any existing search before starting next search
                engine.stopSearch();
                try engine.doSearch();
            },
            .stop => engine.stopSearch(),
            .isready => try engine.writeln("readyok"),
            .uci => try engine.writeln("id name lightning\nid author vkcku\nuciok"),
            .ucinewgame => {},
            .quit => return,
        }
    }
}

/// Parse the given notation into a valid move. If the notation is invalid,
/// this returns null.
pub fn parseNotation(board: *const lightning.Board, notation: []const u8) ?lightning.Move {
    if (notation.len != 4 and notation.len != 5) return null;

    const from = lightning.types.Square.fromNotation(notation[0..2]) orelse return null;
    const to = lightning.types.Square.fromNotation(notation[2..4]) orelse return null;
    const is_promotion = notation.len == 5;
    const is_capture = board.sides.getPtrConst(board.state.active.opposite()).isSet(to);

    if (is_promotion) {
        const promo_piece = lightning.types.Piece.fromChar(notation[4]) orelse return null;
        const kind: lightning.Move.Kind = if (is_capture) switch (promo_piece) {
            .knight => .knight_promo_capture,
            .bishop => .bishop_promo_capture,
            .rook => .rook_promo_capture,
            .queen => .queen_promo_capture,
            else => return null,
        } else switch (promo_piece) {
            .knight => .knight_promo,
            .bishop => .bishop_promo,
            .rook => .rook_promo,
            .queen => .queen_promo,
            else => return null,
        };

        return .{ .from = from, .to = to, .kind = kind };
    }

    if (is_capture) {
        return .{ .from = from, .to = to, .kind = .capture };
    }

    const from_piece = board.pieceAt(board.state.active, from) orelse return null;
    const kind: lightning.Move.Kind = blk: switch (from_piece) {
        .pawn => {
            const is_double_push = @abs(@as(i8, @backingInt(from.rank())) - @as(i8, @backingInt(to.rank()))) == 2;
            if (is_double_push) break :blk .double_pawn_push;

            const is_enpassant = from.file() != to.file();
            if (is_enpassant) break :blk .en_passant_capture;

            break :blk .quiet;
        },
        .king => {
            const to_file = to.file();

            // The only time the king can move more than one file at a time is
            // when it castles.
            const is_castle = @abs(@as(i8, @backingInt(from.file())) - @as(i8, @backingInt(to_file))) > 1;
            if (is_castle == false) break :blk .quiet;

            if (to_file == .g) break :blk .king_castle;

            break :blk .queen_castle;
        },
        else => .quiet,
    };

    return .{ .from = from, .to = to, .kind = kind };
}

/// Start the search in a separate thread.
fn doSearch(engine: *Engine) !void {
    const time_left = switch (engine.board.state.active) {
        .white => &engine.wtime,
        .black => &engine.btime,
    };

    engine.searcher = lightning.Searcher.init(
        &engine.board,
        .{
            .base_time_left = time_left.base,
            .increment_time = time_left.increment orelse .zero,
            .max_depth = 20,
        },
        engine.io,
    );

    engine.search_thread = try std.Thread.spawn(.{}, search, .{engine});
    // fastchess requires info but we don't support it
    if (uci_options.compliance) {
        try engine.writeln("info score 1");
    }
}

fn stopSearch(engine: *Engine) void {
    if (engine.search_thread) |thread| {
        engine.searcher.stop();
        thread.join();
        engine.search_thread = null;
    }
}

fn search(engine: *Engine) !void {
    const results = engine.searcher.search();

    if (results.best_move) |move| {
        try engine.println("bestmove {s}{s}", .{ move.from.notation(), move.to.notation() });
    } else {
        try engine.writeln("bestmove (none)");
    }
}

fn reportError(engine: *Engine, comptime fmt: []const u8, args: anytype) !void {
    if (uci_options.compliance) std.debug.panic(fmt, args);
    try engine.println(fmt, args);
}

/// Write the given bytes to stdout and flush it.
fn write(engine: *Engine, bytes: []const u8) !void {
    try engine.stdout_mu.lock(engine.io);
    defer engine.stdout_mu.unlock(engine.io);

    try engine.stdout.writeAll(bytes);
    try engine.stdout.flush();
}

/// Write the given bytes followed by a newline and flush it.
fn writeln(engine: *Engine, bytes: []const u8) !void {
    try engine.stdout_mu.lock(engine.io);
    defer engine.stdout_mu.unlock(engine.io);

    try engine.stdout.writeAll(bytes);
    try engine.stdout.writeByte('\n');
    try engine.stdout.flush();
}

fn print(engine: *Engine, comptime fmt: []const u8, args: anytype) !void {
    try engine.stdout_mu.lock(engine.io);
    defer engine.stdout_mu.unlock(engine.io);

    try engine.stdout.print(fmt, args);
    try engine.stdout.flush();
}

/// Print the given formatted string followed by a newline to stdout and flush it.
fn println(engine: *Engine, comptime fmt: []const u8, args: anytype) !void {
    try engine.print(fmt ++ "\n", args);
}

const Command = union(enum) {
    const Error = error{ UnknownCommand, EmptyCommand, Invalid };

    position: struct {
        fen: []const u8 = undefined,
        moves: ?[]const u8 = null,
    },
    go: struct {
        wtime: ?u64 = null,
        winc: ?u64 = null,
        btime: ?u64 = null,
        binc: ?u64 = null,
    },
    stop: void,
    ucinewgame: void,
    isready: void,
    uci: void,
    quit: void,

    fn parse(input_line: []const u8) Error!Command {
        const line = stdx.strip(input_line);
        if (line.len == 0) return Error.EmptyCommand;

        var iter = std.mem.splitScalar(u8, line, ' ');
        const command_tag = stdx.stringToUnionEnum(Command, iter.first()) orelse return Error.UnknownCommand;

        switch (command_tag) {
            // position [fen <fenstring> | startpos ] moves <move1> .... <movei>
            .position => {
                var command: Command = .{ .position = .{} };

                var fen_start = iter.index orelse return Error.Invalid;
                var fen_end = iter.index;

                const fen_or_startpos = iter.next().?;
                if (stdx.streql(fen_or_startpos, "fen")) {
                    fen_start = iter.index orelse return Error.Invalid;
                    while (iter.next()) |s| {
                        if (stdx.streql(s, "moves")) break;
                        fen_end = iter.index;
                    }
                    command.position.fen = stdx.strip(line[fen_start .. fen_end orelse line.len]);
                } else {
                    if (stdx.streql(fen_or_startpos, "startpos") == false) return Error.Invalid;
                    command.position.fen = lightning.fenstring.STARTING_POSITION;

                    // consume the 'moves' token if present
                    _ = iter.next();
                    fen_end = iter.index;
                }

                const has_moves = iter.peek() != null;
                if (has_moves) {
                    command.position.moves = stdx.strip(line[fen_end orelse return Error.Invalid ..]);
                }

                return command;
            },
            .go => {
                const Subcommand = enum { wtime, btime, winc, binc };

                var command: Command = .{ .go = .{} };
                while (iter.next()) |s| {
                    const subcommand = std.meta.stringToEnum(Subcommand, s) orelse return Error.Invalid;
                    switch (subcommand) {
                        .wtime => {
                            const wtime = iter.next() orelse return Error.Invalid;
                            command.go.wtime = std.fmt.parseInt(u64, wtime, 10) catch return Error.Invalid;
                        },
                        .btime => {
                            const btime = iter.next() orelse return Error.Invalid;
                            command.go.btime = std.fmt.parseInt(u64, btime, 10) catch return Error.Invalid;
                        },
                        .winc => {
                            const winc = iter.next() orelse return Error.Invalid;
                            command.go.winc = std.fmt.parseInt(u64, winc, 10) catch return Error.Invalid;
                        },
                        .binc => {
                            const binc = iter.next() orelse return Error.Invalid;
                            command.go.binc = std.fmt.parseInt(u64, binc, 10) catch return Error.Invalid;
                        },
                    }
                }

                return command;
            },
            inline else => |tag| return @unionInit(Command, @tagName(tag), {}),
        }
    }
};

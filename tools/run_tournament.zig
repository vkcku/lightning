const std = @import("std");
const assert = std.debug.assert;

const TOURNAMENTS_DIR = "tournaments";
const WEIGHTS_DIR = TOURNAMENTS_DIR ++ "/" ++ "model-weights";
const OPENING_BOOK_PATH = TOURNAMENTS_DIR ++ "/" ++ "opening-book.pgn";

pub fn main(init: std.process.Init) !void {
    const gpa = init.arena.allocator();

    const args = try init.minimal.args.toSlice(gpa);
    if (args.len != 2) {
        std.debug.print("usage: run-tournament <path_to_lightning>\n", .{});
        for (args) |a| {
            std.debug.print("{s}\n", .{a});
        }
        std.process.exit(1);
    }

    var fastchess_cmd: std.ArrayList([]const u8) = .empty;
    fastchess_cmd.appendSlice(gpa, &[_][]const u8{
        "fastchess",
        "-tournament",
        "roundrobin",
        "-each",
        "tc=10+0",
        "-pgnout",
        "file=tournament.pgn",
        "-openings",
        "file=" ++ OPENING_BOOK_PATH,
        "order=random",
        "-engine",
        gpa.print("cmd={s}", .{args[1]}) catch @panic("OOM"),
    }) catch @panic("OOM");

    const weights_dir = std.Io.Dir.cwd().openDir(init.io, WEIGHTS_DIR, .{ .iterate = true }) catch @panic("open model weights directory");
    var iter = weights_dir.iterate();
    while (try iter.next(init.io)) |entry| {
        assert(entry.kind == .file or entry.kind == .sym_link);
        const weights_path = std.fs.path.join(gpa, &[_][]const u8{ WEIGHTS_DIR, entry.name }) catch @panic("OOM");
        const name = entry.name[0 .. entry.name.len - ".pb.gz".len];

        fastchess_cmd.appendSlice(gpa, &[_][]const u8{
            "-engine",
            "cmd=lc0",
            gpa.print("args=\"--weights={s}\"", .{weights_path}) catch @panic("OOM"),
            gpa.print("name={s}", .{name}) catch @panic("OOM"),
            "nodes=1",
        }) catch @panic("OOM");
    }

    var child = try std.process.spawn(init.io, .{ .argv = fastchess_cmd.items });
    defer child.kill(init.io);

    const res = try child.wait(init.io);

    std.process.exit(res.exited);
}

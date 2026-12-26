const std = @import("std");

const Engine = @import("Engine.zig");

pub fn main(init: std.process.Init) !void {
    var stdin_buffer: [4096]u8 = undefined;
    var stdin = std.Io.File.stdin().readerStreaming(init.io, &stdin_buffer);

    // smaller buffer is enough since the buffer is almost always flushed
    // after every line
    var stdout_buffer: [2048]u8 = undefined;
    var stdout = std.Io.File.stdout().writerStreaming(init.io, &stdout_buffer);

    var engine: Engine = .{
        .io = init.io,
        .stdin = &stdin.interface,
        .stdout = .init(&stdout.interface),
    };
    try engine.run();
}

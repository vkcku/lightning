const Board = @import("Board.zig");
const Move = @import("move.zig").Move;

/// Generate all psuedo-legal moves at the given position.
pub fn generate(b: *const Board, moves: *Move.List) void {
    _ = b;
    _ = moves;
}

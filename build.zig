const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const exe = b.addExecutable(.{
        .name = "lightning",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });

    b.installArtifact(exe);

    // run step
    {
        const run_exe = b.addRunArtifact(exe);
        const run_step = b.step("run", "run the engine");
        run_step.dependOn(&run_exe.step);
    }
}

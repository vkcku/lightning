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
        const run_step = b.step("run", "Run the engine");
        run_step.dependOn(&run_exe.step);
    }

    // check step
    {
        const check_step = b.step("check", "Check the binary builds");
        check_step.dependOn(&exe.step);
    }

    // run perft debug
    {
        const perft_debug_exe = b.addExecutable(.{
            .name = "lightning-perft-debug",
            .root_module = b.createModule(.{
                .root_source_file = b.path("src/main_perft_debug.zig"),
                .target = target,
                .optimize = optimize,
            }),
        });
        const run_exe = b.addRunArtifact(perft_debug_exe);
        run_exe.addPassthruArgs();

        const run_step = b.step("perft:debug", "Run the perft debugger");
        run_step.dependOn(&run_exe.step);
    }

    // tests
    {
        const test_exe = b.addTest(.{
            .root_module = b.createModule(.{
                .root_source_file = b.path("src/test.zig"),
                .target = target,
                .optimize = optimize,
            }),
        });
        const test_run = b.addRunArtifact(test_exe);
        const test_step = b.step("test", "Run the tests");
        test_step.dependOn(&test_run.step);
    }

    // perft tests
    {
        const test_module = b.createModule(.{
            .root_source_file = b.path("src/perft.zig"),
            .target = target,
            .optimize = optimize,
        });
        const test_step = b.step("test:perft", "Run the perft tests");

        const positions = [_][]const u8{
            "starting",
            "kiwipete",
            "position 3",
            "position 4",
            "position 5",
            "position 6",
        };
        var test_cases: [positions.len]*std.Build.Step.Compile = undefined;
        var test_runs: [positions.len]*std.Build.Step.Run = undefined;

        inline for (0.., positions) |i, pos| {
            test_cases[i] = b.addTest(.{
                .root_module = test_module,
                .filters = &[_][]const u8{"perft " ++ pos},
            });
            test_runs[i] = b.addRunArtifact(test_cases[i]);
            test_step.dependOn(&test_runs[i].step);
        }
    }
}

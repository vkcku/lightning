const std = @import("std");

pub fn build(b: *std.Build) void {
    // build options
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const build_steps = .{
        .check = b.step("check", "Check if all the main executables compile"),
        // currently this means nothing because there is no proper entry
        // point but this is currently used for printf debugging etc.
        .run = b.step("run", "Run the Lightning chess engine"),
        .perft_debug = b.step("perft:debug", "Run the peft debugger"),
        .@"test" = b.step("test", "Run all tests except the perft tests"),
        .test_perft = b.step("test:perft", "Run the perft tests"),
    };

    const stdx_module = b.createModule(.{
        .root_source_file = b.path("src/stdx.zig"),
        .target = target,
        .optimize = optimize,
    });
    const lightning_module = b.createModule(.{
        .root_source_file = b.path("src/lightning/root.zig"),
        .target = target,
        .optimize = optimize,
    });
    lightning_module.addImport("stdx", stdx_module);

    // main executable
    {
        const lightning = b.addExecutable(.{
            .name = "lightning",
            .root_module = b.createModule(.{
                .root_source_file = b.path("src/main.zig"),
                .target = target,
                .optimize = optimize,
            }),
        });
        lightning.root_module.addImport("lightning", lightning_module);
        lightning.root_module.addImport("stdx", stdx_module);

        const lightning_run = b.addRunArtifact(lightning);

        build_steps.run.dependOn(&lightning_run.step);
        build_steps.check.dependOn(&lightning.step);
    }

    // perft debug executable
    {
        const perft_debug = b.addExecutable(.{
            .name = "lightning-perft-debug",
            .root_module = b.createModule(.{
                .root_source_file = b.path("src/main_perft_debug.zig"),
                .target = target,
                .optimize = optimize,
            }),
        });
        perft_debug.root_module.addImport("lightning", lightning_module);
        perft_debug.root_module.addImport("stdx", stdx_module);

        const perft_debug_run = b.addRunArtifact(perft_debug);
        perft_debug_run.addPassthruArgs();

        build_steps.perft_debug.dependOn(&perft_debug_run.step);
        build_steps.check.dependOn(&perft_debug.step);
    }

    {
        const test_exe = b.addTest(.{
            .root_module = b.createModule(.{
                .root_source_file = b.path("src/lightning/test.zig"),
                .target = target,
                .optimize = optimize,
            }),
        });
        const test_run = b.addRunArtifact(test_exe);

        build_steps.@"test".dependOn(&test_run.step);
    }

    {
        const test_module = b.createModule(.{
            .root_source_file = b.path("src/lightning/perft.zig"),
            .target = target,
            .optimize = optimize,
        });
        test_module.addImport("stdx", stdx_module);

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
            build_steps.test_perft.dependOn(&test_runs[i].step);
        }
    }
}

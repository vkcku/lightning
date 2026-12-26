const std = @import("std");
const assert = std.debug.assert;

pub fn build(b: *std.Build) void {
    const build_steps = .{
        .check = b.step("check", "Check if all the main executables compile"),
        // currently this means nothing because there is no proper entry
        // point but this is currently used for printf debugging etc.
        .run = b.step("run", "Run the Lightning chess engine"),
        .run_tournament = b.step("run:tournament", "Play a tournament against a set of engines (this can take some time)"),
        .perft_debug = b.step("perft:debug", "Run the peft debugger"),
        .@"test" = b.step("test", "Run all tests except the perft tests"),
        .test_perft = b.step("test:perft", "Run the perft tests"),
        .test_compliance = b.step("test:compliance", "Run the compliance checks for the UCI engine"),
        .ci = b.step("ci", "Run all tests"),
    };

    const build_options = .{
        .target = b.standardTargetOptions(.{}),
        .optimize = b.standardOptimizeOption(.{}),
    };

    const stdx_module = b.createModule(.{
        .root_source_file = b.path("src/stdx.zig"),
        .target = build_options.target,
        .optimize = build_options.optimize,
    });
    const lightning_module = b.createModule(.{
        .root_source_file = b.path("src/lightning/root.zig"),
        .target = build_options.target,
        .optimize = build_options.optimize,
    });
    lightning_module.addImport("stdx", stdx_module);

    // main executable
    {
        const lightning = buildLightning(
            b,
            .{ .lightning_module = lightning_module, .stdx_module = stdx_module },
            .{ .target = build_options.target, .optimize = build_options.optimize },
        );
        const lightning_run = b.addRunArtifact(lightning);

        b.installArtifact(lightning);
        build_steps.run.dependOn(&lightning_run.step);
        build_steps.check.dependOn(&lightning.step);
    }

    // perft debug executable
    {
        const perft_debug = b.addExecutable(.{
            .name = "lightning-perft-debug",
            .root_module = b.createModule(.{
                .root_source_file = b.path("src/main_perft_debug.zig"),
                .target = build_options.target,
                .optimize = build_options.optimize,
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
                .target = build_options.target,
                .optimize = build_options.optimize,
            }),
        });
        test_exe.root_module.addImport("stdx", stdx_module);

        const test_run = b.addRunArtifact(test_exe);

        build_steps.@"test".dependOn(&test_run.step);
    }

    {
        const test_module = b.createModule(.{
            .root_source_file = b.path("src/lightning/perft.zig"),
            .target = build_options.target,
            .optimize = build_options.optimize,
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

    {
        const lightning = buildLightning(
            b,
            .{ .lightning_module = lightning_module, .stdx_module = stdx_module },
            .{ .target = build_options.target, .optimize = build_options.optimize, .uci_compliance = true },
        );

        const run = b.addSystemCommand(&[_][]const u8{ "fastchess", "--compliance" });
        run.addArtifactArg2(lightning, .{});

        build_steps.test_compliance.dependOn(&run.step);
    }

    {
        const lightning = buildLightning(
            b,
            .{ .lightning_module = lightning_module, .stdx_module = stdx_module },
            .{ .target = build_options.target, .optimize = .fast, .uci_compliance = true },
        );
        const run_tournament_exe = b.addExecutable(.{
            .name = "run-tournament",
            .root_module = b.createModule(.{
                .root_source_file = b.path("tools/run_tournament.zig"),
                .target = build_options.target,
                .optimize = .debug,
            }),
            .use_lld = false,
            .use_llvm = false,
        });
        const run_tournament = b.addRunArtifact(run_tournament_exe);
        run_tournament.addArtifactArg2(lightning, .{});

        build_steps.run_tournament.dependOn(&run_tournament.step);
        build_steps.check.dependOn(&run_tournament_exe.step);
    }

    {
        build_steps.ci.dependOn(build_steps.check);
        build_steps.ci.dependOn(build_steps.@"test");
        build_steps.ci.dependOn(build_steps.test_compliance);
        build_steps.ci.dependOn(build_steps.test_perft);
    }
}

fn buildLightning(
    b: *std.Build,
    deps: struct {
        lightning_module: *std.Build.Module,
        stdx_module: *std.Build.Module,
    },
    options: struct {
        target: std.Build.ResolvedTarget,
        optimize: std.builtin.Optimize,
        /// Whether the executable should be built for UCI compliance checks.
        uci_compliance: bool = false,
    },
) *std.Build.Step.Compile {
    const uci_options = b.addOptions();
    uci_options.addOption(bool, "compliance", options.uci_compliance);

    const exe = b.addExecutable(.{
        .name = "lightning",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = options.target,
            .optimize = options.optimize,
        }),
    });

    exe.root_module.addImport("lightning", deps.lightning_module);
    exe.root_module.addImport("stdx", deps.stdx_module);
    exe.root_module.addOptions("uci_options", uci_options);

    return exe;
}

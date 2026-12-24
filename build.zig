//    Copyright 2026 François Aucoin <frank@aucoinstats.com>
//    Licensed under the Apache License, Version 2.0 (the "License");
//    you may not use this file except in compliance with the License.
//    You may obtain a copy of the License at
//
//        http://www.apache.org/licenses/LICENSE-2.0
//
//    Unless required by applicable law or agreed to in writing, software
//    distributed under the License is distributed on an "AS IS" BASIS
//    WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//    See the License for the specific language governing permissions and
//    limitations under the License.

const std = @import("std");

const MODULE_NAME = "zig_source_struct_init_analyzer";
const CLI_NAME = "zssia";
const LIB_NAME = "zssiatools";
const C_COMPILE_FLAGS = &.{
    "-std=c23",
    "-Wall",
    "-Wextra",
    "-Werror",
    "-pedantic",
};

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    if (target.result.os.tag == .emscripten) {
        // Main module
        const mod = b.addModule(
            MODULE_NAME,
            .{
                .root_source_file = b.path("src/root.zig"),
                .target = target,
                .optimize = optimize,
                .link_libc = true,
                .single_threaded = true,
            },
        );

        // Emscripten Node.js executable (e.g., `node zssia.js`)
        {
            const obj = b.addObject(.{
                .name = b.fmt("{s}_main", .{CLI_NAME}),
                .root_module = b.createModule(.{
                    .root_source_file = b.path("src/main.zig"),
                    .target = target,
                    .optimize = optimize,
                    .link_libc = true,
                    .single_threaded = true,
                    .imports = &.{
                        .{
                            .name = MODULE_NAME,
                            .module = mod,
                        },
                    },
                }),
            });

            const emcc = b.addSystemCommand(&.{
                "emcc",
                "-sENVIRONMENT=node",
                "-sFORCE_FILESYSTEM=0",
                "-sEXIT_RUNTIME=1",
                "-sALLOW_MEMORY_GROWTH=1",
                "-o",
            });
            const js_out = emcc.addOutputFileArg(
                b.fmt("{s}_cli.js", .{CLI_NAME}),
            );
            emcc.addArtifactArg(obj);

            const install_wasm = b.addInstallDirectory(.{
                .source_dir = js_out.dirname(),
                .install_dir = .bin,
                .install_subdir = "",
            });
            install_wasm.step.dependOn(&emcc.step);
            b.getInstallStep().dependOn(&install_wasm.step);
        }

        // Emscripten Node.js library (to be used inside a Node.js program as a library, but should be used inside a Worker instance to avoid blocking the main thread)
        {
            const c_api_mod = b.createModule(.{
                .root_source_file = b.path("src/c_api.zig"),
                .target = target,
                .optimize = optimize,
                .link_libc = true,
                .single_threaded = true,
                .imports = &.{
                    .{
                        .name = MODULE_NAME,
                        .module = mod,
                    },
                },
            });

            const obj = b.addObject(.{
                .name = b.fmt("{s}_lib", .{CLI_NAME}),
                .root_module = c_api_mod,
            });

            const emcc = b.addSystemCommand(&.{
                "emcc",
                "-sENVIRONMENT=node,worker",
                "-sFORCE_FILESYSTEM=0",
                "-sMODULARIZE=1",
                "-sEXPORT_ES6=1",
                "-sINVOKE_RUN=0",
                "-sEXPORTED_FUNCTIONS=_zssia_extract_symbols_from_source_as_json,_zssia_alloc,_zssia_free", // Ideally we wouldn't have to hardcode the names here, but OK for now.
                "-sEXPORTED_RUNTIME_METHODS=HEAPU8",
                "-sALLOW_MEMORY_GROWTH=1",
                "-o",
            });
            const js_out = emcc.addOutputFileArg(
                b.fmt("{s}_lib.mjs", .{CLI_NAME}),
            );
            emcc.addArtifactArg(obj);

            const install_wasm = b.addInstallDirectory(.{
                .source_dir = js_out.dirname(),
                .install_dir = .bin,
                .install_subdir = "",
            });
            install_wasm.step.dependOn(&emcc.step);
            b.getInstallStep().dependOn(&install_wasm.step);
        }
    } else {
        // Main module
        const mod = b.addModule(MODULE_NAME, .{
            .root_source_file = b.path("src/root.zig"),
            .target = target,
            .optimize = optimize,
        });

        // Static library with C ABI
        const lib = b.addLibrary(.{
            .name = LIB_NAME,
            .root_module = b.createModule(.{
                .root_source_file = b.path("src/c_api.zig"),
                .target = target,
                .optimize = optimize,
                .imports = &.{
                    .{
                        .name = MODULE_NAME,
                        .module = mod,
                    },
                },
            }),
            .linkage = .static,
        });
        b.installArtifact(lib);
        lib.installHeader(
            b.path("src/c_api.h"),
            b.fmt("{s}.h", .{LIB_NAME}),
        );

        // Zig executable
        const exe = b.addExecutable(.{
            .name = CLI_NAME,
            .root_module = b.createModule(.{
                .root_source_file = b.path("src/main.zig"),
                .target = target,
                .optimize = optimize,
                .imports = &.{
                    .{
                        .name = MODULE_NAME,
                        .module = mod,
                    },
                },
            }),
        });
        b.installArtifact(exe);

        // C executable
        const c_exe_mod = b.createModule(.{
            .link_libc = true,
            .target = target,
            .optimize = optimize,
        });
        c_exe_mod.addCSourceFile(.{
            .file = b.path("src/main.c"),
            .flags = C_COMPILE_FLAGS,
        });
        c_exe_mod.linkLibrary(lib);

        const c_exe = b.addExecutable(.{
            .name = b.fmt("c_{s}", .{CLI_NAME}),
            .root_module = c_exe_mod,
        });
        b.installArtifact(c_exe);

        // C tests
        const c_tests_mod = b.createModule(.{
            .root_source_file = b.path("src/tests/c_tests.zig"),
            .link_libc = true,
            .target = target,
            .optimize = optimize,
        });
        c_tests_mod.addCSourceFile(.{
            .file = b.path("src/tests/test_1.c"),
            .flags = C_COMPILE_FLAGS,
        });
        c_tests_mod.linkLibrary(lib);

        // Check steps
        {
            const check_step = b.step("check", "Analyze everything without emitting binaries");

            const mod_test_check = b.addTest(.{
                .root_module = mod,
            });
            check_step.dependOn(&mod_test_check.step);

            const exe_check = b.addExecutable(.{
                .name = CLI_NAME,
                .root_module = exe.root_module,
            });
            check_step.dependOn(&exe_check.step);

            const exe_test_check = b.addTest(.{
                .root_module = exe.root_module,
            });
            check_step.dependOn(&exe_test_check.step);

            const lib_check = b.addLibrary(.{
                .name = LIB_NAME,
                .root_module = lib.root_module,
            });
            check_step.dependOn(&lib_check.step);

            const lib_test_check = b.addTest(.{
                .root_module = lib.root_module,
            });
            check_step.dependOn(&lib_test_check.step);
        }

        // Run steps
        {
            // run main
            const run_step = b.step("run", "Run the main CLI");

            const run_cmd = b.addRunArtifact(exe);
            run_cmd.addPassthruArgs();
            // run_cmd.step.dependOn(b.getInstallStep());
            run_step.dependOn(&run_cmd.step);

            const run_c_step = b.step("run_c", "Run the main C CLI");

            const run_c_cmd = b.addRunArtifact(c_exe);
            run_c_cmd.addPassthruArgs();
            // run_c_cmd.step.dependOn(b.getInstallStep());
            run_c_step.dependOn(&run_c_cmd.step);

            // run tests
            const run_tests = b.step("test", "Run tests");

            const test_filter = b.option(
                []const u8,
                "test-filter",
                "Filter unit tests by name",
            );

            const mod_test = b.addTest(.{
                .root_module = mod,
                .filters = if (test_filter) |f| &.{f} else &.{},
            });
            const run_mod_test = b.addRunArtifact(mod_test);
            run_tests.dependOn(&run_mod_test.step);

            const exe_test = b.addTest(.{
                .root_module = exe.root_module,
                .filters = if (test_filter) |f| &.{f} else &.{},
            });
            const run_exe_test = b.addRunArtifact(exe_test);
            run_tests.dependOn(&run_exe_test.step);

            const lib_test = b.addTest(.{
                .root_module = lib.root_module,
                .filters = if (test_filter) |f| &.{f} else &.{},
            });
            const run_lib_test = b.addRunArtifact(lib_test);
            run_tests.dependOn(&run_lib_test.step);

            const c_tests = b.addTest(.{
                .root_module = c_tests_mod,
                .filters = if (test_filter) |f| &.{f} else &.{},
            });
            const run_c_tests = b.addRunArtifact(c_tests);
            run_tests.dependOn(&run_c_tests.step);
        }
    }
}

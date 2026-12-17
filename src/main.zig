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
const builtin = @import("builtin");
const lib = @import("zig_source_struct_init_analyzer");

pub fn main(init: std.process.Init) !void {
    const allocator = init.arena.allocator();

    if (builtin.os.tag != .emscripten) {
        if (try std.Io.File.stdin().isTty(init.io)) {
            return error.StdinIsATerminal;
        }
    }

    var reader_buffer: [4096]u8 = undefined;
    var stdio_reader = std.Io.File.stdin().reader(init.io, &reader_buffer);
    const stdio_reader_ptr = &stdio_reader.interface;

    const source_code: [:0]const u8 = try stdio_reader_ptr.allocRemainingAlignedSentinel(
        allocator,
        .limited(64 * 1024 * 1024),
        std.mem.Alignment.@"1",
        0,
    );

    const stringified_json_symbols = try lib.extractSymbolsFromSourceAsJSON(
        allocator,
        source_code,
    );

    var writer_buffer: [4096]u8 = undefined;
    var stdout_writer = std.Io.File.stdout().writer(init.io, &writer_buffer);
    const stdout_writer_ptr = &stdout_writer.interface;

    try stdout_writer_ptr.writeAll(stringified_json_symbols);
    try stdout_writer_ptr.flush();
}

test main {
    try std.testing.expect(true);
}

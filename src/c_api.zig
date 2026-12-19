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

const backing_allocator = if (builtin.os.tag == .emscripten)
    std.heap.c_allocator
else if (builtin.single_threaded)
    if (builtin.link_libc) std.heap.c_allocator else std.heap.page_allocator
else
    std.heap.smp_allocator;

export fn zssia_extract_symbols_from_source_as_json(in_ptr: [*]const u8, in_len: usize, out_len: *usize) ?[*]const u8 {
    out_len.* = 0;
    if (in_len <= 1) {
        return null;
    }
    const out = lib.extractSymbolsFromSourceAsJSON(backing_allocator, in_ptr[0 .. in_len - 1 :0]) catch return null;
    out_len.* = out.len;
    return out.ptr;
}

export fn zssia_free(ptr: [*]const u8, len: usize) void {
    if (len == 0) {
        return;
    }
    backing_allocator.free(ptr[0..len]);
}

export fn zssia_alloc(len: usize) ?[*]u8 {
    if (len == 0) {
        return null;
    }
    const out = backing_allocator.alloc(u8, len) catch return null;
    std.debug.assert(len == out.len);
    return out.ptr;
}

test "zssia library" {
    {
        const source =
            \\const tuple = .{.message = "Hello" };
        ;

        var out_len: usize = undefined;
        const json = zssia_extract_symbols_from_source_as_json(
            source,
            source.len + 1,
            &out_len,
        ) orelse unreachable;
        defer zssia_free(json, out_len);
        try std.testing.expect(out_len > 2);

        var byte = zssia_alloc(1) orelse unreachable;
        _ = &byte;
        defer zssia_free(byte, 1);
    }

    {
        const source = "";
        var out_len: usize = undefined;
        const json = zssia_extract_symbols_from_source_as_json(
            source,
            source.len + 1,
            &out_len,
        );
        try std.testing.expectEqual(null, json);
        try std.testing.expectEqual(0, out_len);
    }
}

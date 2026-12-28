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

//! A module that exposes functions that can be used to extract symbol information
//! from Zig and Zon source code. Currently, the extraction is only concerned with
//! structure initializations and arrays of such structures.

const std = @import("std");
const Ast = std.zig.Ast;

/// A simple structure that holds information about a symbol.
pub const Symbol = struct {
    /// The symbol's field name, excluding the leading dot.
    field: []const u8,
    /// The symbol's start offset, including the leading dot.
    offset_start: usize,
    /// The symbol's end offset.
    offset_end: usize,
    /// The symbol's parent start offset, if any.
    parent_offset: ?usize = null,
    /// Whether the symbol is a variable declaration.
    is_var_decl: bool = false,

    const Self = @This();

    /// Allocates a symbol instance. The `field` is also allocated, in
    /// addition to the `Symbol` itself, so the `destroy` method should be called to
    /// dispose of the instance once it is no longer needed.
    pub fn create(allocator: std.mem.Allocator, value: Symbol) std.mem.Allocator.Error!*Self {
        const field_copy = try allocator.dupe(u8, value.field);
        errdefer allocator.free(field_copy);
        const self = try allocator.create(Self);
        self.* = .{
            .field = field_copy,
            .offset_start = value.offset_start,
            .offset_end = value.offset_end,
            .parent_offset = value.parent_offset,
            .is_var_decl = value.is_var_decl,
        };
        return self;
    }

    /// Destroys the symbol instance. Internally, `allocator.free` is called on the `field` data
    /// and then `allocator.destroy` is called on the instance itself.
    pub fn destroy(self: *const Self, allocator: std.mem.Allocator) void {
        allocator.free(self.field);
        allocator.destroy(self);
    }

    /// A convenience "static" method that can be used to deallocate a slice of symbol
    /// instances as well as each instance inside it.
    pub fn destroySlice(allocator: std.mem.Allocator, items: []*const Self) void {
        for (items) |item| {
            item.destroy(allocator);
        }
        allocator.free(items);
    }

    /// A convenience formatter implementation that can be used to print a summary
    /// of the instance.
    pub fn format(self: *const Self, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.print(
            \\{s}{{
            \\    .field = {s},
            \\    .offset_start = {d},
            \\    .offset_end = {d},
            \\    .parent_offset = {any},
            \\    .is_var_decl = {},
            \\}}
        ,
            .{
                @typeName(@TypeOf(self)),
                if (self.field.len == 0) "[empty]" else self.field,
                self.offset_start,
                self.offset_end,
                self.parent_offset,
                self.is_var_decl,
            },
        );
    }
};

test Symbol {
    const allocator = std.testing.allocator;

    const field = "hello";
    const offset_start: usize = 10;
    const offset_end: usize = 20;

    {
        const parent_offset: ?usize = 1;
        const is_var_decl: bool = false;

        const symbol: *Symbol = try .create(allocator, .{
            .field = field,
            .offset_start = offset_start,
            .offset_end = offset_end,
            .parent_offset = parent_offset,
        });
        defer symbol.destroy(allocator);

        try std.testing.expectEqualStrings(field, symbol.field);
        try std.testing.expectEqual(offset_start, symbol.offset_start);
        try std.testing.expectEqual(offset_end, symbol.offset_end);
        try std.testing.expectEqual(parent_offset, symbol.parent_offset);
        try std.testing.expectEqual(is_var_decl, symbol.is_var_decl);
    }

    {
        const parent_offset: ?usize = null;
        const is_var_decl: bool = true;

        const symbol: *Symbol = try .create(allocator, .{
            .field = field,
            .offset_start = offset_start,
            .offset_end = offset_end,
            .parent_offset = parent_offset,
            .is_var_decl = is_var_decl,
        });
        defer symbol.destroy(allocator);

        try std.testing.expectEqualStrings(field, symbol.field);
        try std.testing.expectEqual(offset_start, symbol.offset_start);
        try std.testing.expectEqual(offset_end, symbol.offset_end);
        try std.testing.expectEqual(parent_offset, symbol.parent_offset);
        try std.testing.expectEqual(is_var_decl, symbol.is_var_decl);

        // std.debug.print("\n\n{f}\n\n", .{symbol});
    }
}

const SymbolList = std.AutoHashMapUnmanaged(usize, *const Symbol);

fn putSymbolAndDestroyExistingIfLessPrecise(
    allocator: std.mem.Allocator,
    symbol_list: *SymbolList,
    symbol: *const Symbol,
) !void {
    const result = try symbol_list.getOrPut(allocator, symbol.offset_start);
    if (!result.found_existing or symbol.parent_offset != null) {
        if (result.found_existing) {
            const existing = result.value_ptr.*;
            existing.destroy(allocator);
        }
        result.value_ptr.* = symbol;
    }
}

fn extractSymbols(
    allocator: std.mem.Allocator,
    ast: *Ast,
    node: Ast.Node.Index,
    symbol_list: *SymbolList,
    parent_node_offset: ?usize,
) !void {
    var buffer: [2]Ast.Node.Index = undefined;

    if (ast.fullStructInit(&buffer, node)) |struct_init| {
        for (struct_init.ast.fields) |index| {
            const last_token = ast.lastToken(index);
            const offset_end = ast.tokenStart(last_token) + ast.tokenSlice(last_token).len;

            const first_token = ast.firstToken(index);
            if (first_token < 3) continue; // Just in case something is wrong, since we are not checking `ast.errors.len`...
            const name_token = first_token - 2;
            const dot_token = first_token - 3;

            const field_name = ast.tokenSlice(name_token);
            const byte_offset = ast.tokenStart(dot_token);

            if (symbol_list.get(byte_offset)) |s| { // NOTE: This is now needed to handle the symbols of type "variable declaration".
                if (s.parent_offset != null) {
                    return;
                }
            }

            const symbol = try Symbol.create(allocator, .{
                .field = field_name,
                .offset_start = byte_offset,
                .offset_end = offset_end,
                .parent_offset = parent_node_offset,
            });
            errdefer symbol.destroy(allocator);

            try putSymbolAndDestroyExistingIfLessPrecise(allocator, symbol_list, symbol);

            try extractSymbols(
                allocator,
                ast,
                index,
                symbol_list,
                byte_offset,
            );
        }
        return;
    }

    if (ast.fullArrayInit(&buffer, node)) |array_init| {
        for (array_init.ast.elements) |index| {
            const last_token = ast.lastToken(index);
            const offset_end = ast.tokenStart(last_token) + ast.tokenSlice(last_token).len;

            const first_token = ast.firstToken(index);
            const dot_token = first_token;

            const field_name = "";
            const byte_offset = ast.tokenStart(dot_token);

            if (symbol_list.get(byte_offset)) |s| { // NOTE: This is now needed to handle the symbols of type "variable declaration".
                if (s.parent_offset != null) {
                    return;
                }
            }

            const symbol = try Symbol.create(allocator, .{
                .field = field_name,
                .offset_start = byte_offset,
                .offset_end = offset_end,
                .parent_offset = parent_node_offset,
            });
            errdefer symbol.destroy(allocator);

            try putSymbolAndDestroyExistingIfLessPrecise(allocator, symbol_list, symbol);

            try extractSymbols(
                allocator,
                ast,
                index,
                symbol_list,
                byte_offset,
            );
        }
        return;
    }
}

/// Extracts the symbols from Zig (or Zon) source code and returns
/// a stringified JSON string whose memory is owned by `allocator`.
/// The function doesn't check the `errors` property on the `std.zig.Ast`
/// instance, which means that a non-error result is not an indication
/// of a validate syntax. Internally, the `std.zig.Ast.parse` function is
/// used with `std.zig.Ast.Mode == .zig`, even for "zon" documents, as we
/// are not concerned with validation. The returned value is a JSON string
/// representing an array of objects with the following TypeScript-like interface:
/// ```ts
/// interface Symbol {
///     // The symbol's field name, excluding the leading dot.
///     field: string;
///     // The symbol's start offset, including the leading dot.
///     offset_start: number;
///     // The symbol's end offset.
///     offset_end: number;
///     // The symbol's parent start offset, if any.
///     parent_offset?: number;
///     // Whether the symbol corresponds to a variable declaration that's a direct parent of
///     // a structure initialization field (or an array of such a structure initialization).
///     is_var_decl: boolean;
/// }
/// ```
pub fn extractSymbolsFromSourceAsJSON(allocator: std.mem.Allocator, source: [:0]const u8) ![]const u8 {
    const items = try extractSymbolsFromSource(allocator, source);
    defer Symbol.destroySlice(allocator, items);

    return try std.json.Stringify.valueAlloc(
        allocator,
        items,
        .{
            .emit_null_optional_fields = false,
        },
    );
}

test extractSymbolsFromSourceAsJSON {
    const allocator = std.testing.allocator;
    const source =
        \\const tuple = .{ .message = "Hello", };
        \\_ = tuple;
    ;

    const json_string = try extractSymbolsFromSourceAsJSON(allocator, source);
    defer allocator.free(json_string);

    const parsed_symbols = try std.json.parseFromSlice(
        []Symbol,
        allocator,
        json_string,
        .{ .ignore_unknown_fields = true },
    );
    defer parsed_symbols.deinit();

    const symbols = parsed_symbols.value;
    try std.testing.expectEqual(2, symbols.len);

    try std.testing.expectEqualStrings("tuple", symbols[0].field);
    try std.testing.expectEqual(0, symbols[0].offset_start);
    try std.testing.expectEqual(38, symbols[0].offset_end);
    try std.testing.expectEqual(true, symbols[0].is_var_decl);

    try std.testing.expectEqualStrings("message", symbols[1].field);
    try std.testing.expectEqual(0, symbols[1].parent_offset);
    try std.testing.expectEqual(17, symbols[1].offset_start);
    try std.testing.expectEqual(35, symbols[1].offset_end);
    try std.testing.expectEqual(false, symbols[1].is_var_decl);
}

fn checkIfNodeIsFullStructInitOrFullArrayInit(ast: *Ast, node: Ast.Node.Index) struct {
    success: bool,
    node: ?Ast.Node.Index = null,
} {
    var init = node;
    while (true) {
        switch (ast.nodeTag(init)) {
            .address_of => {
                init = ast.nodeData(init).node;
            },
            .grouped_expression => {
                init = ast.nodeData(init).node_and_token.@"0";
            },
            else => break,
        }
    }
    const out_node = if (init == node) null else init;
    var buffer: [2]Ast.Node.Index = undefined;
    if (ast.fullStructInit(&buffer, init)) |_| {
        return .{ .success = true, .node = out_node };
    } else if (ast.fullArrayInit(&buffer, init)) |_| {
        return .{ .success = true, .node = out_node };
    }
    return .{ .success = false };
}

/// Extracts the symbols from Zig (or Zon) source code and returns
/// a slice of `Symbol` instances whose memory is owned by `allocator`.
/// The function doesn't check the `errors` property on the `std.zig.Ast`
/// instance, which means that a non-error result is not an indication
/// of a validate syntax. Internally, the `std.zig.Ast.parse` function is
/// used with `std.zig.Ast.Mode == .zig`, even for "zon" documents, as we
/// are not concerned with validation. The returned slice should eventually
/// be disposed of by deinitializing both the slice and the `Symbol` instances
/// themselves. The module exposes a helper function called `Symbol.destroySlice`
/// that conveniently takes care of both operation types all at once.
pub fn extractSymbolsFromSource(allocator: std.mem.Allocator, source: [:0]const u8) ![]*const Symbol {
    var symbol_list: SymbolList = .empty;
    defer symbol_list.deinit(allocator);

    var ast = try Ast.parse(allocator, source, .{ .mode = .zig });
    defer ast.deinit(allocator);

    const tags = ast.nodes.items(.tag);

    for (tags, 0..) |_, raw_idx| {
        const node: Ast.Node.Index = @fromBackingInt(@intCast(raw_idx));
        var buffer_call: [1]Ast.Node.Index = undefined;
        var buffer_struct_init: [2]Ast.Node.Index = undefined;

        if (ast.fullVarDecl(node)) |var_decl| {
            if (var_decl.ast.init_node.unwrap()) |init_node_index| {
                const result = checkIfNodeIsFullStructInitOrFullArrayInit(&ast, init_node_index);
                if (result.success) {
                    const last_token = ast.lastToken(node);
                    const offset_end = ast.tokenStart(last_token) + ast.tokenSlice(last_token).len;
                    const offset_start = ast.tokenStart(var_decl.firstToken());
                    const identifier_name = ast.tokenSlice(var_decl.ast.mut_token + 1);

                    const symbol = try Symbol.create(allocator, .{
                        .field = identifier_name,
                        .offset_start = offset_start,
                        .offset_end = offset_end,
                        .parent_offset = null,
                        .is_var_decl = true,
                    });
                    errdefer symbol.destroy(allocator);

                    try putSymbolAndDestroyExistingIfLessPrecise(
                        allocator,
                        &symbol_list,
                        symbol,
                    );

                    const real_init_node_index = if (result.node) |n| n else init_node_index;

                    try extractSymbols(
                        allocator,
                        &ast,
                        real_init_node_index,
                        &symbol_list,
                        offset_start,
                    );
                }
            }
        } else if (ast.fullCall(&buffer_call, node)) |call| {
            for (call.ast.params, 0..) |index, id| {
                _ = id;
                try extractSymbols(
                    allocator,
                    &ast,
                    index,
                    &symbol_list,
                    null,
                );
            }
        } else if (ast.fullStructInit(&buffer_struct_init, node)) |struct_init| {
            // NOTE: The problem with this one is that we will catch some initializations
            // multiple time. That's why I am using a "set" (i.e., an instance of `std.AutoHashMapUnmanaged`).
            // But that problem only exists (I think) because I am using recursion. It's OK for now since this
            // is just a toy program, but ideally I would do things differently.

            _ = struct_init;

            try extractSymbols(
                allocator,
                &ast,
                node,
                &symbol_list,
                null,
            );
        }
    }

    var items = try allocator.alloc(*const Symbol, symbol_list.size);
    var i: usize = 0;

    var symbolIterator = symbol_list.valueIterator();
    while (symbolIterator.next()) |symbol| {
        items[i] = symbol.*;
        i += 1;
    }

    {
        const sortFunction = (struct {
            pub fn sortFunction(_: void, s1: *const Symbol, s2: *const Symbol) bool {
                return s1.offset_start < s2.offset_start;
            }
        }).sortFunction;
        std.mem.sortUnstable(*const Symbol, items, {}, sortFunction);
    }

    return items[0..];
}

test extractSymbolsFromSource {
    const allocator = std.testing.allocator;
    { // Zon source
        const source =
            \\.{
            \\    .message = "This is a test",
            \\    .value = 1234,
            \\    .items = .{
            \\        .{ .id = 1 },
            \\        .{ .id = 2 },
            \\        .{ .id = 3 },
            \\    },
            \\}
        ;
        const symbols = try extractSymbolsFromSource(allocator, source);
        defer Symbol.destroySlice(allocator, symbols);
        try std.testing.expectEqual(9, symbols.len);
        try std.testing.expectEqualStrings("message", symbols[0].field);
        try std.testing.expectEqual(null, symbols[0].parent_offset);
        try std.testing.expectEqualStrings("value", symbols[1].field);
        try std.testing.expectEqual(null, symbols[1].parent_offset);
        // for (symbols) |s| {
        //     std.debug.print("\n{f}\n", .{s});
        // }
    }
    { // Zig Source
        const source_1 =
            \\ const my_instance: MyType = &.{ .value = 0x11, .text = "hello" };
        ;
        const source_2 =
            \\ const my_instance: *const MyType = &.{ .value = 0x11, .text = "hello" };
        ;
        const source_3 =
            \\ const my_instance: MyType = (.{ .value = 0x11, .text = "hello" });
        ;

        const sources = [_][:0]const u8{ source_1, source_2, source_3 };

        for (sources) |source| {
            const symbols = try extractSymbolsFromSource(allocator, source);
            defer Symbol.destroySlice(allocator, symbols);

            try std.testing.expectEqual(3, symbols.len);

            try std.testing.expectEqualStrings("my_instance", symbols[0].field);
            try std.testing.expectEqual(null, symbols[0].parent_offset);
            try std.testing.expectEqual(true, symbols[0].is_var_decl);

            try std.testing.expectEqualStrings("value", symbols[1].field);
            try std.testing.expectEqual(symbols[0].offset_start, symbols[1].parent_offset);
            try std.testing.expectEqual(false, symbols[1].is_var_decl);

            try std.testing.expectEqualStrings("text", symbols[2].field);
            try std.testing.expectEqual(symbols[0].offset_start, symbols[2].parent_offset);
            try std.testing.expectEqual(false, symbols[2].is_var_decl);

            // for (symbols) |s| {
            //     std.debug.print("\n{f}\n", .{s});
            // }
        }
    }
}

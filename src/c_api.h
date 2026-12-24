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

#pragma once

#include <stddef.h>

// Extracts the "structure initialization"-related symbols from Zig (or Zon) source code and returns
// a pointer to a stringified JSON string for which the memory is owned by the library's
// internal allocator, and which memory must therefore be disposed of using `zssia_free`, once it's
// no longer needed.
//
// Parameters:
// * in_data: a pointer to a null-terminated C string representing the source code to be analyzed;
// * in_len: the string length plus the null character (i.e., `strlen(in_data) + 1`);
// * out_len: a pointer to a `size_t` value in which the output length will be stored.
//
// Notes:
// * The value pointed to by the returned pointer is not null-terminated;
// * A non-null returned value is not an indication of a valid syntax (the library isn't concerned with
// syntax validity);
// * A null returned value is indicative of either an out-of-memory failure or a parsing
// failure (i.e., a call to `std.zig.Ast.parse` that returns an error result).
//
// Upon success, the returned value is a JSON string
// that represents an array of objects with the following TypeScript-like interface:
//
// ```ts
// interface Symbol {
//     // The symbol's field name, excluding the leading dot.
//     field: string;
//     // The symbol's start offset, including the leading dot.
//     offset_start: number;
//     // The symbol's end offset.
//     offset_end: number;
//     // The symbol's parent start offset, if any.
//     parent_offset?: number;
//     // Whether the symbol corresponds to a variable declaration that's a direct parent of
//     // a structure initialization field (or an array of such a structure initialization).
//     is_var_decl: boolean;
// }
// ```
char *zssia_extract_symbols_from_source_as_json(const char *in_data, size_t in_len, size_t *out_len);

// Allocates memory using the library's internal allocator. The memory must be
// freed using `zssia_free` once it's no longer needed. A returned null pointer is indicative
// of an out-of-memory event.
void *zssia_alloc(size_t len);

// Deallocates memory explicitly allocated using `zssia_alloc` or implicitly allocated
// using `zssia_extract_symbols_from_source_as_json`. Note that the caller must keep track
// of both the pointer to the start of the memory as well as its length, because the library
// performs no such bookkeeping.
void zssia_free(void *ptr, size_t len);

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

/**
 * An interface that describes parts of our Emscripten module, as far as
 * our use of that module is concerned. The signatures for our exported
 * Zig library functions are defined. The Emscripten `HEAPU8` object is also
 * specified for convenience (when writing client code).
 */
interface MyModule {
    _zssia_extract_symbols_from_source_as_json: (in_ptr: number, in_len: number, out_len: number) => number;
    _zssia_alloc: (size: number) => number;
    _zssia_free: (ptr: number, len: number) => void;
    HEAPU8: Uint8Array;
}

/**
 * A simple interface that describes the "extracted" (from Zig/Zon source
 * code) symbol information. For now, symbols are provided for structure
 * initialization (anonymous and named), as well as array initializations
 * of such structures.
 */
interface SymbolInfo {
    /** The field name */
    field: string;
    /** The byte offset representing the start of the symbol in the source code, including the leading dot.  */
    offset_start: number;
    /** The byte offset representing the end of the symbol in the source code. */
    offset_end: number;
    /**
     * An optional property corresponding to the byte offset of the beginning of
     * the parent symbol, if the current symbol is nested. This property can be
     * used by the "client program" to reconstruct the tree.
     */
    parent_offset?: number;
    /**
     * Whether the symbol corresponds to a variable declaration that is a direct parent of
     * a structure initialization field (or an array of such a structure initialization).
     */
    is_var_decl: boolean;
}
# 0.17.3

* Improved variable declaration symbols for cases like `const instance: *const MyType = &.{ .value = 1 };` and `const instance: MyType = (.{ .value = 1 });`, which previously were not supported (i.e., cases where the assignment is not direct, but preceded by an `&` token or wrapped inside parentheses, respectively).
* Updated [./README.md](./README.md) to reflect the main changes.

# 0.17.2

* Wrapped the C tests inside a Zig test file to enable proper filtering.
* Added support for variable declaration symbols when the assignment is a structure initialization or an array initialization.
* Extended `Symbol` structure with `is_var_decl: bool`, which can be used to communicate whether the symbol is a variable declaration.
* Updated [./README.md](./README.md) to reflect the main changes.

# 0.17.1

* Added zero-length checks to exported functions in [src/c_api.zig](src/c_api.zig).
* Added error handling logic in [src-node/worker.mjs](src-node/worker.mjs).
* Added test coverage for zero-length inputs.

# 0.17.0

Initial release
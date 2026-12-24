# Zig Source Structure Initialization Analyzer

An experimental Zig and ZON source code analyzer library that extracts symbol information pertaining to structure initializations and arrays of such structures.

## Why I Needed This

The reason I created this project is because I wanted greater symbol depth than what was, at the moment, available through the [official Zig VS Code Extension](https://codeberg.org/ziglang/vscode-zig) (paired with [ZLS](https://github.com/zigtools/zls)). More precisely, I was working on an [experimental VS Code extension](https://github.com/FrancoisAucoin/vscode-zig-source-struct-init-analyzer) in which I was trying to implement something similar to VS Code's TypeScript symbol support for object declarations, which I personally find to be very convenient when navigating TypeScript source code.

## Dependencies

* A [Zig toolchain](https://ziglang.org/download/#release-0.17.1) (version `0.17.x`)
* (Optional) An [Emscripten SDK](https://emscripten.org/docs/getting_started/downloads.html) installation (I used `emsdk-6.0.9`)
* (Optional) A recent [Node.js](https://nodejs.org/en/download) installation
* (Optional) [GNU Make](https://www.gnu.org/software/make/)

## How To Use

Technically, everything that's needed to build the project is contained in the [build.zig](./build.zig) file (see `zig build --list-steps`, for instance). But I also created a [Makefile](./Makefile) (see `make` or `make help`) as a convenience for running examples and building with good enough defaults for the development host.

As mentioned above, the reason I created this project was to use its library's API inside my [experimental VS Code extension](https://github.com/FrancoisAucoin/vscode-zig-source-struct-init-analyzer), so I did put some extra effort into defining build configurations for targeting Emscripten's Wasm 32-bit for Node.js. And since, for several types of client codebases, one wouldn't want to block Node.js' main thread when executing the produced Wasm module, I created the [src-node/worker.mjs](./src-node/worker.mjs) program as a template for a Node.js `Worker` script. As an illustration of how that worker can be used in practice, I also created a simple [src-node/terminal.mjs](./src-node/terminal.mjs) program that can be used to launch a terminal-like session that communicates with that worker. For instance:

```sh
$ make run_emscripten_terminal
[file_path|quit|help]> ./build.zig.zon
[
  {
    field: 'name',
    offset_start: 651,
    offset_end: 691,
    is_var_decl: false
  },
  {
    field: 'version',
    offset_start: 697,
    offset_end: 716,
    is_var_decl: false
  },
  {
    field: 'fingerprint',
    offset_start: 722,
    offset_end: 755,
    is_var_decl: false
  },
  {
    field: 'minimum_zig_version',
    offset_start: 761,
    offset_end: 792,
    is_var_decl: false
  },
  {
    field: 'dependencies',
    offset_start: 798,
    offset_end: 817,
    is_var_decl: false
  },
  {
    field: 'paths',
    offset_start: 823,
    offset_end: 941,
    is_var_decl: false
  },
  {
    field: '',
    offset_start: 843,
    offset_end: 854,
    parent_offset: 823,
    is_var_decl: false
  },
  {
    field: '',
    offset_start: 864,
    offset_end: 879,
    parent_offset: 823,
    is_var_decl: false
  },
  {
    field: '',
    offset_start: 889,
    offset_end: 894,
    parent_offset: 823,
    is_var_decl: false
  },
  {
    field: '',
    offset_start: 904,
    offset_end: 913,
    parent_offset: 823,
    is_var_decl: false
  },
  {
    field: '',
    offset_start: 923,
    offset_end: 934,
    parent_offset: 823,
    is_var_decl: false
  }
]
[file_path|quit|help]> 
```

A similar result can be obtained natively (i.e., for the development host as a target) using something like this:

```sh
$ cat ./build.zig.zon | zig build run
[{"field":"name","offset_start":651,"offset_end":691,"is_var_decl":false},{"field":"version","offset_start":697,"offset_end":716,"is_var_decl":false},{"field":"fingerprint","offset_start":722,"offset_end":755,"is_var_decl":false},{"field":"minimum_zig_version","offset_start":761,"offset_end":792,"is_var_decl":false},{"field":"dependencies","offset_start":798,"offset_end":817,"is_var_decl":false},{"field":"paths","offset_start":823,"offset_end":941,"is_var_decl":false},{"field":"","offset_start":843,"offset_end":854,"parent_offset":823,"is_var_decl":false},{"field":"","offset_start":864,"offset_end":879,"parent_offset":823,"is_var_decl":false},{"field":"","offset_start":889,"offset_end":894,"parent_offset":823,"is_var_decl":false},{"field":"","offset_start":904,"offset_end":913,"parent_offset":823,"is_var_decl":false},{"field":"","offset_start":923,"offset_end":934,"parent_offset":823,"is_var_decl":false}]
```

## A Few Notes

* You will need `emcc` on your path to be able to build the Emscripten targets. And, depending on your host's Python 3 version and the version of your Emscripten SDK, you may need to set `EMSDK_PYTHON` with the path of a recent enough version of Python 3.
* This library does not perform validation, which means that the fact that some symbols get returned should not be viewed as an indication that the source's syntax is valid.
* The versioning approach used for this project is a little bit unconventional, but I think that it makes sense given the circumstances (i.e., given that the analyzer can only analyze code from its current Zig version, as it relies on `std.zig.Ast`). This project began at `0.17.0`, which matched the "minor" version of the Zig toolchain at that time. Given that the project analyzes Zig source code, it should, I think, follow the "minor" version number for compatibility, and use the "patch" version number for anything else. One problem with that, however, is that patches could introduce breaking changes, although I could always decide to create different branches if I ever decided to introduce such changes during `0.17.x`.
* My symbol extraction logic in [src/root.zig](./src/root.zig) is probably not optimal and therefore could likely be improved, although I guess it's OK for now given that my main goal is IDE-level experimentation, where the actual result matters more than the implementation details.
* For simplicity, as well as for increased security, the CLI binaries have been designed to work only with UNIX piped streams, such that, for better or worse, there are no disk I/O operations being performed.
* The analyzer offers support for variable declaration symbols when the assignment is a structure initialization or an array initialization. It appears to be working fine, except for situations where the structure (or array) initialization is not the direct node being assigned. For example, while `const my_instance: MyType = .{ .value = 1 };` will provide a `my_instance` parent symbol for `value`, something like `const my_instance_ptr: *const MyType = &.{ .value = 1 };` won't. That will be the case for any situation where the actual initialization is not a directly-assigned node (e.g., parentheses, reference, `@as` wrapper, etc.). That's OK for now, but obviously it would be nice to add support for those cases as well in the future.

## Copyright

Copyright (c) 2026 François Aucoin. All rights reserved.

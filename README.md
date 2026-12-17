# Zig Source Structure Initialization Analyzer

An experimental Zig and Zon source code analyzer library that extracts symbol information pertaining to structure initializations and arrays of such structures.

## Why I Needed This

The reason I created this project is because I wanted greater symbol depth than what was, at the moment, available through the [official Zig VS Code Extension](https://codeberg.org/ziglang/vscode-zig) (paired with [ZLS](https://github.com/zigtools/zls)). More precisely, I was working on an [experimental VS Code extension](https://github.com/FrancoisAucoin/vscode-zig-source-struct-init-analyzer) in which I was trying to implement something similar to VS Code's TypeScript symbol support for object declarations, which I personally find to be very convenient when navigating TypeScript source code.

## Dependencies

* A [Zig toolchain](https://ziglang.org/download/#release-0.17.1) (version `0.17.x`)
* (Optional) An [Emscripten SDK](https://emscripten.org/docs/getting_started/downloads.html) installation (I used `emsdk-6.0.9`)
* (Optional) A recent [Node.js](https://nodejs.org/en/download) installation
* (Optional) [GNU Make](https://www.gnu.org/software/make/)

## How To Use

Technically, everything that's needed to build the project is contained in [build.zig](./build.zig) file (see `zig build --list-steps`, for instance). But I also created a [Makefile](./Makefile) (see `make` or `make help`) as a convenience for running examples and building with good enough defaults for the development host.

As mentioned above, the reason I created this project was to use its library's API inside my [experimental VS Code extension](https://github.com/FrancoisAucoin/vscode-zig-source-struct-init-analyzer), so I did put some extra effort into defining build configurations for targeting Emscripten's Wasm 32-bit for Node.js. And since, for several types of client codebases, one wouldn't want to block Node.js' main thread when executing the produced Wasm module, I created the [src-node/worker.mjs](./src-node/worker.mjs) program as a template for a Node.js `Worker` script. As an illustration of how that worker can be used in practice, I also created a simple [src-node/terminal.mjs](./src-node/terminal.mjs) program that can be used to launch a terminal-like session that communicates with that worker. For instance:

```sh
$ make run_emscripten_terminal
[file_path|quit|help]> ./build.zig.zon
[
  { field: 'name', offset_start: 7, offset_end: 47 },
  { field: 'version', offset_start: 53, offset_end: 72 },
  { field: 'fingerprint', offset_start: 78, offset_end: 111 },
  { field: 'minimum_zig_version', offset_start: 117, offset_end: 148 },
  { field: 'dependencies', offset_start: 154, offset_end: 173 },
  { field: 'paths', offset_start: 179, offset_end: 297 },
  { field: '', offset_start: 199, offset_end: 210, parent_offset: 179 },
  { field: '', offset_start: 220, offset_end: 235, parent_offset: 179 },
  { field: '', offset_start: 245, offset_end: 250, parent_offset: 179 },
  { field: '', offset_start: 260, offset_end: 269, parent_offset: 179 },
  { field: '', offset_start: 279, offset_end: 290, parent_offset: 179 }
]
[file_path|quit|help]> 
```

A similar result can be obtained natively (i.e., for the development host as a target) using something like this:

```sh
$ cat ./build.zig.zon | zig build run
[{"field":"name","offset_start":7,"offset_end":47},{"field":"version","offset_start":53,"offset_end":72},{"field":"fingerprint","offset_start":78,"offset_end":111},{"field":"minimum_zig_version","offset_start":117,"offset_end":148},{"field":"dependencies","offset_start":154,"offset_end":173},{"field":"paths","offset_start":179,"offset_end":297},{"field":"","offset_start":199,"offset_end":210,"parent_offset":179},{"field":"","offset_start":220,"offset_end":235,"parent_offset":179},{"field":"","offset_start":245,"offset_end":250,"parent_offset":179},{"field":"","offset_start":260,"offset_end":269,"parent_offset":179},{"field":"","offset_start":279,"offset_end":290,"parent_offset":179}]
```

or, even better, if you have `jq` on your path, something like this:

```sh
$ cat ./build.zig.zon | zig build run | jq
[
  {
    "field": "name",
    "offset_start": 7,
    "offset_end": 47
  },
  {
    "field": "version",
    "offset_start": 53,
    "offset_end": 72
  },
  {
    "field": "fingerprint",
    "offset_start": 78,
    "offset_end": 111
  },
  {
    "field": "minimum_zig_version",
    "offset_start": 117,
    "offset_end": 148
  },
  {
    "field": "dependencies",
    "offset_start": 154,
    "offset_end": 173
  },
  {
    "field": "paths",
    "offset_start": 179,
    "offset_end": 297
  },
  {
    "field": "",
    "offset_start": 199,
    "offset_end": 210,
    "parent_offset": 179
  },
  {
    "field": "",
    "offset_start": 220,
    "offset_end": 235,
    "parent_offset": 179
  },
  {
    "field": "",
    "offset_start": 245,
    "offset_end": 250,
    "parent_offset": 179
  },
  {
    "field": "",
    "offset_start": 260,
    "offset_end": 269,
    "parent_offset": 179
  },
  {
    "field": "",
    "offset_start": 279,
    "offset_end": 290,
    "parent_offset": 179
  }
]
```

## A Few Notes

* You will need `emcc` on your path to be able to build the Emscripten targets. And, depending on your host's Python 3 version and the version of your Emscripten SDK, you may need to set `EMSDK_PYTHON` with the path of a recent enough version of Python 3.
* This library does not perform validation, which means that the fact that some symbols get returned should not be viewed as an indication that the source's syntax is valid.
* The versioning approach used for this project is a little bit unconventional, but I think that it makes sense given the circumstances (i.e., given that the analyzer can only analyze code from its current Zig version, as it relies on `std.zig.Ast`). This project began at `0.17.0`, which matched the "minor" version of the Zig toolchain at that time. Given that the project analyzes Zig source code, it should, I think, follow the "minor" version number for compatibility, and use the "patch" version number for anything else. One problem with that, however, is that patches could introduce breaking changes, although I could always decide to create different branches if I ever decided to introduce such changes during `0.17.x`.
* As mentioned earlier, my goal with this project was to create an analyzer that would allow a client program (i.e., an IDE or and IDE extension) to contribute Zig symbol information similar to what's contributed for TypeScript in VS Code, as far as object/structure initialization is concerned. While I have the basics in place, in a future version, I would like the analyzer to also return symbols for local assignments (i.e., initializations with assignments that are not globally scoped). Assuming a non-global scope, an example would be `const tuple = .{ .value = 1 };`, for which the analyzer would return the symbol for `.value`, but also for `tuple` as the parent of `.value`. But I need to be careful when implementing that because I don't want my extension to compete with the existing extension's symbols. That's why I decided to start simple and fine-tune later.
* My symbol extraction logic in [src/root.zig](./src/root.zig) is probably not optimal and therefore could likely be improved, although I guess it's OK for now given that my main goal is IDE-level experimentation, where the actual result matters more than the implementation details.
* For simplicity, as well as for increased security, the CLI binaries have been designed to work only with UNIX piped streams, such that, for better or worse, there are no disk I/O operations being performed.

## Copyright

Copyright (c) 2026 François Aucoin. All rights reserved.

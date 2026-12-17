#	Copyright 2026 François Aucoin <frank@aucoinstats.com>
#	Licensed under the Apache License, Version 2.0 (the "License");
#	you may not use this file except in compliance with the License.
#	You may obtain a copy of the License at
#
#		http://www.apache.org/licenses/LICENSE-2.0
#
#	Unless required by applicable law or agreed to in writing, software
#	distributed under the License is distributed on an "AS IS" BASIS
#	WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
#	See the License for the specific language governing permissions and
#	limitations under the License.

MY_NATIVE_INSTALL_DIR := dist/native
MY_EMSCRIPTEN_INSTALL_DIR := dist/emscripten

.PHONY: help test build_native build_emscripten build_all run_native run_emscripten run_emscripten_terminal

help:
	@echo ""
	@echo "Usage: make [target]"
	@echo ""
	@echo "Targets:"
	@echo "    help                       Prints this help information."
	@echo "    build_native               Builds the binaries and libraries for the current host."
	@echo "    build_emscripten           Builds the Wasm32 Emscripten (Node.js host) modules."
	@echo "    build_all                  A shortcut for running both 'build_native' and 'build_emscripten'."
	@echo "    test                       Runs all Zig tests."
	@echo "    run_native                 Runs the simple examples for the host-native binaries."
	@echo "    run_emscripten             Runs the simple Wasm32 Emscripten examples in Node.js."
	@echo "    run_emscripten_terminal    Starts a simple Node.js interactive terminal that allows"
	@echo "                               extracting symbol information from Zig and Zon source files."
	@echo ""
	@echo "Notes:"
	@echo "    - The Emscripten-related targets expect the \"emcc\" compiler to be on the PATH."
	@echo ""
	@echo "    - Recent Emscripten toolchain versions expect a recent version of Python 3. If your system's default"
	@echo "    Python 3 installation is too old, use the 'EMSDK_PYTHON' environment variable to tell Emscripten"
	@echo "    which installation to use."
	@echo ""
	@echo "    - Binaries and libraries are built using Zig's \"safe\" mode."
	@echo ""

test:
	@zig build test --summary all

build_native:
	@zig build \
		-Doptimize=safe \
		-p "${MY_NATIVE_INSTALL_DIR}" \
		--summary all

build_emscripten:
	@zig build \
		-Dtarget=wasm32-emscripten \
		-Doptimize=safe \
		-p "${MY_EMSCRIPTEN_INSTALL_DIR}" \
		--summary all

build_all: build_native build_emscripten

run_native: build_native
	@echo -e "\n--- Zig binary ---\n"
	@cat build.zig.zon | ${MY_NATIVE_INSTALL_DIR}/bin/zssia

	@echo -e "\n\n--- C Binary ---\n"
	@cat build.zig.zon | ${MY_NATIVE_INSTALL_DIR}/bin/c_zssia

	@echo -e "\n\n--- Zig run step ---\n"
	@cat build.zig.zon | zig build run

	@echo -e "\n\n--- C run step ---\n"
	@cat build.zig.zon | zig build run_c

run_emscripten: build_emscripten
	@cat build.zig.zon | node ${MY_EMSCRIPTEN_INSTALL_DIR}/bin/zssia_cli.js

run_emscripten_terminal: build_emscripten
	node src-node/terminal.mjs src-node/worker.mjs $$(pwd)/${MY_EMSCRIPTEN_INSTALL_DIR}/bin/zssia_lib.mjs
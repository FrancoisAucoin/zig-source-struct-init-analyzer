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

import { Worker } from "node:worker_threads";
import { createInterface } from "node:readline";
import { readFileSync } from "node:fs";
import { resolve as resolvePath } from "node:path";

if (process.argv.length !== 4) {
    console.error(`ERROR`);
    console.error(`usage: node terminal.mjs [worker_path] [module_path]`);
    process.exit(1);
}

const workerPath = process.argv[2];
if (!workerPath) {
    console.error(`Expecting worker path as first argument`);
    process.exit(1);
}

const modulePath = process.argv[3];
if (!modulePath) {
    console.error(`Expecting Emscripten JavaScript module path as second argument`);
    process.exit(1);
}

const worker = new Worker(resolvePath(workerPath), {
    workerData: {
        modulePath
    }
});

worker.on("message", event => {
    /** @type {SymbolInfo[]} */
    const symbols = JSON.parse(event);
    console.log(symbols);
    rl.prompt();
});

worker.once("online", () => {
    rl.prompt();
});

worker.on("error", error => {
    console.error(error);
    process.exit(1);
});

worker.on("exit", (exitCode) => {
    console.error(`Worker has exited with code: ${exitCode}`);
    process.exit(1);
});

const rl = createInterface({
    input: process.stdin,
    output: process.stdout,
    terminal: true,
    prompt: "[file_path|quit|help]> "
});

const printHelp = () => {
    console.log("Usage:")
    console.log(`\t* Enter a Zig (or Zon) source file path (absolute or relative) to extract its symbols.`);
    console.log(`\t\tExample: './build.zig.zon'`);
    console.log(`\t\tCurrent directory: ${process.cwd()}`);
    console.log(`\t* Enter 'help' to list this help information.`);
    console.log(`\t* Enter 'exit' or 'quit' to terminate this process.`);
};

rl.on("line", line => {
    if (line === "exit" || line === "quit") {
        process.exit(0);
    } else if (line === "help") {
        printHelp();
        rl.prompt();
    } else {
        try {
            const source = readFileSync(line, { encoding: "utf-8" });
            worker.postMessage(source);
        } catch (error) {
            console.error(error);
            rl.prompt();
        }
    }
});

rl.on("error", error => {
    console.error(error);
    process.exit(1);
});


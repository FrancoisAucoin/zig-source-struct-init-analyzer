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

#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <zssiatools.h>

// This is a simple example that illustrates how each of the three
// library functions can be used to:
// * Extract symbols from Zig (or Zon) source code (using `zssia_extract_symbols_from_source_as_json`);
// * Allocate memory (using `zssia_alloc`); and
// * Free the allocated memory (using `zssia_free`).
// Some of the checks performed herein technically wouldn't be required but are still presented
// for added emphasis.

static void test_non_empty();
static void test_empty();

int run_test()
{
    test_non_empty();
    test_empty();
    return 0;
}

static void test_non_empty()
{
    const char *zon_source = ".{ .value = 1 }";
    const size_t n = strlen(zon_source);

    const char *expected_output = "[{\"field\":\"value\",\"offset_start\":3,\"offset_end\":13,\"is_var_decl\":false}]";
    const size_t n_expected = strlen(expected_output);

    size_t out_len = 0;
    char *out = nullptr;
    out = zssia_extract_symbols_from_source_as_json(zon_source, n + 1, &out_len);
    if (!out)
    {
        fprintf(stderr, "ERROR: failed to allocate or parse\n");
        exit(EXIT_FAILURE);
    }
    if (out_len <= 2)
    {
        fprintf(stderr, "ERROR: not expecting empty JSON array\n");
        exit(EXIT_FAILURE); // NOTE: We don't cleanup for simplicity.
    }
    if (out_len != n_expected)
    {
        fprintf(stderr, "ERROR: expected output length %zu but got %zu\n", n_expected, out_len);
        exit(EXIT_FAILURE); // NOTE: We don't cleanup for simplicity.
    }

    // NOTE: Here we don't really need this null-terminated string, but we
    // create it nonetheless to illustrate the use of `zssia_alloc`, as well
    // as to emphasize the fact that `zssia_extract_symbols_from_source_as_json`
    // does not return a null-terminated string.
    char *null_terminated_out = zssia_alloc(out_len + 1);
    if (!null_terminated_out)
    {
        fprintf(stderr, "ERROR: failed to allocate\n");
        exit(EXIT_FAILURE); // NOTE: We don't cleanup for simplicity.
    }
    null_terminated_out[out_len] = '\0';
    memcpy(null_terminated_out, out, out_len);

    if (memcmp(null_terminated_out, expected_output, n_expected + 1) != 0)
    {
        fprintf(stderr, "ERROR: expected '%s' but got '%s'\n", expected_output, null_terminated_out);
        exit(EXIT_FAILURE); // NOTE: We don't cleanup for simplicity.
    }

    zssia_free(out, out_len);
    zssia_free(null_terminated_out, out_len + 1);
}

static void test_empty()
{
    const char *zon_source = "";
    const size_t n = strlen(zon_source);

    size_t out_len = 0;
    char *out = nullptr;
    out = zssia_extract_symbols_from_source_as_json(zon_source, n + 1, &out_len);
    if (out != nullptr)
    {
        fprintf(stderr, "ERROR: expected 'nullptr'\n");
        exit(EXIT_FAILURE);
    }
    if (out_len != 0)
    {
        fprintf(stderr, "ERROR: expected 'out_len = 0' but got out_len = %zu\n", out_len);
        exit(EXIT_FAILURE);
    }

    zssia_free(out, out_len); // no-op
}

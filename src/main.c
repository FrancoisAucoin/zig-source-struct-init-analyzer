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
#ifdef _WIN32
#include <io.h>
#define IS_TTY(stream) _isatty(_fileno(stream))
#else
#include <unistd.h>
#define IS_TTY(stream) isatty(fileno(stream))
#endif

#include <zssiatools.h>

#define MY_BUFFER_SIZE ((size_t)4096)
#define MY_MAX_INPUT_SIZE ((size_t)64 * 1024 * 1024)

void *my_realloc(void *ptr, size_t old_len, size_t new_len);

int main()
{
    if (IS_TTY(stdin))
    {
        fprintf(stderr, "ERROR: expecting data on STDIN\n");
        exit(EXIT_FAILURE);
    }

    char *source = nullptr;
    size_t cursor = 0;

    char buffer[MY_BUFFER_SIZE] = {};
    size_t n_bytes_read = {};

    while ((n_bytes_read = fread(buffer, 1, MY_BUFFER_SIZE, stdin)) > 0)
    {
        source = my_realloc(source, cursor, cursor + n_bytes_read);
        memcpy(source + cursor, buffer, n_bytes_read);
        cursor += n_bytes_read;

        if (cursor > MY_MAX_INPUT_SIZE)
        {
            fprintf(stderr, "ERROR: maximum input size of %zu bytes exceeded\n", MY_MAX_INPUT_SIZE);
            exit(EXIT_FAILURE);
        }
    }

    {
        source = my_realloc(source, cursor, cursor + 1);
        source[cursor + 1] = '\0'; // Add the sentinel
    }

    size_t out_len = {};
    char *json_string = zssia_extract_symbols_from_source_as_json(
        source,
        strlen(source) + 1,
        &out_len);
    if (!json_string)
    {
        fprintf(stderr, "ERROR: extraction failed\n");
        exit(EXIT_FAILURE);
    }

    json_string = my_realloc(json_string, out_len, out_len + 1);
    json_string[out_len] = '\0';

    fprintf(stdout, "%s", json_string);

    zssia_free(json_string, out_len + 1);

    return 0;
}

void *my_realloc(void *ptr, size_t old_len, size_t new_len)
{
    void *tmp = zssia_alloc(new_len);
    if (!tmp)
    {
        fprintf(stderr, "ERROR: failed to re-allocate\n");
        exit(EXIT_FAILURE);
    }
    memcpy(tmp, ptr, new_len <= old_len ? new_len : old_len);
    zssia_free(ptr, old_len);
    return tmp;
}

// SPDX-License-Identifier: MIT

#define PCRE2_CODE_UNIT_WIDTH 8
#include <pcre2.h>
#include <stdio.h>

#if PCRE2_MAJOR == 10 && PCRE2_MINOR < 33
#error "fJSchema requires PCRE2 10.33 or later"
#endif

// Keep these compilation statuses in sync with fjschema_pattern.
enum { pattern_ok = 0, pattern_syntax_error = 1, pattern_limit_exceeded = 2, pattern_engine_error = 3 };

enum {
    pattern_bytes = 65536,
    parentheses_limit = 250,
    match_limit = 1000000,
    depth_limit = 1000,
    heap_kib = 8192
};

static void explain(int error, char *message, size_t capacity)
{
    if (pcre2_get_error_message(error, (PCRE2_UCHAR *)message, capacity) < 0)
        snprintf(message, capacity, "PCRE2 error %d", error);
}

// Only the serialized buffer crosses the API boundary. The caller copies it
// into Fortran storage and immediately releases it with fjschema_pattern_free.
int fjschema_pattern_compile(const char *text, size_t length, uint8_t **bytes,
                             size_t *size, char *message, size_t capacity)
{
    if (length > pattern_bytes) {
        snprintf(message, capacity, "Pattern exceeds %d bytes", pattern_bytes);
        return pattern_limit_exceeded;
    }
    uint32_t unicode;
    if (pcre2_config(PCRE2_CONFIG_UNICODE, &unicode) != 0 || !unicode) {
        snprintf(message, capacity, "PCRE2 requires Unicode support");
        return pattern_engine_error;
    }
    pcre2_compile_context *ctx = pcre2_compile_context_create(NULL);
    if (!ctx) {
        explain(PCRE2_ERROR_NOMEMORY, message, capacity);
        return pattern_engine_error;
    }
    pcre2_set_parens_nest_limit(ctx, parentheses_limit);
    pcre2_set_newline(ctx, PCRE2_NEWLINE_LF);
    pcre2_set_compile_extra_options(ctx, PCRE2_EXTRA_ALT_BSUX);
    int error;
    PCRE2_SIZE offset;
    uint32_t flags = PCRE2_UTF | PCRE2_DOLLAR_ENDONLY | PCRE2_NEVER_BACKSLASH_C;
    const pcre2_code *code = pcre2_compile((PCRE2_SPTR)text, length, flags, &error, &offset, ctx);
    pcre2_compile_context_free(ctx);
    if (!code) {
        char detail[256];
        explain(error, detail, sizeof detail);
        snprintf(message, capacity, "Pattern at byte offset %zu: %s", (size_t)offset, detail);
        switch (error) {
        case PCRE2_ERROR_PARENTHESES_NEST_TOO_DEEP:
        case PCRE2_ERROR_PATTERN_TOO_LARGE:
        case PCRE2_ERROR_PATTERN_TOO_COMPLICATED:
            return pattern_limit_exceeded;
        case PCRE2_ERROR_HEAP_FAILED:
            return pattern_engine_error;
        default:
            return pattern_syntax_error;
        }
    }
    int rc = pcre2_serialize_encode(&code, 1, bytes, size, NULL);
    pcre2_code_free((pcre2_code *)code);
    if (rc == 1) return pattern_ok;
    explain(rc, message, capacity);
    return pattern_engine_error;
}

void fjschema_pattern_free(uint8_t *bytes)
{
    pcre2_serialize_free(bytes);
}

// Decode only trusted bytes generated in this process. All mutable match
// state belongs to this call, even for concurrent uses of the same schema.
int fjschema_pattern_search(const uint8_t *bytes, const char *text, size_t length,
                            char *message, size_t capacity)
{
    pcre2_code *code;
    int rc = pcre2_serialize_decode(&code, 1, bytes, NULL);
    if (rc != 1) {
        explain(rc, message, capacity);
        return -1;
    }
    pcre2_match_context *ctx = pcre2_match_context_create(NULL);
    pcre2_match_data *data = pcre2_match_data_create(1, NULL);
    if (ctx && data) {
        pcre2_set_match_limit(ctx, match_limit);
        pcre2_set_depth_limit(ctx, depth_limit);
        pcre2_set_heap_limit(ctx, heap_kib);
        rc = pcre2_match(code, (PCRE2_SPTR)text, length, 0, 0, data, ctx);
    } else {
        rc = PCRE2_ERROR_NOMEMORY;
    }
    pcre2_match_data_free(data);
    pcre2_match_context_free(ctx);
    pcre2_code_free(code);
    // Zero is a match with more captures than fit in our single output slot.
    if (rc >= 0) return 1;
    if (rc == PCRE2_ERROR_NOMATCH) return 0;
    explain(rc, message, capacity);
    return -1;
}

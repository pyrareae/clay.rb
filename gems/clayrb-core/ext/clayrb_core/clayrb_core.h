/*
 * Internal header shared by the hand-written glue (clayrb_core.c) and the
 * generated converters (generated_bindings.c).
 */
#ifndef CLAYRB_CORE_H
#define CLAYRB_CORE_H

#include <ruby.h>
#include <stdbool.h>
#include <stdint.h>
#include "clay.h"

/* Strings: Ruby -> Clay copies into the current context's per-frame scratch
 * arena, so the bytes stay valid until the next begin_layout. */
Clay_String clayrb_string_from_ruby(VALUE v);
VALUE clayrb_string_to_ruby(Clay_String s);
VALUE clayrb_string_slice_to_ruby(Clay_StringSlice s);

/* void* fields (user_data, image_data, custom_data): any Ruby object, stored
 * in a per-frame registry; the pointer clay sees is a 1-based index. */
void *clayrb_ptr_from_ruby(VALUE v);
VALUE clayrb_ptr_to_ruby(void *p);

/* Precompiled structs: returns the C struct held by a Structs::* object for
 * record index `record` (CLAYRB_REC_*), raising TypeError on mismatch. */
const void *clayrb_precompiled_data(VALUE v, int record);

/* Guards and hooks injected by the generator. */
void clayrb_require_context(void);
void clayrb_require_layout(void);
void clayrb_require_no_layout(void);
void clayrb_after_call(void);
void clayrb_ensure_configured(void);
void clayrb_after_open_element(void);
void clayrb_before_configure(const Clay_ElementDeclaration *declaration);
void clayrb_after_configure(void);
void clayrb_before_close_element(void);
void clayrb_after_close_element(void);
void clayrb_after_scroll_update(void);

/* clay_impl.c: whether an element with this id was declared during the
 * current layout (clay's hash map also holds earlier frames' elements). */
bool clayrb_element_declared_this_frame(uint32_t id);

NORETURN(void clayrb_raise_type(VALUE v, const char *type));
NORETURN(void clayrb_raise_unknown_keys(VALUE hash, const char *type, const char *allowed));
NORETURN(void clayrb_raise_bad_enum(VALUE v, const char *type, const char *valid));

#endif

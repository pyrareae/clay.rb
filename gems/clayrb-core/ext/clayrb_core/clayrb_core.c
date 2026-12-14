/*
 * Hand-written glue for Clayrb::Core.
 *
 * The generated file (generated_bindings.c) covers struct/enum conversion and
 * every clay function that can be bound mechanically. This file owns the parts
 * that need judgement:
 *
 *   - Clayrb::Core::Context: arena memory, clay context lifetime, callbacks
 *   - per-frame scratch memory for strings handed to clay
 *   - a per-frame registry so Ruby objects can ride through clay's void*
 *   - begin/end layout bookkeeping, text elements, hover callbacks
 *   - Clayrb::Core::RenderCommands: a lazy view over clay's output array
 *
 * Ruby exceptions never unwind through clay's stack: callbacks run under
 * rb_protect, and the exception is re-raised once control is back in Ruby.
 */
#include <stdlib.h>
#include <string.h>
#include "clayrb_core.h"
#include "generated_bindings.h"

static VALUE mClayrb, mCore, mRaw;
static VALUE cContext, cRenderCommands;
static VALUE eError, eNoContextError, eLayoutStateError, eLayoutError, eStaleRenderCommands;
static ID id_call, id_errors_ivar, id_render_commands_ivar;
static VALUE sym_type, sym_message, sym_parent_id;

/* ------------------------------------------------------------------------ */
/* Scratch arena: chunked so earlier allocations never move.                */
/* ------------------------------------------------------------------------ */

typedef struct clayrb_chunk {
    struct clayrb_chunk *next;
    size_t cap;
    size_t used;
    char data[];
} clayrb_chunk;

typedef struct {
    clayrb_chunk *head;
    clayrb_chunk *cur;
} clayrb_scratch;

#define CLAYRB_CHUNK_SIZE (64 * 1024)

static clayrb_chunk *chunk_new(size_t cap) {
    clayrb_chunk *c = malloc(sizeof(clayrb_chunk) + cap);
    if (!c) rb_raise(rb_eNoMemError, "clayrb: failed to allocate scratch memory");
    c->next = NULL;
    c->cap = cap;
    c->used = 0;
    return c;
}

static char *scratch_alloc(clayrb_scratch *s, size_t n) {
    if (n == 0) n = 1;
    if (!s->head) s->head = s->cur = chunk_new(n > CLAYRB_CHUNK_SIZE ? n : CLAYRB_CHUNK_SIZE);
    while (s->cur->used + n > s->cur->cap) {
        clayrb_chunk *next = s->cur->next;
        if (next && next->cap >= n) {
            next->used = 0;
            s->cur = next;
        } else {
            clayrb_chunk *fresh = chunk_new(n > CLAYRB_CHUNK_SIZE ? n : CLAYRB_CHUNK_SIZE);
            fresh->next = next;
            s->cur->next = fresh;
            s->cur = fresh;
        }
    }
    char *p = s->cur->data + s->cur->used;
    s->cur->used += n;
    return p;
}

static void scratch_reset(clayrb_scratch *s) {
    if (!s->head) return;
    s->cur = s->head;
    s->head->used = 0;
}

static void scratch_free(clayrb_scratch *s) {
    clayrb_chunk *c = s->head;
    while (c) {
        clayrb_chunk *n = c->next;
        free(c);
        c = n;
    }
    s->head = s->cur = NULL;
}

/* ------------------------------------------------------------------------ */
/* Context                                                                  */
/* ------------------------------------------------------------------------ */

typedef struct {
    Clay_Context *clay;
    void *memory;
    size_t memory_size;
    VALUE self;
    VALUE measure_text;      /* callable(text, config_hash) -> [w, h] */
    VALUE frame_objects;     /* Array: Ruby objects referenced through void* */
    VALUE errors;            /* Array of Hashes (:type, :message[, :parent_id]) since begin_layout */
    VALUE pending_exception; /* raised by a callback, re-raised later */
    VALUE floating_parent_ids; /* parentIds of attach_to: :element_with_id elements this frame */
    /* Two string arenas, alternating per frame. clay keeps pointers to the
     * previous frame's strings (pointer-over ids, hash map entries), so the
     * arena from frame N is only reset at the start of frame N+2. */
    clayrb_scratch scratch[2];
    int scratch_index;
    int scroll_updated;      /* update_scroll_containers called since last begin_layout */
    unsigned long generation; /* bumped by begin_layout */
    int in_layout;
    int depth;               /* user elements currently open */
    int needs_configure;     /* innermost open element not configured yet */
    int raise_errors;
    /* Set while clay runs a configure of an element attached to an element
     * id, or while it runs Clay_EndLayout; read by the error handler. */
    int configuring_floating_parent;
    uint32_t floating_parent_id;
    int in_end_layout;
} clayrb_context;

/* The context clay's global state currently points at. Kept alive via
 * current_context_value (a GC root) while it is current. */
static clayrb_context *clayrb_current = NULL;
static VALUE current_context_value = Qnil;
/* Context used when converting void* back to Ruby (may differ from current
 * while reading an older context's render commands). */
static clayrb_context *clayrb_ptr_ctx = NULL;

static void context_mark(void *p) {
    clayrb_context *ctx = p;
    rb_gc_mark(ctx->measure_text);
    rb_gc_mark(ctx->frame_objects);
    rb_gc_mark(ctx->errors);
    rb_gc_mark(ctx->pending_exception);
    rb_gc_mark(ctx->floating_parent_ids);
}

static void context_free(void *p) {
    clayrb_context *ctx = p;
    if (clayrb_current == ctx) {
        Clay_SetCurrentContext(NULL);
        clayrb_current = NULL;
    }
    if (clayrb_ptr_ctx == ctx) clayrb_ptr_ctx = NULL;
    if (ctx->memory) {
        free(ctx->memory);
        rb_gc_adjust_memory_usage(-(ssize_t)ctx->memory_size);
    }
    scratch_free(&ctx->scratch[0]);
    scratch_free(&ctx->scratch[1]);
    xfree(ctx);
}

static size_t context_memsize(const void *p) {
    const clayrb_context *ctx = p;
    return sizeof(*ctx) + ctx->memory_size;
}

static const rb_data_type_t context_type = {
    "Clayrb::Core::Context",
    { context_mark, context_free, context_memsize },
    0, 0, RUBY_TYPED_FREE_IMMEDIATELY
};

static VALUE context_alloc(VALUE klass) {
    clayrb_context *ctx;
    VALUE obj = TypedData_Make_Struct(klass, clayrb_context, &context_type, ctx);
    ctx->self = obj;
    ctx->measure_text = Qnil;
    ctx->frame_objects = rb_ary_new();
    ctx->errors = rb_ary_new();
    ctx->pending_exception = Qnil;
    ctx->floating_parent_ids = rb_ary_new();
    ctx->raise_errors = 1;
    return obj;
}

static clayrb_context *get_context(VALUE obj) {
    clayrb_context *ctx;
    TypedData_Get_Struct(obj, clayrb_context, &context_type, ctx);
    if (!ctx->clay) rb_raise(eError, "context is not initialized");
    return ctx;
}

static void make_current(clayrb_context *ctx) {
    Clay_SetCurrentContext(ctx->clay);
    clayrb_current = ctx;
    current_context_value = ctx->self;
}

/* --- callbacks from clay ------------------------------------------------- */

static void push_error(clayrb_context *ctx, Clay_ErrorType type, VALUE message, int with_parent, uint32_t parent_id) {
    VALUE h = rb_hash_new_capa(3);
    rb_hash_aset(h, sym_type, clayrb_enum_to_ruby_Clay_ErrorType(type));
    rb_hash_aset(h, sym_message, message);
    if (with_parent) rb_hash_aset(h, sym_parent_id, UINT2NUM(parent_id));
    rb_ary_push(ctx->errors, h);
}

static void clayrb_error_handler(Clay_ErrorData err) {
    clayrb_context *ctx = err.userData;
    if (!ctx) return;
    if (err.errorType == CLAY_ERROR_TYPE_FLOATING_CONTAINER_PARENT_NOT_FOUND) {
        /* end_layout already reported each of these, with the parent id */
        if (ctx->in_end_layout) return;
        if (ctx->configuring_floating_parent) {
            push_error(ctx, err.errorType,
                       rb_sprintf("floating element (clip: attached_parent) attaches to element id %u, which "
                                  "hasn't been declared yet this frame; declare the parent before it so its "
                                  "clip is known", ctx->floating_parent_id),
                       1, ctx->floating_parent_id);
            return;
        }
    }
    push_error(ctx, err.errorType, rb_utf8_str_new(err.errorText.chars, err.errorText.length), 0, 0);
}

typedef struct {
    clayrb_context *ctx;
    Clay_StringSlice text;
    Clay_TextElementConfig *config;
    Clay_Dimensions result;
} measure_args;

static VALUE measure_call(VALUE arg) {
    measure_args *a = (measure_args *)arg;
    VALUE text = rb_utf8_str_new(a->text.chars, a->text.length);
    VALUE config = clayrb_to_ruby_Clay_TextElementConfig(a->config);
    VALUE r = rb_funcall(a->ctx->measure_text, id_call, 2, text, config);
    clayrb_from_ruby_Clay_Dimensions(r, &a->result);
    return Qnil;
}

static Clay_Dimensions clayrb_measure_text(Clay_StringSlice text, Clay_TextElementConfig *config, void *user_data) {
    clayrb_context *ctx = user_data;
    Clay_Dimensions zero = { 0, 0 };
    if (!ctx || NIL_P(ctx->measure_text) || !NIL_P(ctx->pending_exception)) return zero;

    measure_args a = { ctx, text, config, zero };
    clayrb_context *saved = clayrb_ptr_ctx;
    clayrb_ptr_ctx = ctx;
    int state = 0;
    rb_protect(measure_call, (VALUE)&a, &state);
    clayrb_ptr_ctx = saved;
    if (state) {
        ctx->pending_exception = rb_errinfo();
        rb_set_errinfo(Qnil);
        return zero;
    }
    return a.result;
}

typedef struct {
    VALUE callable;
    Clay_ElementId id;
    Clay_PointerData pointer;
} hover_args;

static VALUE hover_call(VALUE arg) {
    hover_args *a = (hover_args *)arg;
    return rb_funcall(a->callable, id_call, 2,
                      clayrb_to_ruby_Clay_ElementId(&a->id),
                      clayrb_to_ruby_Clay_PointerData(&a->pointer));
}

static void clayrb_hover_callback(Clay_ElementId id, Clay_PointerData pointer, intptr_t user_data) {
    clayrb_context *ctx = clayrb_current;
    if (!ctx || !NIL_P(ctx->pending_exception)) return;
    long idx = (long)user_data - 1;
    if (idx < 0 || idx >= RARRAY_LEN(ctx->frame_objects)) return;

    hover_args a = { rb_ary_entry(ctx->frame_objects, idx), id, pointer };
    int state = 0;
    rb_protect(hover_call, (VALUE)&a, &state);
    if (state) {
        ctx->pending_exception = rb_errinfo();
        rb_set_errinfo(Qnil);
    }
}

/* --- Context methods ----------------------------------------------------- */

/* _setup(width, height, max_element_count, max_measure_text_cache_word_count) */
static VALUE context_setup(VALUE self, VALUE width, VALUE height, VALUE max_elements, VALUE max_words) {
    clayrb_context *ctx;
    TypedData_Get_Struct(self, clayrb_context, &context_type, ctx);
    if (ctx->clay) rb_raise(eError, "context already initialized");

    int32_t elements = NIL_P(max_elements) ? 8192 : NUM2INT(max_elements);
    int32_t words = NIL_P(max_words) ? elements * 2 : NUM2INT(max_words);
    if (elements <= 0 || words <= 0) rb_raise(rb_eArgError, "capacities must be positive");
    Clay_Dimensions dims = { (float)NUM2DBL(width), (float)NUM2DBL(height) };

    /* Capacity setters act on clay's *current* context, or on clay's
     * defaults when there is none - so detach, set defaults, size and
     * initialize. Clay_Initialize also makes the new context clay's current
     * one internally, so clay's current context must be put back afterwards
     * on every path. */
    clayrb_context *prev = clayrb_current;
    Clay_SetCurrentContext(NULL);
    Clay_SetMaxElementCount(elements);
    Clay_SetMaxMeasureTextCacheWordCount(words);
    uint32_t size = Clay_MinMemorySize();

    ctx->memory = malloc(size);
    if (!ctx->memory) {
        if (prev) Clay_SetCurrentContext(prev->clay);
        rb_raise(rb_eNoMemError, "clayrb: failed to allocate %u bytes for clay arena", size);
    }
    ctx->memory_size = size;
    rb_gc_adjust_memory_usage((ssize_t)size);

    Clay_Arena arena = Clay_CreateArenaWithCapacityAndMemory(size, ctx->memory);
    Clay_ErrorHandler handler = { clayrb_error_handler, ctx };
    ctx->clay = Clay_Initialize(arena, dims, handler);
    if (!ctx->clay) {
        if (prev) Clay_SetCurrentContext(prev->clay);
        rb_raise(eError, "Clay_Initialize failed");
    }
    /* Per-context setting: needs the new context current in clay. */
    Clay_SetMeasureTextFunction(clayrb_measure_text, ctx);

    /* A new context normally becomes current. But if another context is
     * mid-layout (e.g. a context created inside a layout block), switching
     * would strand that layout, so leave it current and give clay back its
     * context; the new one can be made current once that layout ends. */
    if (prev && prev->in_layout)
        Clay_SetCurrentContext(prev->clay);
    else
        make_current(ctx);
    return self;
}

static VALUE context_make_current(VALUE self) {
    clayrb_context *ctx = get_context(self);
    if (clayrb_current && clayrb_current != ctx && clayrb_current->in_layout)
        rb_raise(eLayoutStateError, "cannot switch contexts while another context is mid-layout");
    make_current(ctx);
    return self;
}

/* Makes self current without the mid-layout guard. Only for Context#layout
 * to get back to its own context (the one that is mid-layout) for cleanup. */
static VALUE context_force_current(VALUE self) {
    make_current(get_context(self));
    return self;
}

static VALUE context_s_current(VALUE klass) {
    return clayrb_current ? clayrb_current->self : Qnil;
}

static VALUE context_current_p(VALUE self) {
    return clayrb_current == get_context(self) ? Qtrue : Qfalse;
}

static VALUE context_set_measure_text(VALUE self, VALUE callable) {
    clayrb_context *ctx = get_context(self);
    if (!NIL_P(callable) && !rb_respond_to(callable, id_call))
        rb_raise(rb_eTypeError, "measure_text must respond to #call(text, config)");
    ctx->measure_text = callable;
    if (clayrb_current == ctx && !ctx->in_layout) Clay_ResetMeasureTextCache();
    return callable;
}

static VALUE context_get_measure_text(VALUE self) {
    return get_context(self)->measure_text;
}

static VALUE context_errors(VALUE self) {
    return rb_ary_dup(get_context(self)->errors);
}

static VALUE context_set_raise_errors(VALUE self, VALUE v) {
    get_context(self)->raise_errors = RTEST(v);
    return v;
}

static VALUE context_get_raise_errors(VALUE self) {
    return get_context(self)->raise_errors ? Qtrue : Qfalse;
}

static VALUE context_in_layout_p(VALUE self) {
    return get_context(self)->in_layout ? Qtrue : Qfalse;
}

static VALUE context_depth(VALUE self) {
    return INT2NUM(get_context(self)->depth);
}

static VALUE context_memory_size(VALUE self) {
    return SIZET2NUM(get_context(self)->memory_size);
}

/* ------------------------------------------------------------------------ */
/* Helpers used by generated code                                           */
/* ------------------------------------------------------------------------ */

void clayrb_require_context(void) {
    if (!clayrb_current || Clay_GetCurrentContext() != clayrb_current->clay)
        rb_raise(eNoContextError, "no current Clayrb::Core::Context (create one with Context.new)");
}

void clayrb_require_layout(void) {
    clayrb_require_context();
    if (!clayrb_current->in_layout)
        rb_raise(eLayoutStateError, "only valid between begin_layout and end_layout");
}

void clayrb_require_no_layout(void) {
    clayrb_require_context();
    if (clayrb_current->in_layout)
        rb_raise(eLayoutStateError, "only valid outside a layout (before begin_layout or after end_layout)");
}

void clayrb_after_call(void) {
    clayrb_context *ctx = clayrb_current;
    if (ctx && !NIL_P(ctx->pending_exception)) {
        VALUE exc = ctx->pending_exception;
        ctx->pending_exception = Qnil;
        rb_exc_raise(exc);
    }
}

/* clay requires every opened element to be configured before anything else
 * happens to it (closing an unconfigured element dereferences NULL). If the
 * caller skipped it - or a conversion error aborted configure - configure it
 * with an empty declaration first. */
void clayrb_ensure_configured(void) {
    clayrb_context *ctx = clayrb_current;
    if (ctx && ctx->needs_configure) {
        Clay_ElementDeclaration empty;
        memset(&empty, 0, sizeof(empty));
        Clay__ConfigureOpenElement(empty);
        ctx->needs_configure = 0;
    }
}

void clayrb_after_open_element(void) {
    clayrb_current->depth++;
    clayrb_current->needs_configure = 1;
}

void clayrb_before_configure(const Clay_ElementDeclaration *declaration) {
    clayrb_context *ctx = clayrb_current;
    if (!ctx->needs_configure)
        rb_raise(eLayoutStateError, "configure_open_element must be called exactly once, right after open_element");
    /* The parent of a floating element attached by id may be declared later
     * in the frame (clay positions it at end of layout); end_layout checks
     * that it was declared at all. */
    if (declaration->floating.attachTo == CLAY_ATTACH_TO_ELEMENT_WITH_ID) {
        uint32_t id = declaration->floating.parentId;
        rb_ary_push(ctx->floating_parent_ids, UINT2NUM(id));
        ctx->configuring_floating_parent = 1;
        ctx->floating_parent_id = id;
    }
}

void clayrb_after_configure(void) {
    clayrb_current->needs_configure = 0;
    clayrb_current->configuring_floating_parent = 0;
}

void clayrb_before_close_element(void) {
    if (clayrb_current->depth <= 0)
        rb_raise(eLayoutStateError, "close_element without a matching open_element");
    clayrb_ensure_configured();
}

void clayrb_after_close_element(void) { clayrb_current->depth--; }

void clayrb_after_scroll_update(void) { clayrb_current->scroll_updated = 1; }

/* ------------------------------------------------------------------------ */
/* Ownership for precompiled structs                                        */
/* ------------------------------------------------------------------------ */
/*
 * While a Clayrb::Core::Structs object converts its Hash, strings and void*
 * values must outlive any single frame, so they're owned by the object
 * instead of the per-frame scratch arena / registry:
 *   - strings are malloc'd and freed with the object
 *   - void* values point at a malloc'd "cell" holding the VALUE (marked by
 *     the object). Cells are tagged with bit 0 so clayrb_ptr_to_ruby can tell
 *     them from per-frame registry indices, which are encoded as even numbers.
 */
typedef struct {
    void **allocs;
    long count, cap;
    VALUE refs; /* Array of Ruby objects held by cells */
} clayrb_owner;

static clayrb_owner *clayrb_alloc_owner = NULL;

static void *owner_alloc(clayrb_owner *o, size_t n) {
    if (o->count == o->cap) {
        o->cap = o->cap ? o->cap * 2 : 4;
        REALLOC_N(o->allocs, void *, o->cap);
    }
    void *p = xmalloc(n ? n : 1);
    o->allocs[o->count++] = p;
    return p;
}

static void owner_free(clayrb_owner *o) {
    for (long i = 0; i < o->count; i++) xfree(o->allocs[i]);
    xfree(o->allocs);
    o->allocs = NULL;
    o->count = o->cap = 0;
}

Clay_String clayrb_string_from_ruby(VALUE v) {
    if (RB_SYMBOL_P(v)) v = rb_sym2str(v);
    StringValue(v);
    long len = RSTRING_LEN(v);
    if (len > INT32_MAX) rb_raise(rb_eArgError, "string too long for clay");
    char *buf;
    if (clayrb_alloc_owner) {
        buf = owner_alloc(clayrb_alloc_owner, (size_t)len);
    } else {
        clayrb_require_context();
        buf = scratch_alloc(&clayrb_current->scratch[clayrb_current->scratch_index], (size_t)len);
    }
    memcpy(buf, RSTRING_PTR(v), (size_t)len);
    Clay_String s = { false, (int32_t)len, buf };
    return s;
}

VALUE clayrb_string_to_ruby(Clay_String s) {
    if (!s.chars) return Qnil;
    return rb_utf8_str_new(s.chars, s.length);
}

VALUE clayrb_string_slice_to_ruby(Clay_StringSlice s) {
    if (!s.chars) return Qnil;
    return rb_utf8_str_new(s.chars, s.length);
}

void *clayrb_ptr_from_ruby(VALUE v) {
    if (NIL_P(v)) return NULL;
    if (clayrb_alloc_owner) {
        VALUE *cell = owner_alloc(clayrb_alloc_owner, sizeof(VALUE));
        *cell = v;
        rb_ary_push(clayrb_alloc_owner->refs, v);
        return (void *)((uintptr_t)cell | 1);
    }
    clayrb_require_context();
    rb_ary_push(clayrb_current->frame_objects, v);
    return (void *)((uintptr_t)RARRAY_LEN(clayrb_current->frame_objects) << 1);
}

VALUE clayrb_ptr_to_ruby(void *p) {
    uintptr_t bits = (uintptr_t)p;
    if (!bits) return Qnil;
    if (bits & 1) return *(VALUE *)(bits & ~(uintptr_t)1); /* precompiled cell */
    clayrb_context *ctx = clayrb_ptr_ctx ? clayrb_ptr_ctx : clayrb_current;
    if (!ctx) return Qnil;
    long idx = (long)(bits >> 1) - 1;
    if (idx < 0 || idx >= RARRAY_LEN(ctx->frame_objects)) return Qnil;
    return rb_ary_entry(ctx->frame_objects, idx);
}

/* ------------------------------------------------------------------------ */
/* Clayrb::Core::Structs::* - convert once, reuse every frame               */
/* ------------------------------------------------------------------------ */

typedef struct {
    int record;     /* index into clayrb_records */
    void *data;     /* the C struct */
    clayrb_owner owner;
} clayrb_precompiled;

static VALUE mStructs, cStruct;
static ID id_record_index;

static void precompiled_mark(void *p) {
    VALUE refs = ((clayrb_precompiled *)p)->owner.refs;
    rb_gc_mark(refs);
    /* Cells hold raw VALUEs, so every referenced object must be pinned
     * (rb_gc_mark pins; the Array alone would let compaction move them). */
    if (RB_TYPE_P(refs, T_ARRAY))
        for (long i = 0; i < RARRAY_LEN(refs); i++) rb_gc_mark(RARRAY_AREF(refs, i));
}

static void precompiled_free(void *p) {
    clayrb_precompiled *pc = p;
    owner_free(&pc->owner);
    xfree(pc->data);
    xfree(pc);
}

static size_t precompiled_memsize(const void *p) {
    const clayrb_precompiled *pc = p;
    return sizeof(*pc) + (pc->data ? clayrb_records[pc->record].size : 0);
}

static const rb_data_type_t precompiled_type = {
    "Clayrb::Core::Struct",
    { precompiled_mark, precompiled_free, precompiled_memsize },
    0, 0, RUBY_TYPED_FREE_IMMEDIATELY
};

static VALUE precompiled_alloc(VALUE klass) {
    clayrb_precompiled *pc;
    VALUE obj = TypedData_Make_Struct(klass, clayrb_precompiled, &precompiled_type, pc);
    pc->record = -1;
    pc->owner.refs = Qnil;
    return obj;
}

/* The object's precompiled state, raising if it was never initialized (e.g.
 * made with .allocate), so nothing reads data == NULL or clayrb_records[-1]. */
static clayrb_precompiled *precompiled_get(VALUE self) {
    clayrb_precompiled *pc;
    TypedData_Get_Struct(self, clayrb_precompiled, &precompiled_type, pc);
    if (!pc->data || pc->record < 0)
        rb_raise(rb_eTypeError, "uninitialized %"PRIsVALUE, rb_obj_class(self));
    return pc;
}

/* Called by generated converters when handed a T_DATA value. Returns the C
 * struct to copy, or raises. Objects that own strings/refs are kept alive for
 * the rest of the frame, since clay and the render commands point into them. */
const void *clayrb_precompiled_data(VALUE v, int record) {
    if (!rb_typeddata_is_kind_of(v, &precompiled_type))
        rb_raise(rb_eTypeError, "%s: expected a Hash or Structs::%s, got %"PRIsVALUE,
                 clayrb_records[record].ruby_name, clayrb_records[record].ruby_name, rb_obj_class(v));
    clayrb_precompiled *pc = RTYPEDDATA_DATA(v);
    if (!pc->data || pc->record < 0)
        rb_raise(rb_eTypeError, "%s: uninitialized %"PRIsVALUE,
                 clayrb_records[record].ruby_name, rb_obj_class(v));
    if (pc->record != record)
        rb_raise(rb_eTypeError, "expected Structs::%s, got Structs::%s",
                 clayrb_records[record].ruby_name, clayrb_records[pc->record].ruby_name);
    if (clayrb_records[record].has_refs) {
        if (clayrb_alloc_owner)
            rb_ary_push(clayrb_alloc_owner->refs, v); /* nested in another precompile */
        else if (clayrb_current)
            rb_ary_push(clayrb_current->frame_objects, v);
    }
    return pc->data;
}

typedef struct {
    clayrb_precompiled *pc;
    VALUE hash;
    clayrb_owner *saved;
} precompile_args;

static VALUE precompile_body(VALUE arg) {
    precompile_args *a = (precompile_args *)arg;
    clayrb_records[a->pc->record].from_ruby(a->hash, a->pc->data);
    return Qnil;
}

static VALUE precompile_ensure(VALUE arg) {
    clayrb_alloc_owner = ((precompile_args *)arg)->saved;
    return Qnil;
}

/* Structs::Foo.new(hash = {}) */
static VALUE precompiled_initialize(int argc, VALUE *argv, VALUE self) {
    VALUE hash;
    rb_scan_args(argc, argv, "01", &hash);
    clayrb_precompiled *pc;
    TypedData_Get_Struct(self, clayrb_precompiled, &precompiled_type, pc);
    if (pc->data) rb_raise(rb_eFrozenError, "already initialized");

    VALUE idx = rb_ivar_get(rb_obj_class(self), id_record_index);
    if (NIL_P(idx)) rb_raise(rb_eTypeError, "Clayrb::Core::Struct is abstract");
    pc->record = NUM2INT(idx);
    pc->data = xcalloc(1, clayrb_records[pc->record].size);
    pc->owner.refs = rb_ary_new();

    if (!NIL_P(hash)) {
        precompile_args a = { pc, hash, clayrb_alloc_owner };
        clayrb_alloc_owner = &pc->owner;
        rb_ensure(precompile_body, (VALUE)&a, precompile_ensure, (VALUE)&a);
    }
    rb_obj_freeze(pc->owner.refs);
    return rb_obj_freeze(self);
}

static VALUE precompiled_to_h(VALUE self) {
    clayrb_precompiled *pc = precompiled_get(self);
    return clayrb_records[pc->record].to_ruby(pc->data);
}

/* Apply a Hash on top of a copy of this struct, returning a new frozen
 * object (fields absent from the Hash keep this struct's values). */
static VALUE precompiled_merge(VALUE self, VALUE hash) {
    clayrb_precompiled *src = precompiled_get(self);
    VALUE obj = precompiled_alloc(rb_obj_class(self));
    clayrb_precompiled *pc = RTYPEDDATA_DATA(obj);
    pc->record = src->record;
    pc->data = xmalloc(clayrb_records[pc->record].size);
    memcpy(pc->data, src->data, clayrb_records[pc->record].size);
    /* keep the source's owned strings/refs alive: hold the source itself */
    pc->owner.refs = rb_ary_new_from_args(1, self);
    precompile_args a = { pc, hash, clayrb_alloc_owner };
    clayrb_alloc_owner = &pc->owner;
    rb_ensure(precompile_body, (VALUE)&a, precompile_ensure, (VALUE)&a);
    rb_obj_freeze(pc->owner.refs);
    return rb_obj_freeze(obj);
}

/* dup/clone: Ruby allocates a fresh (uninitialized) object, then calls this.
 * Copy the C struct and hold the source, which owns any strings/refs the
 * copied struct points into, so neither object frees the other's memory. */
static VALUE precompiled_initialize_copy(VALUE self, VALUE orig) {
    if (self == orig) return self;
    rb_check_frozen(self);
    clayrb_precompiled *pc;
    TypedData_Get_Struct(self, clayrb_precompiled, &precompiled_type, pc);
    if (pc->data) rb_raise(rb_eFrozenError, "already initialized");
    if (rb_obj_class(self) != rb_obj_class(orig))
        rb_raise(rb_eTypeError, "initialize_copy should take same class object");
    clayrb_precompiled *src = precompiled_get(orig);
    size_t size = clayrb_records[src->record].size;
    pc->data = xmalloc(size);
    memcpy(pc->data, src->data, size);
    pc->record = src->record;
    pc->owner.refs = rb_obj_freeze(rb_ary_new_from_args(1, orig));
    return rb_obj_freeze(self);
}

void clayrb_raise_type(VALUE v, const char *type) {
    rb_raise(rb_eTypeError, "%s: expected a Hash, got %"PRIsVALUE, type, rb_obj_class(v));
}

void clayrb_raise_unknown_keys(VALUE hash, const char *type, const char *allowed) {
    VALUE allowed_list = rb_str_split(rb_str_new_cstr(allowed), ",");
    VALUE keys = rb_funcall(hash, rb_intern("keys"), 0);
    VALUE unknown = rb_ary_new();
    for (long i = 0; i < RARRAY_LEN(keys); i++) {
        VALUE k = rb_ary_entry(keys, i);
        VALUE ks = RB_SYMBOL_P(k) ? rb_sym2str(k) : Qnil;
        if (NIL_P(ks) || !RTEST(rb_ary_includes(allowed_list, ks))) rb_ary_push(unknown, k);
    }
    rb_raise(rb_eArgError, "%s: unknown key(s) %"PRIsVALUE" (valid: %s)", type,
             rb_inspect(unknown), allowed);
}

void clayrb_raise_bad_enum(VALUE v, const char *type, const char *valid) {
    rb_raise(rb_eArgError, "%s: invalid value %"PRIsVALUE" (valid: %s)", type, rb_inspect(v), valid);
}

/* ------------------------------------------------------------------------ */
/* RenderCommands                                                           */
/* ------------------------------------------------------------------------ */

typedef struct {
    VALUE context;
    Clay_RenderCommandArray array;
    unsigned long generation;
} clayrb_render_commands;

static void render_commands_mark(void *p) {
    rb_gc_mark(((clayrb_render_commands *)p)->context);
}

static const rb_data_type_t render_commands_type = {
    "Clayrb::Core::RenderCommands",
    { render_commands_mark, RUBY_TYPED_DEFAULT_FREE, NULL },
    0, 0, RUBY_TYPED_FREE_IMMEDIATELY
};

static clayrb_render_commands *get_commands(VALUE self, clayrb_context **ctx_out) {
    clayrb_render_commands *rc;
    TypedData_Get_Struct(self, clayrb_render_commands, &render_commands_type, rc);
    clayrb_context *ctx = get_context(rc->context);
    if (ctx->generation != rc->generation || ctx->in_layout)
        rb_raise(eStaleRenderCommands,
                 "render commands are only valid until the next begin_layout on their context");
    *ctx_out = ctx;
    return rc;
}

static VALUE command_to_ruby(clayrb_context *ctx, Clay_RenderCommand *cmd) {
    clayrb_context *saved = clayrb_ptr_ctx;
    clayrb_ptr_ctx = ctx;
    VALUE h = clayrb_to_ruby_Clay_RenderCommand(cmd);
    clayrb_ptr_ctx = saved;
    return h;
}

static VALUE render_commands_size(VALUE self) {
    clayrb_context *ctx;
    return INT2NUM(get_commands(self, &ctx)->array.length);
}

static VALUE render_commands_aref(VALUE self, VALUE index) {
    clayrb_context *ctx;
    clayrb_render_commands *rc = get_commands(self, &ctx);
    long i = NUM2LONG(index);
    if (i < 0) i += rc->array.length;
    if (i < 0 || i >= rc->array.length) return Qnil;
    return command_to_ruby(ctx, &rc->array.internalArray[i]);
}

static VALUE render_commands_enum_size(VALUE self, VALUE args, VALUE eobj) {
    return render_commands_size(self);
}

static VALUE render_commands_each(VALUE self) {
    RETURN_SIZED_ENUMERATOR(self, 0, 0, render_commands_enum_size);
    clayrb_context *ctx;
    clayrb_render_commands *rc = get_commands(self, &ctx);
    for (int32_t i = 0; i < rc->array.length; i++) {
        /* Re-validate each iteration: the block may have started a new frame. */
        rc = get_commands(self, &ctx);
        rb_yield(command_to_ruby(ctx, &rc->array.internalArray[i]));
    }
    return self;
}

static VALUE render_commands_valid_p(VALUE self) {
    clayrb_render_commands *rc;
    TypedData_Get_Struct(self, clayrb_render_commands, &render_commands_type, rc);
    clayrb_context *ctx = get_context(rc->context);
    return (ctx->generation == rc->generation && !ctx->in_layout) ? Qtrue : Qfalse;
}

static VALUE render_commands_context(VALUE self) {
    clayrb_render_commands *rc;
    TypedData_Get_Struct(self, clayrb_render_commands, &render_commands_type, rc);
    return rc->context;
}

/* ------------------------------------------------------------------------ */
/* Raw: hand-bound functions                                                */
/* ------------------------------------------------------------------------ */

static VALUE raw_begin_layout(VALUE self) {
    clayrb_require_context();
    clayrb_context *ctx = clayrb_current;
    if (ctx->in_layout) rb_raise(eLayoutStateError, "begin_layout called twice without end_layout");
    /* clay only frees entries of clip/scroll elements that disappeared inside
     * Clay_UpdateScrollContainers. If the app didn't call it this frame (no
     * scroll input, e.g. terminal apps), do it with no input so stale entries
     * don't pile up. */
    if (ctx->generation > 0 && !ctx->scroll_updated) {
        Clay_Vector2 none = { 0, 0 };
        Clay_UpdateScrollContainers(false, none, 0);
    }
    ctx->scroll_updated = 0;
    ctx->generation++;
    ctx->scratch_index ^= 1;
    scratch_reset(&ctx->scratch[ctx->scratch_index]);
    rb_ary_clear(ctx->frame_objects);
    rb_ary_clear(ctx->errors);
    rb_ary_clear(ctx->floating_parent_ids);
    ctx->configuring_floating_parent = 0;
    ctx->in_end_layout = 0;
    ctx->pending_exception = Qnil;
    ctx->depth = 0;
    ctx->needs_configure = 0;
    Clay_BeginLayout();
    ctx->in_layout = 1;
    return Qnil;
}

static VALUE raw_end_layout(VALUE self) {
    clayrb_require_layout();
    clayrb_context *ctx = clayrb_current;

    int unclosed = ctx->depth;
    while (ctx->depth > 0) {
        clayrb_ensure_configured();
        Clay__CloseElement();
        ctx->depth--;
    }
    /* Every element of the frame is declared now: report floating elements
     * whose parent never was, in declaration order and with the id (clay's
     * own report of these, from Clay_EndLayout, is dropped). */
    long nfloat = RARRAY_LEN(ctx->floating_parent_ids);
    for (long i = 0; i < nfloat; i++) {
        uint32_t id = NUM2UINT(rb_ary_entry(ctx->floating_parent_ids, i));
        if (!clayrb_element_declared_this_frame(id))
            push_error(ctx, CLAY_ERROR_TYPE_FLOATING_CONTAINER_PARENT_NOT_FOUND,
                       rb_sprintf("floating element attaches to element id %u, which wasn't declared this frame", id),
                       1, id);
    }
    ctx->in_end_layout = 1;
    Clay_RenderCommandArray array = Clay_EndLayout();
    ctx->in_end_layout = 0;
    ctx->in_layout = 0;

    clayrb_render_commands *rc;
    VALUE commands = TypedData_Make_Struct(cRenderCommands, clayrb_render_commands, &render_commands_type, rc);
    rc->context = ctx->self;
    rc->array = array;
    rc->generation = ctx->generation;

    clayrb_after_call();
    if (unclosed)
        rb_raise(eLayoutStateError, "%d element(s) were still open at end_layout (they were closed automatically)", unclosed);
    if (ctx->raise_errors && RARRAY_LEN(ctx->errors) > 0) {
        VALUE first = rb_ary_entry(ctx->errors, 0);
        VALUE msg = rb_sprintf("clay reported %ld error(s): %"PRIsVALUE" %"PRIsVALUE,
                               RARRAY_LEN(ctx->errors), rb_hash_aref(first, sym_type), rb_hash_aref(first, sym_message));
        VALUE exc = rb_exc_new_str(eLayoutError, msg);
        rb_ivar_set(exc, id_errors_ivar, rb_ary_dup(ctx->errors));
        rb_ivar_set(exc, id_render_commands_ivar, commands);
        rb_exc_raise(exc);
    }
    return commands;
}

/* configure_open_element_with(base, overrides)
 * base: Hash or Structs::ElementDeclaration; overrides: Hash applied on top
 * (keys present in overrides win, nested structs are merged field by field). */
static VALUE raw_configure_open_element_with(VALUE self, VALUE base, VALUE overrides) {
    clayrb_require_layout();
    Clay_ElementDeclaration d;
    memset(&d, 0, sizeof(d));
    if (!NIL_P(base)) clayrb_from_ruby_Clay_ElementDeclaration(base, &d);
    if (!NIL_P(overrides)) clayrb_from_ruby_Clay_ElementDeclaration(overrides, &d);
    clayrb_before_configure(&d);
    Clay__ConfigureOpenElement(d);
    clayrb_after_configure();
    clayrb_after_call();
    return Qnil;
}

/* open_text_element(text, config = nil, overrides = nil) */
static VALUE raw_open_text_element(int argc, VALUE *argv, VALUE self) {
    VALUE text, config, overrides;
    rb_scan_args(argc, argv, "12", &text, &config, &overrides);
    clayrb_require_layout();
    Clay_TextElementConfig c;
    memset(&c, 0, sizeof(c));
    if (!NIL_P(config)) clayrb_from_ruby_Clay_TextElementConfig(config, &c);
    if (!NIL_P(overrides)) clayrb_from_ruby_Clay_TextElementConfig(overrides, &c);
    Clay_String s = clayrb_string_from_ruby(text);
    clayrb_ensure_configured();
    Clay__OpenTextElement(s, Clay__StoreTextElementConfig(c));
    clayrb_after_call();
    return Qnil;
}

/* on_hover(callable = nil, &block): callable.call(element_id, pointer_data)
 * runs during the *next* set_pointer_state while this element is hovered. */
static VALUE raw_on_hover(int argc, VALUE *argv, VALUE self) {
    VALUE callable, block;
    rb_scan_args(argc, argv, "01&", &callable, &block);
    if (NIL_P(callable)) callable = block;
    if (NIL_P(callable) || !rb_respond_to(callable, id_call))
        rb_raise(rb_eArgError, "on_hover needs a block or a callable");
    clayrb_require_layout();
    if (clayrb_current->needs_configure)
        rb_raise(eLayoutStateError, "on_hover must be called after configure_open_element (clay needs the element id)");
    rb_ary_push(clayrb_current->frame_objects, callable);
    Clay_OnHover(clayrb_hover_callback, (intptr_t)RARRAY_LEN(clayrb_current->frame_objects));
    return Qnil;
}

/* set_scroll_position(element_id, position) -> true/false
 * Writes a scroll container's position (clay hands out a pointer to it).
 * Outside a layout only: mid-layout, entries for containers not yet
 * re-declared this frame point at slots of the half-built layoutElements
 * array, so the lookup can spuriously fail or read another element's config. */
static VALUE raw_set_scroll_position(VALUE self, VALUE id, VALUE position) {
    clayrb_require_no_layout();
    Clay_ElementId eid;
    memset(&eid, 0, sizeof(eid));
    clayrb_from_ruby_Clay_ElementId(id, &eid);
    Clay_Vector2 pos = { 0, 0 };
    clayrb_from_ruby_Clay_Vector2(position, &pos);
    Clay_ScrollContainerData data = Clay_GetScrollContainerData(eid);
    if (!data.found || !data.scrollPosition) return Qfalse;
    *data.scrollPosition = pos;
    return Qtrue;
}

static VALUE raw_get_pointer_over_ids(VALUE self) {
    clayrb_require_context();
    Clay_ElementIdArray ids = Clay_GetPointerOverIds();
    VALUE out = rb_ary_new_capa(ids.length);
    for (int32_t i = 0; i < ids.length; i++) rb_ary_push(out, clayrb_to_ruby_Clay_ElementId(&ids.internalArray[i]));
    return out;
}

/* ------------------------------------------------------------------------ */

RUBY_FUNC_EXPORTED void Init_clayrb_core(void) {
    id_call = rb_intern("call");
    id_errors_ivar = rb_intern("@errors");
    id_render_commands_ivar = rb_intern("@render_commands");
    sym_type = ID2SYM(rb_intern("type"));
    sym_message = ID2SYM(rb_intern("message"));
    sym_parent_id = ID2SYM(rb_intern("parent_id"));
    rb_gc_register_address(&current_context_value);

    mClayrb = rb_define_module("Clayrb");
    mCore = rb_define_module_under(mClayrb, "Core");
    mRaw = rb_define_module_under(mCore, "Raw");

    eError = rb_define_class_under(mCore, "Error", rb_eStandardError);
    eNoContextError = rb_define_class_under(mCore, "NoContextError", eError);
    eLayoutStateError = rb_define_class_under(mCore, "LayoutStateError", eError);
    eLayoutError = rb_define_class_under(mCore, "LayoutError", eError);
    eStaleRenderCommands = rb_define_class_under(mCore, "StaleRenderCommandsError", eError);

    rb_define_const(mCore, "CLAY_VERSION", rb_str_freeze(rb_str_new_cstr(CLAYRB_CLAY_VERSION)));

    cContext = rb_define_class_under(mCore, "Context", rb_cObject);
    rb_define_alloc_func(cContext, context_alloc);
    rb_define_private_method(cContext, "_setup", context_setup, 4);
    rb_define_singleton_method(cContext, "current", context_s_current, 0);
    rb_define_method(cContext, "make_current", context_make_current, 0);
    rb_define_private_method(cContext, "_force_current", context_force_current, 0);
    rb_define_method(cContext, "current?", context_current_p, 0);
    rb_define_method(cContext, "measure_text=", context_set_measure_text, 1);
    rb_define_method(cContext, "measure_text_callable", context_get_measure_text, 0);
    rb_define_method(cContext, "errors", context_errors, 0);
    rb_define_method(cContext, "raise_errors=", context_set_raise_errors, 1);
    rb_define_method(cContext, "raise_errors?", context_get_raise_errors, 0);
    rb_define_method(cContext, "in_layout?", context_in_layout_p, 0);
    rb_define_method(cContext, "depth", context_depth, 0);
    rb_define_method(cContext, "memory_size", context_memory_size, 0);

    cRenderCommands = rb_define_class_under(mCore, "RenderCommands", rb_cObject);
    rb_undef_alloc_func(cRenderCommands);
    rb_include_module(cRenderCommands, rb_mEnumerable);
    rb_define_method(cRenderCommands, "size", render_commands_size, 0);
    rb_define_method(cRenderCommands, "length", render_commands_size, 0);
    rb_define_method(cRenderCommands, "[]", render_commands_aref, 1);
    rb_define_method(cRenderCommands, "each", render_commands_each, 0);
    rb_define_method(cRenderCommands, "valid?", render_commands_valid_p, 0);
    rb_define_method(cRenderCommands, "context", render_commands_context, 0);

    rb_define_module_function(mRaw, "begin_layout", raw_begin_layout, 0);
    rb_define_module_function(mRaw, "end_layout", raw_end_layout, 0);
    rb_define_module_function(mRaw, "open_text_element", raw_open_text_element, -1);
    rb_define_module_function(mRaw, "configure_open_element_with", raw_configure_open_element_with, 2);
    rb_define_module_function(mRaw, "on_hover", raw_on_hover, -1);
    rb_define_module_function(mRaw, "get_pointer_over_ids", raw_get_pointer_over_ids, 0);
    rb_define_module_function(mRaw, "set_scroll_position", raw_set_scroll_position, 2);

    clayrb_generated_init(mCore, mRaw);

    id_record_index = rb_intern("@record_index");
    mStructs = rb_define_module_under(mCore, "Structs");
    cStruct = rb_define_class_under(mCore, "Struct", rb_cObject);
    rb_define_alloc_func(cStruct, precompiled_alloc);
    rb_define_method(cStruct, "initialize", precompiled_initialize, -1);
    rb_define_method(cStruct, "to_h", precompiled_to_h, 0);
    rb_define_method(cStruct, "merge", precompiled_merge, 1);
    rb_define_method(cStruct, "initialize_copy", precompiled_initialize_copy, 1);
    for (int i = 0; i < clayrb_record_count; i++) {
        VALUE klass = rb_define_class_under(mStructs, clayrb_records[i].ruby_name, cStruct);
        rb_ivar_set(klass, id_record_index, INT2NUM(i));
    }
}

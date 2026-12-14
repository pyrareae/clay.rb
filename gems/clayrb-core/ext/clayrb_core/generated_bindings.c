/*
 * GENERATED FILE - DO NOT EDIT.
 * Produced by gems/clayrb-core/tools/generate.rb from vendor/clay.h (0.14).
 * Change tools/overrides.rb or the generator and re-run `rake generate`.
 */
#include <limits.h>
#include <string.h>
#include "clayrb_core.h"
#include "generated_bindings.h"

static VALUE clayrb_sym_a;
static VALUE clayrb_sym_arena_capacity_exceeded;
static VALUE clayrb_sym_aspect_ratio;
static VALUE clayrb_sym_attach_points;
static VALUE clayrb_sym_attach_to;
static VALUE clayrb_sym_attached_parent;
static VALUE clayrb_sym_b;
static VALUE clayrb_sym_background_color;
static VALUE clayrb_sym_base_id;
static VALUE clayrb_sym_between_children;
static VALUE clayrb_sym_border;
static VALUE clayrb_sym_bottom;
static VALUE clayrb_sym_bottom_left;
static VALUE clayrb_sym_bottom_right;
static VALUE clayrb_sym_bounding_box;
static VALUE clayrb_sym_capture;
static VALUE clayrb_sym_center;
static VALUE clayrb_sym_center_bottom;
static VALUE clayrb_sym_center_center;
static VALUE clayrb_sym_center_top;
static VALUE clayrb_sym_child_alignment;
static VALUE clayrb_sym_child_gap;
static VALUE clayrb_sym_child_offset;
static VALUE clayrb_sym_clip;
static VALUE clayrb_sym_clip_to;
static VALUE clayrb_sym_color;
static VALUE clayrb_sym_command_type;
static VALUE clayrb_sym_config;
static VALUE clayrb_sym_content_dimensions;
static VALUE clayrb_sym_corner_radius;
static VALUE clayrb_sym_custom;
static VALUE clayrb_sym_custom_data;
static VALUE clayrb_sym_duplicate_id;
static VALUE clayrb_sym_element;
static VALUE clayrb_sym_element_with_id;
static VALUE clayrb_sym_elements_capacity_exceeded;
static VALUE clayrb_sym_error_text;
static VALUE clayrb_sym_error_type;
static VALUE clayrb_sym_expand;
static VALUE clayrb_sym_fit;
static VALUE clayrb_sym_fixed;
static VALUE clayrb_sym_floating;
static VALUE clayrb_sym_floating_container_parent_not_found;
static VALUE clayrb_sym_font_id;
static VALUE clayrb_sym_font_size;
static VALUE clayrb_sym_found;
static VALUE clayrb_sym_g;
static VALUE clayrb_sym_grow;
static VALUE clayrb_sym_height;
static VALUE clayrb_sym_horizontal;
static VALUE clayrb_sym_id;
static VALUE clayrb_sym_image;
static VALUE clayrb_sym_image_data;
static VALUE clayrb_sym_internal_error;
static VALUE clayrb_sym_layout;
static VALUE clayrb_sym_layout_direction;
static VALUE clayrb_sym_left;
static VALUE clayrb_sym_left_bottom;
static VALUE clayrb_sym_left_center;
static VALUE clayrb_sym_left_to_right;
static VALUE clayrb_sym_left_top;
static VALUE clayrb_sym_letter_spacing;
static VALUE clayrb_sym_line_height;
static VALUE clayrb_sym_max;
static VALUE clayrb_sym_min;
static VALUE clayrb_sym_min_max;
static VALUE clayrb_sym_newlines;
static VALUE clayrb_sym_none;
static VALUE clayrb_sym_offset;
static VALUE clayrb_sym_padding;
static VALUE clayrb_sym_parent;
static VALUE clayrb_sym_parent_id;
static VALUE clayrb_sym_passthrough;
static VALUE clayrb_sym_percent;
static VALUE clayrb_sym_percentage_over_1;
static VALUE clayrb_sym_pointer_capture_mode;
static VALUE clayrb_sym_position;
static VALUE clayrb_sym_pressed;
static VALUE clayrb_sym_pressed_this_frame;
static VALUE clayrb_sym_r;
static VALUE clayrb_sym_rectangle;
static VALUE clayrb_sym_released;
static VALUE clayrb_sym_released_this_frame;
static VALUE clayrb_sym_render_data;
static VALUE clayrb_sym_right;
static VALUE clayrb_sym_right_bottom;
static VALUE clayrb_sym_right_center;
static VALUE clayrb_sym_right_top;
static VALUE clayrb_sym_root;
static VALUE clayrb_sym_scissor_end;
static VALUE clayrb_sym_scissor_start;
static VALUE clayrb_sym_scroll_container_dimensions;
static VALUE clayrb_sym_scroll_position;
static VALUE clayrb_sym_size;
static VALUE clayrb_sym_sizing;
static VALUE clayrb_sym_state;
static VALUE clayrb_sym_string_contents;
static VALUE clayrb_sym_string_id;
static VALUE clayrb_sym_text;
static VALUE clayrb_sym_text_alignment;
static VALUE clayrb_sym_text_color;
static VALUE clayrb_sym_text_measurement_capacity_exceeded;
static VALUE clayrb_sym_text_measurement_function_not_provided;
static VALUE clayrb_sym_top;
static VALUE clayrb_sym_top_left;
static VALUE clayrb_sym_top_right;
static VALUE clayrb_sym_top_to_bottom;
static VALUE clayrb_sym_type;
static VALUE clayrb_sym_user_data;
static VALUE clayrb_sym_vertical;
static VALUE clayrb_sym_width;
static VALUE clayrb_sym_words;
static VALUE clayrb_sym_wrap_mode;
static VALUE clayrb_sym_x;
static VALUE clayrb_sym_y;
static VALUE clayrb_sym_z_index;

static long long clayrb_num_to_ll(VALUE v, long long lo, long long hi, const char *what) {
    long long n = NUM2LL(v);
    if (n < lo || n > hi) rb_raise(rb_eRangeError, "%s: %lld out of range (%lld..%lld)", what, n, lo, hi);
    return n;
}

static unsigned long long clayrb_num_to_ull(VALUE v, unsigned long long hi, const char *what) {
    if (FIXNUM_P(v) ? FIX2LONG(v) < 0 : (RB_TYPE_P(v, T_BIGNUM) && !rb_big_sign(v))) rb_raise(rb_eRangeError, "%s: must not be negative", what);
    if (RB_FLOAT_TYPE_P(v) && RFLOAT_VALUE(v) < 0) rb_raise(rb_eRangeError, "%s: must not be negative", what);
    unsigned long long n = NUM2ULL(v);
    if (n > hi) rb_raise(rb_eRangeError, "%s: %llu out of range (0..%llu)", what, n, hi);
    return n;
}

static VALUE clayrb_union_member(VALUE key, VALUE value) {
    VALUE h = rb_hash_new_capa(1);
    rb_hash_aset(h, key, value);
    return h;
}

int clayrb_enum_from_ruby_Clay_LayoutDirection(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_LEFT_TO_RIGHT:
            case CLAY_TOP_TO_BOTTOM:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_left_to_right) return CLAY_LEFT_TO_RIGHT;
        if (v == clayrb_sym_top_to_bottom) return CLAY_TOP_TO_BOTTOM;
    }
    clayrb_raise_bad_enum(v, "LayoutDirection", "left_to_right, top_to_bottom");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_LayoutDirection(int v) {
    switch (v) {
        case CLAY_LEFT_TO_RIGHT: return clayrb_sym_left_to_right;
        case CLAY_TOP_TO_BOTTOM: return clayrb_sym_top_to_bottom;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay_LayoutAlignmentX(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_ALIGN_X_LEFT:
            case CLAY_ALIGN_X_RIGHT:
            case CLAY_ALIGN_X_CENTER:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_left) return CLAY_ALIGN_X_LEFT;
        if (v == clayrb_sym_right) return CLAY_ALIGN_X_RIGHT;
        if (v == clayrb_sym_center) return CLAY_ALIGN_X_CENTER;
    }
    clayrb_raise_bad_enum(v, "LayoutAlignmentX", "left, right, center");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_LayoutAlignmentX(int v) {
    switch (v) {
        case CLAY_ALIGN_X_LEFT: return clayrb_sym_left;
        case CLAY_ALIGN_X_RIGHT: return clayrb_sym_right;
        case CLAY_ALIGN_X_CENTER: return clayrb_sym_center;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay_LayoutAlignmentY(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_ALIGN_Y_TOP:
            case CLAY_ALIGN_Y_BOTTOM:
            case CLAY_ALIGN_Y_CENTER:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_top) return CLAY_ALIGN_Y_TOP;
        if (v == clayrb_sym_bottom) return CLAY_ALIGN_Y_BOTTOM;
        if (v == clayrb_sym_center) return CLAY_ALIGN_Y_CENTER;
    }
    clayrb_raise_bad_enum(v, "LayoutAlignmentY", "top, bottom, center");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_LayoutAlignmentY(int v) {
    switch (v) {
        case CLAY_ALIGN_Y_TOP: return clayrb_sym_top;
        case CLAY_ALIGN_Y_BOTTOM: return clayrb_sym_bottom;
        case CLAY_ALIGN_Y_CENTER: return clayrb_sym_center;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay__SizingType(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY__SIZING_TYPE_FIT:
            case CLAY__SIZING_TYPE_GROW:
            case CLAY__SIZING_TYPE_PERCENT:
            case CLAY__SIZING_TYPE_FIXED:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_fit) return CLAY__SIZING_TYPE_FIT;
        if (v == clayrb_sym_grow) return CLAY__SIZING_TYPE_GROW;
        if (v == clayrb_sym_percent) return CLAY__SIZING_TYPE_PERCENT;
        if (v == clayrb_sym_fixed) return CLAY__SIZING_TYPE_FIXED;
    }
    clayrb_raise_bad_enum(v, "SizingType", "fit, grow, percent, fixed");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay__SizingType(int v) {
    switch (v) {
        case CLAY__SIZING_TYPE_FIT: return clayrb_sym_fit;
        case CLAY__SIZING_TYPE_GROW: return clayrb_sym_grow;
        case CLAY__SIZING_TYPE_PERCENT: return clayrb_sym_percent;
        case CLAY__SIZING_TYPE_FIXED: return clayrb_sym_fixed;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay_TextElementConfigWrapMode(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_TEXT_WRAP_WORDS:
            case CLAY_TEXT_WRAP_NEWLINES:
            case CLAY_TEXT_WRAP_NONE:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_words) return CLAY_TEXT_WRAP_WORDS;
        if (v == clayrb_sym_newlines) return CLAY_TEXT_WRAP_NEWLINES;
        if (v == clayrb_sym_none) return CLAY_TEXT_WRAP_NONE;
    }
    clayrb_raise_bad_enum(v, "TextElementConfigWrapMode", "words, newlines, none");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_TextElementConfigWrapMode(int v) {
    switch (v) {
        case CLAY_TEXT_WRAP_WORDS: return clayrb_sym_words;
        case CLAY_TEXT_WRAP_NEWLINES: return clayrb_sym_newlines;
        case CLAY_TEXT_WRAP_NONE: return clayrb_sym_none;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay_TextAlignment(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_TEXT_ALIGN_LEFT:
            case CLAY_TEXT_ALIGN_CENTER:
            case CLAY_TEXT_ALIGN_RIGHT:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_left) return CLAY_TEXT_ALIGN_LEFT;
        if (v == clayrb_sym_center) return CLAY_TEXT_ALIGN_CENTER;
        if (v == clayrb_sym_right) return CLAY_TEXT_ALIGN_RIGHT;
    }
    clayrb_raise_bad_enum(v, "TextAlignment", "left, center, right");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_TextAlignment(int v) {
    switch (v) {
        case CLAY_TEXT_ALIGN_LEFT: return clayrb_sym_left;
        case CLAY_TEXT_ALIGN_CENTER: return clayrb_sym_center;
        case CLAY_TEXT_ALIGN_RIGHT: return clayrb_sym_right;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay_FloatingAttachPointType(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_ATTACH_POINT_LEFT_TOP:
            case CLAY_ATTACH_POINT_LEFT_CENTER:
            case CLAY_ATTACH_POINT_LEFT_BOTTOM:
            case CLAY_ATTACH_POINT_CENTER_TOP:
            case CLAY_ATTACH_POINT_CENTER_CENTER:
            case CLAY_ATTACH_POINT_CENTER_BOTTOM:
            case CLAY_ATTACH_POINT_RIGHT_TOP:
            case CLAY_ATTACH_POINT_RIGHT_CENTER:
            case CLAY_ATTACH_POINT_RIGHT_BOTTOM:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_left_top) return CLAY_ATTACH_POINT_LEFT_TOP;
        if (v == clayrb_sym_left_center) return CLAY_ATTACH_POINT_LEFT_CENTER;
        if (v == clayrb_sym_left_bottom) return CLAY_ATTACH_POINT_LEFT_BOTTOM;
        if (v == clayrb_sym_center_top) return CLAY_ATTACH_POINT_CENTER_TOP;
        if (v == clayrb_sym_center_center) return CLAY_ATTACH_POINT_CENTER_CENTER;
        if (v == clayrb_sym_center_bottom) return CLAY_ATTACH_POINT_CENTER_BOTTOM;
        if (v == clayrb_sym_right_top) return CLAY_ATTACH_POINT_RIGHT_TOP;
        if (v == clayrb_sym_right_center) return CLAY_ATTACH_POINT_RIGHT_CENTER;
        if (v == clayrb_sym_right_bottom) return CLAY_ATTACH_POINT_RIGHT_BOTTOM;
    }
    clayrb_raise_bad_enum(v, "FloatingAttachPointType", "left_top, left_center, left_bottom, center_top, center_center, center_bottom, right_top, right_center, right_bottom");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_FloatingAttachPointType(int v) {
    switch (v) {
        case CLAY_ATTACH_POINT_LEFT_TOP: return clayrb_sym_left_top;
        case CLAY_ATTACH_POINT_LEFT_CENTER: return clayrb_sym_left_center;
        case CLAY_ATTACH_POINT_LEFT_BOTTOM: return clayrb_sym_left_bottom;
        case CLAY_ATTACH_POINT_CENTER_TOP: return clayrb_sym_center_top;
        case CLAY_ATTACH_POINT_CENTER_CENTER: return clayrb_sym_center_center;
        case CLAY_ATTACH_POINT_CENTER_BOTTOM: return clayrb_sym_center_bottom;
        case CLAY_ATTACH_POINT_RIGHT_TOP: return clayrb_sym_right_top;
        case CLAY_ATTACH_POINT_RIGHT_CENTER: return clayrb_sym_right_center;
        case CLAY_ATTACH_POINT_RIGHT_BOTTOM: return clayrb_sym_right_bottom;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay_PointerCaptureMode(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_POINTER_CAPTURE_MODE_CAPTURE:
            case CLAY_POINTER_CAPTURE_MODE_PASSTHROUGH:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_capture) return CLAY_POINTER_CAPTURE_MODE_CAPTURE;
        if (v == clayrb_sym_passthrough) return CLAY_POINTER_CAPTURE_MODE_PASSTHROUGH;
    }
    clayrb_raise_bad_enum(v, "PointerCaptureMode", "capture, passthrough");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_PointerCaptureMode(int v) {
    switch (v) {
        case CLAY_POINTER_CAPTURE_MODE_CAPTURE: return clayrb_sym_capture;
        case CLAY_POINTER_CAPTURE_MODE_PASSTHROUGH: return clayrb_sym_passthrough;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay_FloatingAttachToElement(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_ATTACH_TO_NONE:
            case CLAY_ATTACH_TO_PARENT:
            case CLAY_ATTACH_TO_ELEMENT_WITH_ID:
            case CLAY_ATTACH_TO_ROOT:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_none) return CLAY_ATTACH_TO_NONE;
        if (v == clayrb_sym_parent) return CLAY_ATTACH_TO_PARENT;
        if (v == clayrb_sym_element_with_id) return CLAY_ATTACH_TO_ELEMENT_WITH_ID;
        if (v == clayrb_sym_root) return CLAY_ATTACH_TO_ROOT;
    }
    clayrb_raise_bad_enum(v, "FloatingAttachToElement", "none, parent, element_with_id, root");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_FloatingAttachToElement(int v) {
    switch (v) {
        case CLAY_ATTACH_TO_NONE: return clayrb_sym_none;
        case CLAY_ATTACH_TO_PARENT: return clayrb_sym_parent;
        case CLAY_ATTACH_TO_ELEMENT_WITH_ID: return clayrb_sym_element_with_id;
        case CLAY_ATTACH_TO_ROOT: return clayrb_sym_root;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay_FloatingClipToElement(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_CLIP_TO_NONE:
            case CLAY_CLIP_TO_ATTACHED_PARENT:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_none) return CLAY_CLIP_TO_NONE;
        if (v == clayrb_sym_attached_parent) return CLAY_CLIP_TO_ATTACHED_PARENT;
    }
    clayrb_raise_bad_enum(v, "FloatingClipToElement", "none, attached_parent");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_FloatingClipToElement(int v) {
    switch (v) {
        case CLAY_CLIP_TO_NONE: return clayrb_sym_none;
        case CLAY_CLIP_TO_ATTACHED_PARENT: return clayrb_sym_attached_parent;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay_RenderCommandType(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_RENDER_COMMAND_TYPE_NONE:
            case CLAY_RENDER_COMMAND_TYPE_RECTANGLE:
            case CLAY_RENDER_COMMAND_TYPE_BORDER:
            case CLAY_RENDER_COMMAND_TYPE_TEXT:
            case CLAY_RENDER_COMMAND_TYPE_IMAGE:
            case CLAY_RENDER_COMMAND_TYPE_SCISSOR_START:
            case CLAY_RENDER_COMMAND_TYPE_SCISSOR_END:
            case CLAY_RENDER_COMMAND_TYPE_CUSTOM:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_none) return CLAY_RENDER_COMMAND_TYPE_NONE;
        if (v == clayrb_sym_rectangle) return CLAY_RENDER_COMMAND_TYPE_RECTANGLE;
        if (v == clayrb_sym_border) return CLAY_RENDER_COMMAND_TYPE_BORDER;
        if (v == clayrb_sym_text) return CLAY_RENDER_COMMAND_TYPE_TEXT;
        if (v == clayrb_sym_image) return CLAY_RENDER_COMMAND_TYPE_IMAGE;
        if (v == clayrb_sym_scissor_start) return CLAY_RENDER_COMMAND_TYPE_SCISSOR_START;
        if (v == clayrb_sym_scissor_end) return CLAY_RENDER_COMMAND_TYPE_SCISSOR_END;
        if (v == clayrb_sym_custom) return CLAY_RENDER_COMMAND_TYPE_CUSTOM;
    }
    clayrb_raise_bad_enum(v, "RenderCommandType", "none, rectangle, border, text, image, scissor_start, scissor_end, custom");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_RenderCommandType(int v) {
    switch (v) {
        case CLAY_RENDER_COMMAND_TYPE_NONE: return clayrb_sym_none;
        case CLAY_RENDER_COMMAND_TYPE_RECTANGLE: return clayrb_sym_rectangle;
        case CLAY_RENDER_COMMAND_TYPE_BORDER: return clayrb_sym_border;
        case CLAY_RENDER_COMMAND_TYPE_TEXT: return clayrb_sym_text;
        case CLAY_RENDER_COMMAND_TYPE_IMAGE: return clayrb_sym_image;
        case CLAY_RENDER_COMMAND_TYPE_SCISSOR_START: return clayrb_sym_scissor_start;
        case CLAY_RENDER_COMMAND_TYPE_SCISSOR_END: return clayrb_sym_scissor_end;
        case CLAY_RENDER_COMMAND_TYPE_CUSTOM: return clayrb_sym_custom;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay_PointerDataInteractionState(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_POINTER_DATA_PRESSED_THIS_FRAME:
            case CLAY_POINTER_DATA_PRESSED:
            case CLAY_POINTER_DATA_RELEASED_THIS_FRAME:
            case CLAY_POINTER_DATA_RELEASED:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_pressed_this_frame) return CLAY_POINTER_DATA_PRESSED_THIS_FRAME;
        if (v == clayrb_sym_pressed) return CLAY_POINTER_DATA_PRESSED;
        if (v == clayrb_sym_released_this_frame) return CLAY_POINTER_DATA_RELEASED_THIS_FRAME;
        if (v == clayrb_sym_released) return CLAY_POINTER_DATA_RELEASED;
    }
    clayrb_raise_bad_enum(v, "PointerDataInteractionState", "pressed_this_frame, pressed, released_this_frame, released");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_PointerDataInteractionState(int v) {
    switch (v) {
        case CLAY_POINTER_DATA_PRESSED_THIS_FRAME: return clayrb_sym_pressed_this_frame;
        case CLAY_POINTER_DATA_PRESSED: return clayrb_sym_pressed;
        case CLAY_POINTER_DATA_RELEASED_THIS_FRAME: return clayrb_sym_released_this_frame;
        case CLAY_POINTER_DATA_RELEASED: return clayrb_sym_released;
        default: return INT2NUM(v);
    }
}

int clayrb_enum_from_ruby_Clay_ErrorType(VALUE v) {
    if (RB_INTEGER_TYPE_P(v)) {
        switch (NUM2INT(v)) {
            case CLAY_ERROR_TYPE_TEXT_MEASUREMENT_FUNCTION_NOT_PROVIDED:
            case CLAY_ERROR_TYPE_ARENA_CAPACITY_EXCEEDED:
            case CLAY_ERROR_TYPE_ELEMENTS_CAPACITY_EXCEEDED:
            case CLAY_ERROR_TYPE_TEXT_MEASUREMENT_CAPACITY_EXCEEDED:
            case CLAY_ERROR_TYPE_DUPLICATE_ID:
            case CLAY_ERROR_TYPE_FLOATING_CONTAINER_PARENT_NOT_FOUND:
            case CLAY_ERROR_TYPE_PERCENTAGE_OVER_1:
            case CLAY_ERROR_TYPE_INTERNAL_ERROR:
                return NUM2INT(v);
        }
    } else if (RB_SYMBOL_P(v)) {
        if (v == clayrb_sym_text_measurement_function_not_provided) return CLAY_ERROR_TYPE_TEXT_MEASUREMENT_FUNCTION_NOT_PROVIDED;
        if (v == clayrb_sym_arena_capacity_exceeded) return CLAY_ERROR_TYPE_ARENA_CAPACITY_EXCEEDED;
        if (v == clayrb_sym_elements_capacity_exceeded) return CLAY_ERROR_TYPE_ELEMENTS_CAPACITY_EXCEEDED;
        if (v == clayrb_sym_text_measurement_capacity_exceeded) return CLAY_ERROR_TYPE_TEXT_MEASUREMENT_CAPACITY_EXCEEDED;
        if (v == clayrb_sym_duplicate_id) return CLAY_ERROR_TYPE_DUPLICATE_ID;
        if (v == clayrb_sym_floating_container_parent_not_found) return CLAY_ERROR_TYPE_FLOATING_CONTAINER_PARENT_NOT_FOUND;
        if (v == clayrb_sym_percentage_over_1) return CLAY_ERROR_TYPE_PERCENTAGE_OVER_1;
        if (v == clayrb_sym_internal_error) return CLAY_ERROR_TYPE_INTERNAL_ERROR;
    }
    clayrb_raise_bad_enum(v, "ErrorType", "text_measurement_function_not_provided, arena_capacity_exceeded, elements_capacity_exceeded, text_measurement_capacity_exceeded, duplicate_id, floating_container_parent_not_found, percentage_over_1, internal_error");
    return 0;
}

VALUE clayrb_enum_to_ruby_Clay_ErrorType(int v) {
    switch (v) {
        case CLAY_ERROR_TYPE_TEXT_MEASUREMENT_FUNCTION_NOT_PROVIDED: return clayrb_sym_text_measurement_function_not_provided;
        case CLAY_ERROR_TYPE_ARENA_CAPACITY_EXCEEDED: return clayrb_sym_arena_capacity_exceeded;
        case CLAY_ERROR_TYPE_ELEMENTS_CAPACITY_EXCEEDED: return clayrb_sym_elements_capacity_exceeded;
        case CLAY_ERROR_TYPE_TEXT_MEASUREMENT_CAPACITY_EXCEEDED: return clayrb_sym_text_measurement_capacity_exceeded;
        case CLAY_ERROR_TYPE_DUPLICATE_ID: return clayrb_sym_duplicate_id;
        case CLAY_ERROR_TYPE_FLOATING_CONTAINER_PARENT_NOT_FOUND: return clayrb_sym_floating_container_parent_not_found;
        case CLAY_ERROR_TYPE_PERCENTAGE_OVER_1: return clayrb_sym_percentage_over_1;
        case CLAY_ERROR_TYPE_INTERNAL_ERROR: return clayrb_sym_internal_error;
        default: return INT2NUM(v);
    }
}

void clayrb_from_ruby_Clay_Dimensions(VALUE v, Clay_Dimensions *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_Dimensions);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (RB_TYPE_P(v, T_ARRAY)) {
        long n = RARRAY_LEN(v);
        if (n > 2) rb_raise(rb_eArgError, "Clay_Dimensions takes at most 2 values (width, height), got %ld", n);
        if (n > 0) out->width = (float)NUM2DBL(rb_ary_entry(v, 0));
        if (n > 1) out->height = (float)NUM2DBL(rb_ary_entry(v, 1));
        return;
    }
    if (RB_INTEGER_TYPE_P(v) || RB_FLOAT_TYPE_P(v)) {
        out->width = (float)NUM2DBL(v);
        out->height = (float)NUM2DBL(v);
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_Dimensions");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_width, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->width = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_height, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->height = (float)NUM2DBL(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_Dimensions", "width,height");
}

VALUE clayrb_to_ruby_Clay_Dimensions(const Clay_Dimensions *in) {
    VALUE h = rb_hash_new_capa(2);
    rb_hash_aset(h, clayrb_sym_width, DBL2NUM((double)in->width));
    rb_hash_aset(h, clayrb_sym_height, DBL2NUM((double)in->height));
    return h;
}

void clayrb_from_ruby_Clay_Vector2(VALUE v, Clay_Vector2 *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_Vector2);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (RB_TYPE_P(v, T_ARRAY)) {
        long n = RARRAY_LEN(v);
        if (n > 2) rb_raise(rb_eArgError, "Clay_Vector2 takes at most 2 values (x, y), got %ld", n);
        if (n > 0) out->x = (float)NUM2DBL(rb_ary_entry(v, 0));
        if (n > 1) out->y = (float)NUM2DBL(rb_ary_entry(v, 1));
        return;
    }
    if (RB_INTEGER_TYPE_P(v) || RB_FLOAT_TYPE_P(v)) {
        out->x = (float)NUM2DBL(v);
        out->y = (float)NUM2DBL(v);
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_Vector2");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_x, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->x = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_y, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->y = (float)NUM2DBL(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_Vector2", "x,y");
}

VALUE clayrb_to_ruby_Clay_Vector2(const Clay_Vector2 *in) {
    VALUE h = rb_hash_new_capa(2);
    rb_hash_aset(h, clayrb_sym_x, DBL2NUM((double)in->x));
    rb_hash_aset(h, clayrb_sym_y, DBL2NUM((double)in->y));
    return h;
}

void clayrb_from_ruby_Clay_Color(VALUE v, Clay_Color *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_Color);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (RB_TYPE_P(v, T_ARRAY)) {
        long n = RARRAY_LEN(v);
        if (n > 4) rb_raise(rb_eArgError, "Clay_Color takes at most 4 values (r, g, b, a), got %ld", n);
        if (n > 0) out->r = (float)NUM2DBL(rb_ary_entry(v, 0));
        if (n > 1) out->g = (float)NUM2DBL(rb_ary_entry(v, 1));
        if (n > 2) out->b = (float)NUM2DBL(rb_ary_entry(v, 2));
        if (n > 3) out->a = (float)NUM2DBL(rb_ary_entry(v, 3));
        return;
    }
    if (RB_INTEGER_TYPE_P(v) || RB_FLOAT_TYPE_P(v)) {
        out->r = (float)NUM2DBL(v);
        out->g = (float)NUM2DBL(v);
        out->b = (float)NUM2DBL(v);
        out->a = (float)NUM2DBL(v);
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_Color");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_r, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->r = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_g, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->g = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_b, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->b = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_a, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->a = (float)NUM2DBL(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_Color", "r,g,b,a");
}

VALUE clayrb_to_ruby_Clay_Color(const Clay_Color *in) {
    VALUE h = rb_hash_new_capa(4);
    rb_hash_aset(h, clayrb_sym_r, DBL2NUM((double)in->r));
    rb_hash_aset(h, clayrb_sym_g, DBL2NUM((double)in->g));
    rb_hash_aset(h, clayrb_sym_b, DBL2NUM((double)in->b));
    rb_hash_aset(h, clayrb_sym_a, DBL2NUM((double)in->a));
    return h;
}

void clayrb_from_ruby_Clay_BoundingBox(VALUE v, Clay_BoundingBox *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_BoundingBox);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (RB_TYPE_P(v, T_ARRAY)) {
        long n = RARRAY_LEN(v);
        if (n > 4) rb_raise(rb_eArgError, "Clay_BoundingBox takes at most 4 values (x, y, width, height), got %ld", n);
        if (n > 0) out->x = (float)NUM2DBL(rb_ary_entry(v, 0));
        if (n > 1) out->y = (float)NUM2DBL(rb_ary_entry(v, 1));
        if (n > 2) out->width = (float)NUM2DBL(rb_ary_entry(v, 2));
        if (n > 3) out->height = (float)NUM2DBL(rb_ary_entry(v, 3));
        return;
    }
    if (RB_INTEGER_TYPE_P(v) || RB_FLOAT_TYPE_P(v)) {
        out->x = (float)NUM2DBL(v);
        out->y = (float)NUM2DBL(v);
        out->width = (float)NUM2DBL(v);
        out->height = (float)NUM2DBL(v);
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_BoundingBox");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_x, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->x = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_y, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->y = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_width, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->width = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_height, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->height = (float)NUM2DBL(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_BoundingBox", "x,y,width,height");
}

VALUE clayrb_to_ruby_Clay_BoundingBox(const Clay_BoundingBox *in) {
    VALUE h = rb_hash_new_capa(4);
    rb_hash_aset(h, clayrb_sym_x, DBL2NUM((double)in->x));
    rb_hash_aset(h, clayrb_sym_y, DBL2NUM((double)in->y));
    rb_hash_aset(h, clayrb_sym_width, DBL2NUM((double)in->width));
    rb_hash_aset(h, clayrb_sym_height, DBL2NUM((double)in->height));
    return h;
}

void clayrb_from_ruby_Clay_ElementId(VALUE v, Clay_ElementId *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_ElementId);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_ElementId");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_id, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->id = (uint32_t)clayrb_num_to_ull(f0, 4294967295ULL, "Clay_ElementId.id"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_offset, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->offset = (uint32_t)clayrb_num_to_ull(f0, 4294967295ULL, "Clay_ElementId.offset"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_base_id, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->baseId = (uint32_t)clayrb_num_to_ull(f0, 4294967295ULL, "Clay_ElementId.baseId"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_string_id, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->stringId = clayrb_string_from_ruby(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_ElementId", "id,offset,base_id,string_id");
}

VALUE clayrb_to_ruby_Clay_ElementId(const Clay_ElementId *in) {
    VALUE h = rb_hash_new_capa(4);
    rb_hash_aset(h, clayrb_sym_id, ULL2NUM((unsigned long long)in->id));
    rb_hash_aset(h, clayrb_sym_offset, ULL2NUM((unsigned long long)in->offset));
    rb_hash_aset(h, clayrb_sym_base_id, ULL2NUM((unsigned long long)in->baseId));
    rb_hash_aset(h, clayrb_sym_string_id, clayrb_string_to_ruby(in->stringId));
    return h;
}

void clayrb_from_ruby_Clay_CornerRadius(VALUE v, Clay_CornerRadius *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_CornerRadius);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (RB_TYPE_P(v, T_ARRAY)) {
        long n = RARRAY_LEN(v);
        if (n > 4) rb_raise(rb_eArgError, "Clay_CornerRadius takes at most 4 values (top_left, top_right, bottom_left, bottom_right), got %ld", n);
        if (n > 0) out->topLeft = (float)NUM2DBL(rb_ary_entry(v, 0));
        if (n > 1) out->topRight = (float)NUM2DBL(rb_ary_entry(v, 1));
        if (n > 2) out->bottomLeft = (float)NUM2DBL(rb_ary_entry(v, 2));
        if (n > 3) out->bottomRight = (float)NUM2DBL(rb_ary_entry(v, 3));
        return;
    }
    if (RB_INTEGER_TYPE_P(v) || RB_FLOAT_TYPE_P(v)) {
        out->topLeft = (float)NUM2DBL(v);
        out->topRight = (float)NUM2DBL(v);
        out->bottomLeft = (float)NUM2DBL(v);
        out->bottomRight = (float)NUM2DBL(v);
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_CornerRadius");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_top_left, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->topLeft = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_top_right, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->topRight = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_bottom_left, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->bottomLeft = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_bottom_right, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->bottomRight = (float)NUM2DBL(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_CornerRadius", "top_left,top_right,bottom_left,bottom_right");
}

VALUE clayrb_to_ruby_Clay_CornerRadius(const Clay_CornerRadius *in) {
    VALUE h = rb_hash_new_capa(4);
    rb_hash_aset(h, clayrb_sym_top_left, DBL2NUM((double)in->topLeft));
    rb_hash_aset(h, clayrb_sym_top_right, DBL2NUM((double)in->topRight));
    rb_hash_aset(h, clayrb_sym_bottom_left, DBL2NUM((double)in->bottomLeft));
    rb_hash_aset(h, clayrb_sym_bottom_right, DBL2NUM((double)in->bottomRight));
    return h;
}

void clayrb_from_ruby_Clay_ChildAlignment(VALUE v, Clay_ChildAlignment *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_ChildAlignment);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_ChildAlignment");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_x, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->x = (Clay_LayoutAlignmentX)clayrb_enum_from_ruby_Clay_LayoutAlignmentX(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_y, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->y = (Clay_LayoutAlignmentY)clayrb_enum_from_ruby_Clay_LayoutAlignmentY(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_ChildAlignment", "x,y");
}

VALUE clayrb_to_ruby_Clay_ChildAlignment(const Clay_ChildAlignment *in) {
    VALUE h = rb_hash_new_capa(2);
    rb_hash_aset(h, clayrb_sym_x, clayrb_enum_to_ruby_Clay_LayoutAlignmentX((int)in->x));
    rb_hash_aset(h, clayrb_sym_y, clayrb_enum_to_ruby_Clay_LayoutAlignmentY((int)in->y));
    return h;
}

void clayrb_from_ruby_Clay_SizingMinMax(VALUE v, Clay_SizingMinMax *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_SizingMinMax);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (RB_TYPE_P(v, T_ARRAY)) {
        long n = RARRAY_LEN(v);
        if (n > 2) rb_raise(rb_eArgError, "Clay_SizingMinMax takes at most 2 values (min, max), got %ld", n);
        if (n > 0) out->min = (float)NUM2DBL(rb_ary_entry(v, 0));
        if (n > 1) out->max = (float)NUM2DBL(rb_ary_entry(v, 1));
        return;
    }
    if (RB_INTEGER_TYPE_P(v) || RB_FLOAT_TYPE_P(v)) {
        out->min = (float)NUM2DBL(v);
        out->max = (float)NUM2DBL(v);
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_SizingMinMax");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_min, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->min = (float)NUM2DBL(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_max, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->max = (float)NUM2DBL(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_SizingMinMax", "min,max");
}

VALUE clayrb_to_ruby_Clay_SizingMinMax(const Clay_SizingMinMax *in) {
    VALUE h = rb_hash_new_capa(2);
    rb_hash_aset(h, clayrb_sym_min, DBL2NUM((double)in->min));
    rb_hash_aset(h, clayrb_sym_max, DBL2NUM((double)in->max));
    return h;
}

void clayrb_from_ruby_Clay_SizingAxis(VALUE v, Clay_SizingAxis *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_SizingAxis);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_SizingAxis");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_size, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) {
            if (!RB_TYPE_P(f0, T_HASH)) clayrb_raise_type(f0, "Clay_SizingAxis.size");
            long matched1 = 0;
            VALUE f1;
            if ((f1 = rb_hash_lookup2(f0, clayrb_sym_min_max, Qundef)) != Qundef) {
                matched1++;
                if (!NIL_P(f1)) { clayrb_from_ruby_Clay_SizingMinMax(f1, &out->size.minMax); }
            }
            if ((f1 = rb_hash_lookup2(f0, clayrb_sym_percent, Qundef)) != Qundef) {
                matched1++;
                if (!NIL_P(f1)) { out->size.percent = (float)NUM2DBL(f1); }
            }
            if (matched1 != (long)RHASH_SIZE(f0)) clayrb_raise_unknown_keys(f0, "Clay_SizingAxis.size", "min_max,percent");
        }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_type, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->type = (Clay__SizingType)clayrb_enum_from_ruby_Clay__SizingType(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_SizingAxis", "size,type");
}

VALUE clayrb_to_ruby_Clay_SizingAxis(const Clay_SizingAxis *in) {
    VALUE h = rb_hash_new_capa(2);
    {
        VALUE u;
        switch (in->type) {
            case CLAY__SIZING_TYPE_PERCENT: u = clayrb_union_member(clayrb_sym_percent, DBL2NUM((double)in->size.percent)); break;
            default: u = clayrb_union_member(clayrb_sym_min_max, clayrb_to_ruby_Clay_SizingMinMax(&in->size.minMax)); break;
        }
        rb_hash_aset(h, clayrb_sym_size, u);
    }
    rb_hash_aset(h, clayrb_sym_type, clayrb_enum_to_ruby_Clay__SizingType((int)in->type));
    return h;
}

void clayrb_from_ruby_Clay_Sizing(VALUE v, Clay_Sizing *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_Sizing);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_Sizing");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_width, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_SizingAxis(f0, &out->width); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_height, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_SizingAxis(f0, &out->height); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_Sizing", "width,height");
}

VALUE clayrb_to_ruby_Clay_Sizing(const Clay_Sizing *in) {
    VALUE h = rb_hash_new_capa(2);
    rb_hash_aset(h, clayrb_sym_width, clayrb_to_ruby_Clay_SizingAxis(&in->width));
    rb_hash_aset(h, clayrb_sym_height, clayrb_to_ruby_Clay_SizingAxis(&in->height));
    return h;
}

void clayrb_from_ruby_Clay_Padding(VALUE v, Clay_Padding *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_Padding);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (RB_TYPE_P(v, T_ARRAY)) {
        long n = RARRAY_LEN(v);
        if (n > 4) rb_raise(rb_eArgError, "Clay_Padding takes at most 4 values (left, right, top, bottom), got %ld", n);
        if (n > 0) out->left = (uint16_t)clayrb_num_to_ull(rb_ary_entry(v, 0), 65535ULL, "Clay_Padding.left");
        if (n > 1) out->right = (uint16_t)clayrb_num_to_ull(rb_ary_entry(v, 1), 65535ULL, "Clay_Padding.right");
        if (n > 2) out->top = (uint16_t)clayrb_num_to_ull(rb_ary_entry(v, 2), 65535ULL, "Clay_Padding.top");
        if (n > 3) out->bottom = (uint16_t)clayrb_num_to_ull(rb_ary_entry(v, 3), 65535ULL, "Clay_Padding.bottom");
        return;
    }
    if (RB_INTEGER_TYPE_P(v) || RB_FLOAT_TYPE_P(v)) {
        out->left = (uint16_t)clayrb_num_to_ull(v, 65535ULL, "Clay_Padding.left");
        out->right = (uint16_t)clayrb_num_to_ull(v, 65535ULL, "Clay_Padding.right");
        out->top = (uint16_t)clayrb_num_to_ull(v, 65535ULL, "Clay_Padding.top");
        out->bottom = (uint16_t)clayrb_num_to_ull(v, 65535ULL, "Clay_Padding.bottom");
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_Padding");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_left, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->left = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_Padding.left"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_right, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->right = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_Padding.right"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_top, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->top = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_Padding.top"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_bottom, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->bottom = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_Padding.bottom"); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_Padding", "left,right,top,bottom");
}

VALUE clayrb_to_ruby_Clay_Padding(const Clay_Padding *in) {
    VALUE h = rb_hash_new_capa(4);
    rb_hash_aset(h, clayrb_sym_left, ULL2NUM((unsigned long long)in->left));
    rb_hash_aset(h, clayrb_sym_right, ULL2NUM((unsigned long long)in->right));
    rb_hash_aset(h, clayrb_sym_top, ULL2NUM((unsigned long long)in->top));
    rb_hash_aset(h, clayrb_sym_bottom, ULL2NUM((unsigned long long)in->bottom));
    return h;
}

void clayrb_from_ruby_Clay_LayoutConfig(VALUE v, Clay_LayoutConfig *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_LayoutConfig);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_LayoutConfig");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_sizing, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Sizing(f0, &out->sizing); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_padding, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Padding(f0, &out->padding); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_child_gap, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->childGap = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_LayoutConfig.childGap"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_child_alignment, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_ChildAlignment(f0, &out->childAlignment); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_layout_direction, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->layoutDirection = (Clay_LayoutDirection)clayrb_enum_from_ruby_Clay_LayoutDirection(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_LayoutConfig", "sizing,padding,child_gap,child_alignment,layout_direction");
}

VALUE clayrb_to_ruby_Clay_LayoutConfig(const Clay_LayoutConfig *in) {
    VALUE h = rb_hash_new_capa(5);
    rb_hash_aset(h, clayrb_sym_sizing, clayrb_to_ruby_Clay_Sizing(&in->sizing));
    rb_hash_aset(h, clayrb_sym_padding, clayrb_to_ruby_Clay_Padding(&in->padding));
    rb_hash_aset(h, clayrb_sym_child_gap, ULL2NUM((unsigned long long)in->childGap));
    rb_hash_aset(h, clayrb_sym_child_alignment, clayrb_to_ruby_Clay_ChildAlignment(&in->childAlignment));
    rb_hash_aset(h, clayrb_sym_layout_direction, clayrb_enum_to_ruby_Clay_LayoutDirection((int)in->layoutDirection));
    return h;
}

void clayrb_from_ruby_Clay_TextElementConfig(VALUE v, Clay_TextElementConfig *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_TextElementConfig);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_TextElementConfig");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_user_data, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->userData = clayrb_ptr_from_ruby(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_text_color, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Color(f0, &out->textColor); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_font_id, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->fontId = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_TextElementConfig.fontId"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_font_size, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->fontSize = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_TextElementConfig.fontSize"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_letter_spacing, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->letterSpacing = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_TextElementConfig.letterSpacing"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_line_height, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->lineHeight = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_TextElementConfig.lineHeight"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_wrap_mode, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->wrapMode = (Clay_TextElementConfigWrapMode)clayrb_enum_from_ruby_Clay_TextElementConfigWrapMode(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_text_alignment, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->textAlignment = (Clay_TextAlignment)clayrb_enum_from_ruby_Clay_TextAlignment(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_TextElementConfig", "user_data,text_color,font_id,font_size,letter_spacing,line_height,wrap_mode,text_alignment");
}

VALUE clayrb_to_ruby_Clay_TextElementConfig(const Clay_TextElementConfig *in) {
    VALUE h = rb_hash_new_capa(8);
    rb_hash_aset(h, clayrb_sym_user_data, clayrb_ptr_to_ruby(in->userData));
    rb_hash_aset(h, clayrb_sym_text_color, clayrb_to_ruby_Clay_Color(&in->textColor));
    rb_hash_aset(h, clayrb_sym_font_id, ULL2NUM((unsigned long long)in->fontId));
    rb_hash_aset(h, clayrb_sym_font_size, ULL2NUM((unsigned long long)in->fontSize));
    rb_hash_aset(h, clayrb_sym_letter_spacing, ULL2NUM((unsigned long long)in->letterSpacing));
    rb_hash_aset(h, clayrb_sym_line_height, ULL2NUM((unsigned long long)in->lineHeight));
    rb_hash_aset(h, clayrb_sym_wrap_mode, clayrb_enum_to_ruby_Clay_TextElementConfigWrapMode((int)in->wrapMode));
    rb_hash_aset(h, clayrb_sym_text_alignment, clayrb_enum_to_ruby_Clay_TextAlignment((int)in->textAlignment));
    return h;
}

void clayrb_from_ruby_Clay_AspectRatioElementConfig(VALUE v, Clay_AspectRatioElementConfig *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_AspectRatioElementConfig);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (RB_TYPE_P(v, T_ARRAY)) {
        long n = RARRAY_LEN(v);
        if (n > 1) rb_raise(rb_eArgError, "Clay_AspectRatioElementConfig takes at most 1 values (aspect_ratio), got %ld", n);
        if (n > 0) out->aspectRatio = (float)NUM2DBL(rb_ary_entry(v, 0));
        return;
    }
    if (RB_INTEGER_TYPE_P(v) || RB_FLOAT_TYPE_P(v)) {
        out->aspectRatio = (float)NUM2DBL(v);
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_AspectRatioElementConfig");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_aspect_ratio, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->aspectRatio = (float)NUM2DBL(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_AspectRatioElementConfig", "aspect_ratio");
}

VALUE clayrb_to_ruby_Clay_AspectRatioElementConfig(const Clay_AspectRatioElementConfig *in) {
    VALUE h = rb_hash_new_capa(1);
    rb_hash_aset(h, clayrb_sym_aspect_ratio, DBL2NUM((double)in->aspectRatio));
    return h;
}

void clayrb_from_ruby_Clay_ImageElementConfig(VALUE v, Clay_ImageElementConfig *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_ImageElementConfig);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_ImageElementConfig");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_image_data, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->imageData = clayrb_ptr_from_ruby(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_ImageElementConfig", "image_data");
}

VALUE clayrb_to_ruby_Clay_ImageElementConfig(const Clay_ImageElementConfig *in) {
    VALUE h = rb_hash_new_capa(1);
    rb_hash_aset(h, clayrb_sym_image_data, clayrb_ptr_to_ruby(in->imageData));
    return h;
}

void clayrb_from_ruby_Clay_FloatingAttachPoints(VALUE v, Clay_FloatingAttachPoints *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_FloatingAttachPoints);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_FloatingAttachPoints");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_element, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->element = (Clay_FloatingAttachPointType)clayrb_enum_from_ruby_Clay_FloatingAttachPointType(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_parent, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->parent = (Clay_FloatingAttachPointType)clayrb_enum_from_ruby_Clay_FloatingAttachPointType(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_FloatingAttachPoints", "element,parent");
}

VALUE clayrb_to_ruby_Clay_FloatingAttachPoints(const Clay_FloatingAttachPoints *in) {
    VALUE h = rb_hash_new_capa(2);
    rb_hash_aset(h, clayrb_sym_element, clayrb_enum_to_ruby_Clay_FloatingAttachPointType((int)in->element));
    rb_hash_aset(h, clayrb_sym_parent, clayrb_enum_to_ruby_Clay_FloatingAttachPointType((int)in->parent));
    return h;
}

void clayrb_from_ruby_Clay_FloatingElementConfig(VALUE v, Clay_FloatingElementConfig *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_FloatingElementConfig);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_FloatingElementConfig");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_offset, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Vector2(f0, &out->offset); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_expand, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Dimensions(f0, &out->expand); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_parent_id, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->parentId = (uint32_t)clayrb_num_to_ull(f0, 4294967295ULL, "Clay_FloatingElementConfig.parentId"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_z_index, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->zIndex = (int16_t)clayrb_num_to_ll(f0, -32768LL, 32767LL, "Clay_FloatingElementConfig.zIndex"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_attach_points, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_FloatingAttachPoints(f0, &out->attachPoints); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_pointer_capture_mode, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->pointerCaptureMode = (Clay_PointerCaptureMode)clayrb_enum_from_ruby_Clay_PointerCaptureMode(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_attach_to, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->attachTo = (Clay_FloatingAttachToElement)clayrb_enum_from_ruby_Clay_FloatingAttachToElement(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_clip_to, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->clipTo = (Clay_FloatingClipToElement)clayrb_enum_from_ruby_Clay_FloatingClipToElement(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_FloatingElementConfig", "offset,expand,parent_id,z_index,attach_points,pointer_capture_mode,attach_to,clip_to");
}

VALUE clayrb_to_ruby_Clay_FloatingElementConfig(const Clay_FloatingElementConfig *in) {
    VALUE h = rb_hash_new_capa(8);
    rb_hash_aset(h, clayrb_sym_offset, clayrb_to_ruby_Clay_Vector2(&in->offset));
    rb_hash_aset(h, clayrb_sym_expand, clayrb_to_ruby_Clay_Dimensions(&in->expand));
    rb_hash_aset(h, clayrb_sym_parent_id, ULL2NUM((unsigned long long)in->parentId));
    rb_hash_aset(h, clayrb_sym_z_index, LL2NUM((long long)in->zIndex));
    rb_hash_aset(h, clayrb_sym_attach_points, clayrb_to_ruby_Clay_FloatingAttachPoints(&in->attachPoints));
    rb_hash_aset(h, clayrb_sym_pointer_capture_mode, clayrb_enum_to_ruby_Clay_PointerCaptureMode((int)in->pointerCaptureMode));
    rb_hash_aset(h, clayrb_sym_attach_to, clayrb_enum_to_ruby_Clay_FloatingAttachToElement((int)in->attachTo));
    rb_hash_aset(h, clayrb_sym_clip_to, clayrb_enum_to_ruby_Clay_FloatingClipToElement((int)in->clipTo));
    return h;
}

void clayrb_from_ruby_Clay_CustomElementConfig(VALUE v, Clay_CustomElementConfig *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_CustomElementConfig);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_CustomElementConfig");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_custom_data, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->customData = clayrb_ptr_from_ruby(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_CustomElementConfig", "custom_data");
}

VALUE clayrb_to_ruby_Clay_CustomElementConfig(const Clay_CustomElementConfig *in) {
    VALUE h = rb_hash_new_capa(1);
    rb_hash_aset(h, clayrb_sym_custom_data, clayrb_ptr_to_ruby(in->customData));
    return h;
}

void clayrb_from_ruby_Clay_ClipElementConfig(VALUE v, Clay_ClipElementConfig *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_ClipElementConfig);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_ClipElementConfig");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_horizontal, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->horizontal = RTEST(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_vertical, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->vertical = RTEST(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_child_offset, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Vector2(f0, &out->childOffset); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_ClipElementConfig", "horizontal,vertical,child_offset");
}

VALUE clayrb_to_ruby_Clay_ClipElementConfig(const Clay_ClipElementConfig *in) {
    VALUE h = rb_hash_new_capa(3);
    rb_hash_aset(h, clayrb_sym_horizontal, (in->horizontal ? Qtrue : Qfalse));
    rb_hash_aset(h, clayrb_sym_vertical, (in->vertical ? Qtrue : Qfalse));
    rb_hash_aset(h, clayrb_sym_child_offset, clayrb_to_ruby_Clay_Vector2(&in->childOffset));
    return h;
}

void clayrb_from_ruby_Clay_BorderWidth(VALUE v, Clay_BorderWidth *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_BorderWidth);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (RB_TYPE_P(v, T_ARRAY)) {
        long n = RARRAY_LEN(v);
        if (n > 5) rb_raise(rb_eArgError, "Clay_BorderWidth takes at most 5 values (left, right, top, bottom, between_children), got %ld", n);
        if (n > 0) out->left = (uint16_t)clayrb_num_to_ull(rb_ary_entry(v, 0), 65535ULL, "Clay_BorderWidth.left");
        if (n > 1) out->right = (uint16_t)clayrb_num_to_ull(rb_ary_entry(v, 1), 65535ULL, "Clay_BorderWidth.right");
        if (n > 2) out->top = (uint16_t)clayrb_num_to_ull(rb_ary_entry(v, 2), 65535ULL, "Clay_BorderWidth.top");
        if (n > 3) out->bottom = (uint16_t)clayrb_num_to_ull(rb_ary_entry(v, 3), 65535ULL, "Clay_BorderWidth.bottom");
        if (n > 4) out->betweenChildren = (uint16_t)clayrb_num_to_ull(rb_ary_entry(v, 4), 65535ULL, "Clay_BorderWidth.betweenChildren");
        return;
    }
    if (RB_INTEGER_TYPE_P(v) || RB_FLOAT_TYPE_P(v)) {
        out->left = (uint16_t)clayrb_num_to_ull(v, 65535ULL, "Clay_BorderWidth.left");
        out->right = (uint16_t)clayrb_num_to_ull(v, 65535ULL, "Clay_BorderWidth.right");
        out->top = (uint16_t)clayrb_num_to_ull(v, 65535ULL, "Clay_BorderWidth.top");
        out->bottom = (uint16_t)clayrb_num_to_ull(v, 65535ULL, "Clay_BorderWidth.bottom");
        out->betweenChildren = (uint16_t)clayrb_num_to_ull(v, 65535ULL, "Clay_BorderWidth.betweenChildren");
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_BorderWidth");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_left, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->left = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_BorderWidth.left"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_right, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->right = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_BorderWidth.right"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_top, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->top = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_BorderWidth.top"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_bottom, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->bottom = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_BorderWidth.bottom"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_between_children, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->betweenChildren = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_BorderWidth.betweenChildren"); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_BorderWidth", "left,right,top,bottom,between_children");
}

VALUE clayrb_to_ruby_Clay_BorderWidth(const Clay_BorderWidth *in) {
    VALUE h = rb_hash_new_capa(5);
    rb_hash_aset(h, clayrb_sym_left, ULL2NUM((unsigned long long)in->left));
    rb_hash_aset(h, clayrb_sym_right, ULL2NUM((unsigned long long)in->right));
    rb_hash_aset(h, clayrb_sym_top, ULL2NUM((unsigned long long)in->top));
    rb_hash_aset(h, clayrb_sym_bottom, ULL2NUM((unsigned long long)in->bottom));
    rb_hash_aset(h, clayrb_sym_between_children, ULL2NUM((unsigned long long)in->betweenChildren));
    return h;
}

void clayrb_from_ruby_Clay_BorderElementConfig(VALUE v, Clay_BorderElementConfig *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_BorderElementConfig);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_BorderElementConfig");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_color, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Color(f0, &out->color); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_width, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_BorderWidth(f0, &out->width); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_BorderElementConfig", "color,width");
}

VALUE clayrb_to_ruby_Clay_BorderElementConfig(const Clay_BorderElementConfig *in) {
    VALUE h = rb_hash_new_capa(2);
    rb_hash_aset(h, clayrb_sym_color, clayrb_to_ruby_Clay_Color(&in->color));
    rb_hash_aset(h, clayrb_sym_width, clayrb_to_ruby_Clay_BorderWidth(&in->width));
    return h;
}

void clayrb_from_ruby_Clay_TextRenderData(VALUE v, Clay_TextRenderData *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_TextRenderData);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_TextRenderData");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_text_color, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Color(f0, &out->textColor); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_font_id, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->fontId = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_TextRenderData.fontId"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_font_size, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->fontSize = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_TextRenderData.fontSize"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_letter_spacing, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->letterSpacing = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_TextRenderData.letterSpacing"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_line_height, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->lineHeight = (uint16_t)clayrb_num_to_ull(f0, 65535ULL, "Clay_TextRenderData.lineHeight"); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_TextRenderData", "text_color,font_id,font_size,letter_spacing,line_height");
}

VALUE clayrb_to_ruby_Clay_TextRenderData(const Clay_TextRenderData *in) {
    VALUE h = rb_hash_new_capa(6);
    rb_hash_aset(h, clayrb_sym_string_contents, clayrb_string_slice_to_ruby(in->stringContents));
    rb_hash_aset(h, clayrb_sym_text_color, clayrb_to_ruby_Clay_Color(&in->textColor));
    rb_hash_aset(h, clayrb_sym_font_id, ULL2NUM((unsigned long long)in->fontId));
    rb_hash_aset(h, clayrb_sym_font_size, ULL2NUM((unsigned long long)in->fontSize));
    rb_hash_aset(h, clayrb_sym_letter_spacing, ULL2NUM((unsigned long long)in->letterSpacing));
    rb_hash_aset(h, clayrb_sym_line_height, ULL2NUM((unsigned long long)in->lineHeight));
    return h;
}

void clayrb_from_ruby_Clay_RectangleRenderData(VALUE v, Clay_RectangleRenderData *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_RectangleRenderData);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_RectangleRenderData");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_background_color, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Color(f0, &out->backgroundColor); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_corner_radius, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_CornerRadius(f0, &out->cornerRadius); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_RectangleRenderData", "background_color,corner_radius");
}

VALUE clayrb_to_ruby_Clay_RectangleRenderData(const Clay_RectangleRenderData *in) {
    VALUE h = rb_hash_new_capa(2);
    rb_hash_aset(h, clayrb_sym_background_color, clayrb_to_ruby_Clay_Color(&in->backgroundColor));
    rb_hash_aset(h, clayrb_sym_corner_radius, clayrb_to_ruby_Clay_CornerRadius(&in->cornerRadius));
    return h;
}

void clayrb_from_ruby_Clay_ImageRenderData(VALUE v, Clay_ImageRenderData *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_ImageRenderData);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_ImageRenderData");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_background_color, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Color(f0, &out->backgroundColor); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_corner_radius, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_CornerRadius(f0, &out->cornerRadius); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_image_data, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->imageData = clayrb_ptr_from_ruby(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_ImageRenderData", "background_color,corner_radius,image_data");
}

VALUE clayrb_to_ruby_Clay_ImageRenderData(const Clay_ImageRenderData *in) {
    VALUE h = rb_hash_new_capa(3);
    rb_hash_aset(h, clayrb_sym_background_color, clayrb_to_ruby_Clay_Color(&in->backgroundColor));
    rb_hash_aset(h, clayrb_sym_corner_radius, clayrb_to_ruby_Clay_CornerRadius(&in->cornerRadius));
    rb_hash_aset(h, clayrb_sym_image_data, clayrb_ptr_to_ruby(in->imageData));
    return h;
}

void clayrb_from_ruby_Clay_CustomRenderData(VALUE v, Clay_CustomRenderData *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_CustomRenderData);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_CustomRenderData");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_background_color, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Color(f0, &out->backgroundColor); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_corner_radius, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_CornerRadius(f0, &out->cornerRadius); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_custom_data, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->customData = clayrb_ptr_from_ruby(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_CustomRenderData", "background_color,corner_radius,custom_data");
}

VALUE clayrb_to_ruby_Clay_CustomRenderData(const Clay_CustomRenderData *in) {
    VALUE h = rb_hash_new_capa(3);
    rb_hash_aset(h, clayrb_sym_background_color, clayrb_to_ruby_Clay_Color(&in->backgroundColor));
    rb_hash_aset(h, clayrb_sym_corner_radius, clayrb_to_ruby_Clay_CornerRadius(&in->cornerRadius));
    rb_hash_aset(h, clayrb_sym_custom_data, clayrb_ptr_to_ruby(in->customData));
    return h;
}

void clayrb_from_ruby_Clay_ClipRenderData(VALUE v, Clay_ClipRenderData *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_ClipRenderData);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_ClipRenderData");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_horizontal, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->horizontal = RTEST(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_vertical, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->vertical = RTEST(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_ClipRenderData", "horizontal,vertical");
}

VALUE clayrb_to_ruby_Clay_ClipRenderData(const Clay_ClipRenderData *in) {
    VALUE h = rb_hash_new_capa(2);
    rb_hash_aset(h, clayrb_sym_horizontal, (in->horizontal ? Qtrue : Qfalse));
    rb_hash_aset(h, clayrb_sym_vertical, (in->vertical ? Qtrue : Qfalse));
    return h;
}

void clayrb_from_ruby_Clay_BorderRenderData(VALUE v, Clay_BorderRenderData *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_BorderRenderData);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_BorderRenderData");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_color, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Color(f0, &out->color); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_corner_radius, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_CornerRadius(f0, &out->cornerRadius); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_width, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_BorderWidth(f0, &out->width); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_BorderRenderData", "color,corner_radius,width");
}

VALUE clayrb_to_ruby_Clay_BorderRenderData(const Clay_BorderRenderData *in) {
    VALUE h = rb_hash_new_capa(3);
    rb_hash_aset(h, clayrb_sym_color, clayrb_to_ruby_Clay_Color(&in->color));
    rb_hash_aset(h, clayrb_sym_corner_radius, clayrb_to_ruby_Clay_CornerRadius(&in->cornerRadius));
    rb_hash_aset(h, clayrb_sym_width, clayrb_to_ruby_Clay_BorderWidth(&in->width));
    return h;
}

void clayrb_from_ruby_Clay_RenderData(VALUE v, Clay_RenderData *out) {
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_RenderData");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_rectangle, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_RectangleRenderData(f0, &out->rectangle); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_text, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_TextRenderData(f0, &out->text); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_image, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_ImageRenderData(f0, &out->image); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_custom, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_CustomRenderData(f0, &out->custom); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_border, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_BorderRenderData(f0, &out->border); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_clip, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_ClipRenderData(f0, &out->clip); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_RenderData", "rectangle,text,image,custom,border,clip");
}

void clayrb_from_ruby_Clay_ScrollContainerData(VALUE v, Clay_ScrollContainerData *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_ScrollContainerData);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_ScrollContainerData");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_scroll_container_dimensions, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Dimensions(f0, &out->scrollContainerDimensions); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_content_dimensions, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Dimensions(f0, &out->contentDimensions); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_config, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_ClipElementConfig(f0, &out->config); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_found, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->found = RTEST(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_ScrollContainerData", "scroll_container_dimensions,content_dimensions,config,found");
}

VALUE clayrb_to_ruby_Clay_ScrollContainerData(const Clay_ScrollContainerData *in) {
    VALUE h = rb_hash_new_capa(5);
    rb_hash_aset(h, clayrb_sym_scroll_position, (in->scrollPosition ? clayrb_to_ruby_Clay_Vector2(in->scrollPosition) : Qnil));
    rb_hash_aset(h, clayrb_sym_scroll_container_dimensions, clayrb_to_ruby_Clay_Dimensions(&in->scrollContainerDimensions));
    rb_hash_aset(h, clayrb_sym_content_dimensions, clayrb_to_ruby_Clay_Dimensions(&in->contentDimensions));
    rb_hash_aset(h, clayrb_sym_config, clayrb_to_ruby_Clay_ClipElementConfig(&in->config));
    rb_hash_aset(h, clayrb_sym_found, (in->found ? Qtrue : Qfalse));
    return h;
}

void clayrb_from_ruby_Clay_ElementData(VALUE v, Clay_ElementData *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_ElementData);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_ElementData");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_bounding_box, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_BoundingBox(f0, &out->boundingBox); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_found, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->found = RTEST(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_ElementData", "bounding_box,found");
}

VALUE clayrb_to_ruby_Clay_ElementData(const Clay_ElementData *in) {
    VALUE h = rb_hash_new_capa(2);
    rb_hash_aset(h, clayrb_sym_bounding_box, clayrb_to_ruby_Clay_BoundingBox(&in->boundingBox));
    rb_hash_aset(h, clayrb_sym_found, (in->found ? Qtrue : Qfalse));
    return h;
}

void clayrb_from_ruby_Clay_RenderCommand(VALUE v, Clay_RenderCommand *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_RenderCommand);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_RenderCommand");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_bounding_box, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_BoundingBox(f0, &out->boundingBox); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_render_data, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_RenderData(f0, &out->renderData); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_user_data, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->userData = clayrb_ptr_from_ruby(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_id, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->id = (uint32_t)clayrb_num_to_ull(f0, 4294967295ULL, "Clay_RenderCommand.id"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_z_index, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->zIndex = (int16_t)clayrb_num_to_ll(f0, -32768LL, 32767LL, "Clay_RenderCommand.zIndex"); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_command_type, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->commandType = (Clay_RenderCommandType)clayrb_enum_from_ruby_Clay_RenderCommandType(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_RenderCommand", "bounding_box,render_data,user_data,id,z_index,command_type");
}

VALUE clayrb_to_ruby_Clay_RenderCommand(const Clay_RenderCommand *in) {
    VALUE h = rb_hash_new_capa(6);
    rb_hash_aset(h, clayrb_sym_bounding_box, clayrb_to_ruby_Clay_BoundingBox(&in->boundingBox));
    {
        VALUE u;
        switch (in->commandType) {
            case CLAY_RENDER_COMMAND_TYPE_RECTANGLE: u = clayrb_union_member(clayrb_sym_rectangle, clayrb_to_ruby_Clay_RectangleRenderData(&in->renderData.rectangle)); break;
            case CLAY_RENDER_COMMAND_TYPE_BORDER: u = clayrb_union_member(clayrb_sym_border, clayrb_to_ruby_Clay_BorderRenderData(&in->renderData.border)); break;
            case CLAY_RENDER_COMMAND_TYPE_TEXT: u = clayrb_union_member(clayrb_sym_text, clayrb_to_ruby_Clay_TextRenderData(&in->renderData.text)); break;
            case CLAY_RENDER_COMMAND_TYPE_IMAGE: u = clayrb_union_member(clayrb_sym_image, clayrb_to_ruby_Clay_ImageRenderData(&in->renderData.image)); break;
            case CLAY_RENDER_COMMAND_TYPE_SCISSOR_START: u = clayrb_union_member(clayrb_sym_clip, clayrb_to_ruby_Clay_ClipRenderData(&in->renderData.clip)); break;
            case CLAY_RENDER_COMMAND_TYPE_SCISSOR_END: u = clayrb_union_member(clayrb_sym_clip, clayrb_to_ruby_Clay_ClipRenderData(&in->renderData.clip)); break;
            case CLAY_RENDER_COMMAND_TYPE_CUSTOM: u = clayrb_union_member(clayrb_sym_custom, clayrb_to_ruby_Clay_CustomRenderData(&in->renderData.custom)); break;
            default: u = Qnil; break;
        }
        rb_hash_aset(h, clayrb_sym_render_data, u);
    }
    rb_hash_aset(h, clayrb_sym_user_data, clayrb_ptr_to_ruby(in->userData));
    rb_hash_aset(h, clayrb_sym_id, ULL2NUM((unsigned long long)in->id));
    rb_hash_aset(h, clayrb_sym_z_index, LL2NUM((long long)in->zIndex));
    rb_hash_aset(h, clayrb_sym_command_type, clayrb_enum_to_ruby_Clay_RenderCommandType((int)in->commandType));
    return h;
}

void clayrb_from_ruby_Clay_PointerData(VALUE v, Clay_PointerData *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_PointerData);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_PointerData");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_position, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Vector2(f0, &out->position); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_state, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->state = (Clay_PointerDataInteractionState)clayrb_enum_from_ruby_Clay_PointerDataInteractionState(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_PointerData", "position,state");
}

VALUE clayrb_to_ruby_Clay_PointerData(const Clay_PointerData *in) {
    VALUE h = rb_hash_new_capa(2);
    rb_hash_aset(h, clayrb_sym_position, clayrb_to_ruby_Clay_Vector2(&in->position));
    rb_hash_aset(h, clayrb_sym_state, clayrb_enum_to_ruby_Clay_PointerDataInteractionState((int)in->state));
    return h;
}

void clayrb_from_ruby_Clay_ElementDeclaration(VALUE v, Clay_ElementDeclaration *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_ElementDeclaration);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_ElementDeclaration");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_id, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_ElementId(f0, &out->id); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_layout, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_LayoutConfig(f0, &out->layout); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_background_color, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_Color(f0, &out->backgroundColor); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_corner_radius, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_CornerRadius(f0, &out->cornerRadius); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_aspect_ratio, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_AspectRatioElementConfig(f0, &out->aspectRatio); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_image, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_ImageElementConfig(f0, &out->image); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_floating, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_FloatingElementConfig(f0, &out->floating); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_custom, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_CustomElementConfig(f0, &out->custom); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_clip, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_ClipElementConfig(f0, &out->clip); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_border, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { clayrb_from_ruby_Clay_BorderElementConfig(f0, &out->border); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_user_data, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->userData = clayrb_ptr_from_ruby(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_ElementDeclaration", "id,layout,background_color,corner_radius,aspect_ratio,image,floating,custom,clip,border,user_data");
}

VALUE clayrb_to_ruby_Clay_ElementDeclaration(const Clay_ElementDeclaration *in) {
    VALUE h = rb_hash_new_capa(11);
    rb_hash_aset(h, clayrb_sym_id, clayrb_to_ruby_Clay_ElementId(&in->id));
    rb_hash_aset(h, clayrb_sym_layout, clayrb_to_ruby_Clay_LayoutConfig(&in->layout));
    rb_hash_aset(h, clayrb_sym_background_color, clayrb_to_ruby_Clay_Color(&in->backgroundColor));
    rb_hash_aset(h, clayrb_sym_corner_radius, clayrb_to_ruby_Clay_CornerRadius(&in->cornerRadius));
    rb_hash_aset(h, clayrb_sym_aspect_ratio, clayrb_to_ruby_Clay_AspectRatioElementConfig(&in->aspectRatio));
    rb_hash_aset(h, clayrb_sym_image, clayrb_to_ruby_Clay_ImageElementConfig(&in->image));
    rb_hash_aset(h, clayrb_sym_floating, clayrb_to_ruby_Clay_FloatingElementConfig(&in->floating));
    rb_hash_aset(h, clayrb_sym_custom, clayrb_to_ruby_Clay_CustomElementConfig(&in->custom));
    rb_hash_aset(h, clayrb_sym_clip, clayrb_to_ruby_Clay_ClipElementConfig(&in->clip));
    rb_hash_aset(h, clayrb_sym_border, clayrb_to_ruby_Clay_BorderElementConfig(&in->border));
    rb_hash_aset(h, clayrb_sym_user_data, clayrb_ptr_to_ruby(in->userData));
    return h;
}

void clayrb_from_ruby_Clay_ErrorData(VALUE v, Clay_ErrorData *out) {
    if (RB_TYPE_P(v, T_DATA)) {
        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_Clay_ErrorData);
        memcpy(out, pre, sizeof(*out));
        return;
    }
    if (!RB_TYPE_P(v, T_HASH)) clayrb_raise_type(v, "Clay_ErrorData");
    long matched0 = 0;
    VALUE f0;
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_error_type, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->errorType = (Clay_ErrorType)clayrb_enum_from_ruby_Clay_ErrorType(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_error_text, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->errorText = clayrb_string_from_ruby(f0); }
    }
    if ((f0 = rb_hash_lookup2(v, clayrb_sym_user_data, Qundef)) != Qundef) {
        matched0++;
        if (!NIL_P(f0)) { out->userData = clayrb_ptr_from_ruby(f0); }
    }
    if (matched0 != (long)RHASH_SIZE(v)) clayrb_raise_unknown_keys(v, "Clay_ErrorData", "error_type,error_text,user_data");
}

VALUE clayrb_to_ruby_Clay_ErrorData(const Clay_ErrorData *in) {
    VALUE h = rb_hash_new_capa(3);
    rb_hash_aset(h, clayrb_sym_error_type, clayrb_enum_to_ruby_Clay_ErrorType((int)in->errorType));
    rb_hash_aset(h, clayrb_sym_error_text, clayrb_string_to_ruby(in->errorText));
    rb_hash_aset(h, clayrb_sym_user_data, clayrb_ptr_to_ruby(in->userData));
    return h;
}

static VALUE clayrb_fn_min_memory_size(VALUE self) {
    (void)self;
    uint32_t r = Clay_MinMemorySize();
    clayrb_after_call();
    return ULL2NUM((unsigned long long)r);
}

static VALUE clayrb_fn_set_pointer_state(VALUE self, VALUE a0, VALUE a1) {
    (void)self;
    clayrb_require_no_layout();
    Clay_Vector2 p0;
    memset(&p0, 0, sizeof(p0));
    clayrb_from_ruby_Clay_Vector2(a0, &p0);
    bool p1;
    memset(&p1, 0, sizeof(p1));
    p1 = RTEST(a1);
    Clay_SetPointerState(p0, p1);
    clayrb_after_call();
    return Qnil;
}

static VALUE clayrb_fn_update_scroll_containers(VALUE self, VALUE a0, VALUE a1, VALUE a2) {
    (void)self;
    clayrb_require_no_layout();
    bool p0;
    memset(&p0, 0, sizeof(p0));
    p0 = RTEST(a0);
    Clay_Vector2 p1;
    memset(&p1, 0, sizeof(p1));
    clayrb_from_ruby_Clay_Vector2(a1, &p1);
    float p2;
    memset(&p2, 0, sizeof(p2));
    p2 = (float)NUM2DBL(a2);
    Clay_UpdateScrollContainers(p0, p1, p2);
    clayrb_after_scroll_update();
    clayrb_after_call();
    return Qnil;
}

static VALUE clayrb_fn_get_scroll_offset(VALUE self) {
    (void)self;
    clayrb_require_layout();
    Clay_Vector2 r = Clay_GetScrollOffset();
    clayrb_after_call();
    return clayrb_to_ruby_Clay_Vector2(&r);
}

static VALUE clayrb_fn_set_layout_dimensions(VALUE self, VALUE a0) {
    (void)self;
    clayrb_require_no_layout();
    Clay_Dimensions p0;
    memset(&p0, 0, sizeof(p0));
    clayrb_from_ruby_Clay_Dimensions(a0, &p0);
    Clay_SetLayoutDimensions(p0);
    clayrb_after_call();
    return Qnil;
}

static VALUE clayrb_fn_get_element_id(VALUE self, VALUE a0) {
    (void)self;
    clayrb_require_context();
    Clay_String p0;
    memset(&p0, 0, sizeof(p0));
    p0 = clayrb_string_from_ruby(a0);
    Clay_ElementId r = Clay_GetElementId(p0);
    clayrb_after_call();
    return clayrb_to_ruby_Clay_ElementId(&r);
}

static VALUE clayrb_fn_get_element_id_with_index(VALUE self, VALUE a0, VALUE a1) {
    (void)self;
    clayrb_require_context();
    Clay_String p0;
    memset(&p0, 0, sizeof(p0));
    p0 = clayrb_string_from_ruby(a0);
    uint32_t p1;
    memset(&p1, 0, sizeof(p1));
    p1 = (uint32_t)clayrb_num_to_ull(a1, 4294967295ULL, "get_element_id_with_index(index)");
    Clay_ElementId r = Clay_GetElementIdWithIndex(p0, p1);
    clayrb_after_call();
    return clayrb_to_ruby_Clay_ElementId(&r);
}

static VALUE clayrb_fn_get_element_data(VALUE self, VALUE a0) {
    (void)self;
    clayrb_require_context();
    Clay_ElementId p0;
    memset(&p0, 0, sizeof(p0));
    clayrb_from_ruby_Clay_ElementId(a0, &p0);
    Clay_ElementData r = Clay_GetElementData(p0);
    clayrb_after_call();
    return clayrb_to_ruby_Clay_ElementData(&r);
}

static VALUE clayrb_fn_hovered(VALUE self) {
    (void)self;
    clayrb_require_layout();
    bool r = Clay_Hovered();
    clayrb_after_call();
    return (r ? Qtrue : Qfalse);
}

static VALUE clayrb_fn_pointer_over(VALUE self, VALUE a0) {
    (void)self;
    clayrb_require_context();
    Clay_ElementId p0;
    memset(&p0, 0, sizeof(p0));
    clayrb_from_ruby_Clay_ElementId(a0, &p0);
    bool r = Clay_PointerOver(p0);
    clayrb_after_call();
    return (r ? Qtrue : Qfalse);
}

static VALUE clayrb_fn_get_scroll_container_data(VALUE self, VALUE a0) {
    (void)self;
    clayrb_require_no_layout();
    Clay_ElementId p0;
    memset(&p0, 0, sizeof(p0));
    clayrb_from_ruby_Clay_ElementId(a0, &p0);
    Clay_ScrollContainerData r = Clay_GetScrollContainerData(p0);
    clayrb_after_call();
    return clayrb_to_ruby_Clay_ScrollContainerData(&r);
}

static VALUE clayrb_fn_set_debug_mode_enabled(VALUE self, VALUE a0) {
    (void)self;
    clayrb_require_context();
    bool p0;
    memset(&p0, 0, sizeof(p0));
    p0 = RTEST(a0);
    Clay_SetDebugModeEnabled(p0);
    clayrb_after_call();
    return Qnil;
}

static VALUE clayrb_fn_is_debug_mode_enabled(VALUE self) {
    (void)self;
    clayrb_require_context();
    bool r = Clay_IsDebugModeEnabled();
    clayrb_after_call();
    return (r ? Qtrue : Qfalse);
}

static VALUE clayrb_fn_set_culling_enabled(VALUE self, VALUE a0) {
    (void)self;
    clayrb_require_context();
    bool p0;
    memset(&p0, 0, sizeof(p0));
    p0 = RTEST(a0);
    Clay_SetCullingEnabled(p0);
    clayrb_after_call();
    return Qnil;
}

static VALUE clayrb_fn_get_max_element_count(VALUE self) {
    (void)self;
    clayrb_require_context();
    int32_t r = Clay_GetMaxElementCount();
    clayrb_after_call();
    return LL2NUM((long long)r);
}

static VALUE clayrb_fn_get_max_measure_text_cache_word_count(VALUE self) {
    (void)self;
    clayrb_require_context();
    int32_t r = Clay_GetMaxMeasureTextCacheWordCount();
    clayrb_after_call();
    return LL2NUM((long long)r);
}

static VALUE clayrb_fn_reset_measure_text_cache(VALUE self) {
    (void)self;
    clayrb_require_no_layout();
    Clay_ResetMeasureTextCache();
    clayrb_after_call();
    return Qnil;
}

static VALUE clayrb_fn_open_element(VALUE self) {
    (void)self;
    clayrb_require_layout();
    clayrb_ensure_configured();
    Clay__OpenElement();
    clayrb_after_open_element();
    clayrb_after_call();
    return Qnil;
}

static VALUE clayrb_fn_configure_open_element(VALUE self, VALUE a0) {
    (void)self;
    clayrb_require_layout();
    Clay_ElementDeclaration p0;
    memset(&p0, 0, sizeof(p0));
    clayrb_from_ruby_Clay_ElementDeclaration(a0, &p0);
    clayrb_before_configure(&p0);
    Clay__ConfigureOpenElement(p0);
    clayrb_after_configure();
    clayrb_after_call();
    return Qnil;
}

static VALUE clayrb_fn_close_element(VALUE self) {
    (void)self;
    clayrb_require_layout();
    clayrb_before_close_element();
    Clay__CloseElement();
    clayrb_after_close_element();
    clayrb_after_call();
    return Qnil;
}

static VALUE clayrb_fn_hash_string(VALUE self, VALUE a0, VALUE a1, VALUE a2) {
    (void)self;
    clayrb_require_context();
    Clay_String p0;
    memset(&p0, 0, sizeof(p0));
    p0 = clayrb_string_from_ruby(a0);
    uint32_t p1;
    memset(&p1, 0, sizeof(p1));
    p1 = (uint32_t)clayrb_num_to_ull(a1, 4294967295ULL, "hash_string(offset)");
    uint32_t p2;
    memset(&p2, 0, sizeof(p2));
    p2 = (uint32_t)clayrb_num_to_ull(a2, 4294967295ULL, "hash_string(seed)");
    Clay_ElementId r = Clay__HashString(p0, p1, p2);
    clayrb_after_call();
    return clayrb_to_ruby_Clay_ElementId(&r);
}

static VALUE clayrb_fn_get_parent_element_id(VALUE self) {
    (void)self;
    clayrb_require_layout();
    uint32_t r = Clay__GetParentElementId();
    clayrb_after_call();
    return ULL2NUM((unsigned long long)r);
}

static void clayrb_from_ruby_any_Clay_Dimensions(VALUE v, void *out) { clayrb_from_ruby_Clay_Dimensions(v, (Clay_Dimensions *)out); }
static VALUE clayrb_to_ruby_any_Clay_Dimensions(const void *in) { return clayrb_to_ruby_Clay_Dimensions((const Clay_Dimensions *)in); }
static void clayrb_from_ruby_any_Clay_Vector2(VALUE v, void *out) { clayrb_from_ruby_Clay_Vector2(v, (Clay_Vector2 *)out); }
static VALUE clayrb_to_ruby_any_Clay_Vector2(const void *in) { return clayrb_to_ruby_Clay_Vector2((const Clay_Vector2 *)in); }
static void clayrb_from_ruby_any_Clay_Color(VALUE v, void *out) { clayrb_from_ruby_Clay_Color(v, (Clay_Color *)out); }
static VALUE clayrb_to_ruby_any_Clay_Color(const void *in) { return clayrb_to_ruby_Clay_Color((const Clay_Color *)in); }
static void clayrb_from_ruby_any_Clay_BoundingBox(VALUE v, void *out) { clayrb_from_ruby_Clay_BoundingBox(v, (Clay_BoundingBox *)out); }
static VALUE clayrb_to_ruby_any_Clay_BoundingBox(const void *in) { return clayrb_to_ruby_Clay_BoundingBox((const Clay_BoundingBox *)in); }
static void clayrb_from_ruby_any_Clay_ElementId(VALUE v, void *out) { clayrb_from_ruby_Clay_ElementId(v, (Clay_ElementId *)out); }
static VALUE clayrb_to_ruby_any_Clay_ElementId(const void *in) { return clayrb_to_ruby_Clay_ElementId((const Clay_ElementId *)in); }
static void clayrb_from_ruby_any_Clay_CornerRadius(VALUE v, void *out) { clayrb_from_ruby_Clay_CornerRadius(v, (Clay_CornerRadius *)out); }
static VALUE clayrb_to_ruby_any_Clay_CornerRadius(const void *in) { return clayrb_to_ruby_Clay_CornerRadius((const Clay_CornerRadius *)in); }
static void clayrb_from_ruby_any_Clay_ChildAlignment(VALUE v, void *out) { clayrb_from_ruby_Clay_ChildAlignment(v, (Clay_ChildAlignment *)out); }
static VALUE clayrb_to_ruby_any_Clay_ChildAlignment(const void *in) { return clayrb_to_ruby_Clay_ChildAlignment((const Clay_ChildAlignment *)in); }
static void clayrb_from_ruby_any_Clay_SizingMinMax(VALUE v, void *out) { clayrb_from_ruby_Clay_SizingMinMax(v, (Clay_SizingMinMax *)out); }
static VALUE clayrb_to_ruby_any_Clay_SizingMinMax(const void *in) { return clayrb_to_ruby_Clay_SizingMinMax((const Clay_SizingMinMax *)in); }
static void clayrb_from_ruby_any_Clay_SizingAxis(VALUE v, void *out) { clayrb_from_ruby_Clay_SizingAxis(v, (Clay_SizingAxis *)out); }
static VALUE clayrb_to_ruby_any_Clay_SizingAxis(const void *in) { return clayrb_to_ruby_Clay_SizingAxis((const Clay_SizingAxis *)in); }
static void clayrb_from_ruby_any_Clay_Sizing(VALUE v, void *out) { clayrb_from_ruby_Clay_Sizing(v, (Clay_Sizing *)out); }
static VALUE clayrb_to_ruby_any_Clay_Sizing(const void *in) { return clayrb_to_ruby_Clay_Sizing((const Clay_Sizing *)in); }
static void clayrb_from_ruby_any_Clay_Padding(VALUE v, void *out) { clayrb_from_ruby_Clay_Padding(v, (Clay_Padding *)out); }
static VALUE clayrb_to_ruby_any_Clay_Padding(const void *in) { return clayrb_to_ruby_Clay_Padding((const Clay_Padding *)in); }
static void clayrb_from_ruby_any_Clay_LayoutConfig(VALUE v, void *out) { clayrb_from_ruby_Clay_LayoutConfig(v, (Clay_LayoutConfig *)out); }
static VALUE clayrb_to_ruby_any_Clay_LayoutConfig(const void *in) { return clayrb_to_ruby_Clay_LayoutConfig((const Clay_LayoutConfig *)in); }
static void clayrb_from_ruby_any_Clay_TextElementConfig(VALUE v, void *out) { clayrb_from_ruby_Clay_TextElementConfig(v, (Clay_TextElementConfig *)out); }
static VALUE clayrb_to_ruby_any_Clay_TextElementConfig(const void *in) { return clayrb_to_ruby_Clay_TextElementConfig((const Clay_TextElementConfig *)in); }
static void clayrb_from_ruby_any_Clay_AspectRatioElementConfig(VALUE v, void *out) { clayrb_from_ruby_Clay_AspectRatioElementConfig(v, (Clay_AspectRatioElementConfig *)out); }
static VALUE clayrb_to_ruby_any_Clay_AspectRatioElementConfig(const void *in) { return clayrb_to_ruby_Clay_AspectRatioElementConfig((const Clay_AspectRatioElementConfig *)in); }
static void clayrb_from_ruby_any_Clay_ImageElementConfig(VALUE v, void *out) { clayrb_from_ruby_Clay_ImageElementConfig(v, (Clay_ImageElementConfig *)out); }
static VALUE clayrb_to_ruby_any_Clay_ImageElementConfig(const void *in) { return clayrb_to_ruby_Clay_ImageElementConfig((const Clay_ImageElementConfig *)in); }
static void clayrb_from_ruby_any_Clay_FloatingAttachPoints(VALUE v, void *out) { clayrb_from_ruby_Clay_FloatingAttachPoints(v, (Clay_FloatingAttachPoints *)out); }
static VALUE clayrb_to_ruby_any_Clay_FloatingAttachPoints(const void *in) { return clayrb_to_ruby_Clay_FloatingAttachPoints((const Clay_FloatingAttachPoints *)in); }
static void clayrb_from_ruby_any_Clay_FloatingElementConfig(VALUE v, void *out) { clayrb_from_ruby_Clay_FloatingElementConfig(v, (Clay_FloatingElementConfig *)out); }
static VALUE clayrb_to_ruby_any_Clay_FloatingElementConfig(const void *in) { return clayrb_to_ruby_Clay_FloatingElementConfig((const Clay_FloatingElementConfig *)in); }
static void clayrb_from_ruby_any_Clay_CustomElementConfig(VALUE v, void *out) { clayrb_from_ruby_Clay_CustomElementConfig(v, (Clay_CustomElementConfig *)out); }
static VALUE clayrb_to_ruby_any_Clay_CustomElementConfig(const void *in) { return clayrb_to_ruby_Clay_CustomElementConfig((const Clay_CustomElementConfig *)in); }
static void clayrb_from_ruby_any_Clay_ClipElementConfig(VALUE v, void *out) { clayrb_from_ruby_Clay_ClipElementConfig(v, (Clay_ClipElementConfig *)out); }
static VALUE clayrb_to_ruby_any_Clay_ClipElementConfig(const void *in) { return clayrb_to_ruby_Clay_ClipElementConfig((const Clay_ClipElementConfig *)in); }
static void clayrb_from_ruby_any_Clay_BorderWidth(VALUE v, void *out) { clayrb_from_ruby_Clay_BorderWidth(v, (Clay_BorderWidth *)out); }
static VALUE clayrb_to_ruby_any_Clay_BorderWidth(const void *in) { return clayrb_to_ruby_Clay_BorderWidth((const Clay_BorderWidth *)in); }
static void clayrb_from_ruby_any_Clay_BorderElementConfig(VALUE v, void *out) { clayrb_from_ruby_Clay_BorderElementConfig(v, (Clay_BorderElementConfig *)out); }
static VALUE clayrb_to_ruby_any_Clay_BorderElementConfig(const void *in) { return clayrb_to_ruby_Clay_BorderElementConfig((const Clay_BorderElementConfig *)in); }
static void clayrb_from_ruby_any_Clay_TextRenderData(VALUE v, void *out) { clayrb_from_ruby_Clay_TextRenderData(v, (Clay_TextRenderData *)out); }
static VALUE clayrb_to_ruby_any_Clay_TextRenderData(const void *in) { return clayrb_to_ruby_Clay_TextRenderData((const Clay_TextRenderData *)in); }
static void clayrb_from_ruby_any_Clay_RectangleRenderData(VALUE v, void *out) { clayrb_from_ruby_Clay_RectangleRenderData(v, (Clay_RectangleRenderData *)out); }
static VALUE clayrb_to_ruby_any_Clay_RectangleRenderData(const void *in) { return clayrb_to_ruby_Clay_RectangleRenderData((const Clay_RectangleRenderData *)in); }
static void clayrb_from_ruby_any_Clay_ImageRenderData(VALUE v, void *out) { clayrb_from_ruby_Clay_ImageRenderData(v, (Clay_ImageRenderData *)out); }
static VALUE clayrb_to_ruby_any_Clay_ImageRenderData(const void *in) { return clayrb_to_ruby_Clay_ImageRenderData((const Clay_ImageRenderData *)in); }
static void clayrb_from_ruby_any_Clay_CustomRenderData(VALUE v, void *out) { clayrb_from_ruby_Clay_CustomRenderData(v, (Clay_CustomRenderData *)out); }
static VALUE clayrb_to_ruby_any_Clay_CustomRenderData(const void *in) { return clayrb_to_ruby_Clay_CustomRenderData((const Clay_CustomRenderData *)in); }
static void clayrb_from_ruby_any_Clay_ClipRenderData(VALUE v, void *out) { clayrb_from_ruby_Clay_ClipRenderData(v, (Clay_ClipRenderData *)out); }
static VALUE clayrb_to_ruby_any_Clay_ClipRenderData(const void *in) { return clayrb_to_ruby_Clay_ClipRenderData((const Clay_ClipRenderData *)in); }
static void clayrb_from_ruby_any_Clay_BorderRenderData(VALUE v, void *out) { clayrb_from_ruby_Clay_BorderRenderData(v, (Clay_BorderRenderData *)out); }
static VALUE clayrb_to_ruby_any_Clay_BorderRenderData(const void *in) { return clayrb_to_ruby_Clay_BorderRenderData((const Clay_BorderRenderData *)in); }
static void clayrb_from_ruby_any_Clay_ScrollContainerData(VALUE v, void *out) { clayrb_from_ruby_Clay_ScrollContainerData(v, (Clay_ScrollContainerData *)out); }
static VALUE clayrb_to_ruby_any_Clay_ScrollContainerData(const void *in) { return clayrb_to_ruby_Clay_ScrollContainerData((const Clay_ScrollContainerData *)in); }
static void clayrb_from_ruby_any_Clay_ElementData(VALUE v, void *out) { clayrb_from_ruby_Clay_ElementData(v, (Clay_ElementData *)out); }
static VALUE clayrb_to_ruby_any_Clay_ElementData(const void *in) { return clayrb_to_ruby_Clay_ElementData((const Clay_ElementData *)in); }
static void clayrb_from_ruby_any_Clay_RenderCommand(VALUE v, void *out) { clayrb_from_ruby_Clay_RenderCommand(v, (Clay_RenderCommand *)out); }
static VALUE clayrb_to_ruby_any_Clay_RenderCommand(const void *in) { return clayrb_to_ruby_Clay_RenderCommand((const Clay_RenderCommand *)in); }
static void clayrb_from_ruby_any_Clay_PointerData(VALUE v, void *out) { clayrb_from_ruby_Clay_PointerData(v, (Clay_PointerData *)out); }
static VALUE clayrb_to_ruby_any_Clay_PointerData(const void *in) { return clayrb_to_ruby_Clay_PointerData((const Clay_PointerData *)in); }
static void clayrb_from_ruby_any_Clay_ElementDeclaration(VALUE v, void *out) { clayrb_from_ruby_Clay_ElementDeclaration(v, (Clay_ElementDeclaration *)out); }
static VALUE clayrb_to_ruby_any_Clay_ElementDeclaration(const void *in) { return clayrb_to_ruby_Clay_ElementDeclaration((const Clay_ElementDeclaration *)in); }
static void clayrb_from_ruby_any_Clay_ErrorData(VALUE v, void *out) { clayrb_from_ruby_Clay_ErrorData(v, (Clay_ErrorData *)out); }
static VALUE clayrb_to_ruby_any_Clay_ErrorData(const void *in) { return clayrb_to_ruby_Clay_ErrorData((const Clay_ErrorData *)in); }

const clayrb_record_info clayrb_records[] = {
    { "Dimensions", sizeof(Clay_Dimensions), clayrb_from_ruby_any_Clay_Dimensions, clayrb_to_ruby_any_Clay_Dimensions, 0 },
    { "Vector2", sizeof(Clay_Vector2), clayrb_from_ruby_any_Clay_Vector2, clayrb_to_ruby_any_Clay_Vector2, 0 },
    { "Color", sizeof(Clay_Color), clayrb_from_ruby_any_Clay_Color, clayrb_to_ruby_any_Clay_Color, 0 },
    { "BoundingBox", sizeof(Clay_BoundingBox), clayrb_from_ruby_any_Clay_BoundingBox, clayrb_to_ruby_any_Clay_BoundingBox, 0 },
    { "ElementId", sizeof(Clay_ElementId), clayrb_from_ruby_any_Clay_ElementId, clayrb_to_ruby_any_Clay_ElementId, 1 },
    { "CornerRadius", sizeof(Clay_CornerRadius), clayrb_from_ruby_any_Clay_CornerRadius, clayrb_to_ruby_any_Clay_CornerRadius, 0 },
    { "ChildAlignment", sizeof(Clay_ChildAlignment), clayrb_from_ruby_any_Clay_ChildAlignment, clayrb_to_ruby_any_Clay_ChildAlignment, 0 },
    { "SizingMinMax", sizeof(Clay_SizingMinMax), clayrb_from_ruby_any_Clay_SizingMinMax, clayrb_to_ruby_any_Clay_SizingMinMax, 0 },
    { "SizingAxis", sizeof(Clay_SizingAxis), clayrb_from_ruby_any_Clay_SizingAxis, clayrb_to_ruby_any_Clay_SizingAxis, 0 },
    { "Sizing", sizeof(Clay_Sizing), clayrb_from_ruby_any_Clay_Sizing, clayrb_to_ruby_any_Clay_Sizing, 0 },
    { "Padding", sizeof(Clay_Padding), clayrb_from_ruby_any_Clay_Padding, clayrb_to_ruby_any_Clay_Padding, 0 },
    { "LayoutConfig", sizeof(Clay_LayoutConfig), clayrb_from_ruby_any_Clay_LayoutConfig, clayrb_to_ruby_any_Clay_LayoutConfig, 0 },
    { "TextElementConfig", sizeof(Clay_TextElementConfig), clayrb_from_ruby_any_Clay_TextElementConfig, clayrb_to_ruby_any_Clay_TextElementConfig, 1 },
    { "AspectRatioElementConfig", sizeof(Clay_AspectRatioElementConfig), clayrb_from_ruby_any_Clay_AspectRatioElementConfig, clayrb_to_ruby_any_Clay_AspectRatioElementConfig, 0 },
    { "ImageElementConfig", sizeof(Clay_ImageElementConfig), clayrb_from_ruby_any_Clay_ImageElementConfig, clayrb_to_ruby_any_Clay_ImageElementConfig, 1 },
    { "FloatingAttachPoints", sizeof(Clay_FloatingAttachPoints), clayrb_from_ruby_any_Clay_FloatingAttachPoints, clayrb_to_ruby_any_Clay_FloatingAttachPoints, 0 },
    { "FloatingElementConfig", sizeof(Clay_FloatingElementConfig), clayrb_from_ruby_any_Clay_FloatingElementConfig, clayrb_to_ruby_any_Clay_FloatingElementConfig, 0 },
    { "CustomElementConfig", sizeof(Clay_CustomElementConfig), clayrb_from_ruby_any_Clay_CustomElementConfig, clayrb_to_ruby_any_Clay_CustomElementConfig, 1 },
    { "ClipElementConfig", sizeof(Clay_ClipElementConfig), clayrb_from_ruby_any_Clay_ClipElementConfig, clayrb_to_ruby_any_Clay_ClipElementConfig, 0 },
    { "BorderWidth", sizeof(Clay_BorderWidth), clayrb_from_ruby_any_Clay_BorderWidth, clayrb_to_ruby_any_Clay_BorderWidth, 0 },
    { "BorderElementConfig", sizeof(Clay_BorderElementConfig), clayrb_from_ruby_any_Clay_BorderElementConfig, clayrb_to_ruby_any_Clay_BorderElementConfig, 0 },
    { "TextRenderData", sizeof(Clay_TextRenderData), clayrb_from_ruby_any_Clay_TextRenderData, clayrb_to_ruby_any_Clay_TextRenderData, 0 },
    { "RectangleRenderData", sizeof(Clay_RectangleRenderData), clayrb_from_ruby_any_Clay_RectangleRenderData, clayrb_to_ruby_any_Clay_RectangleRenderData, 0 },
    { "ImageRenderData", sizeof(Clay_ImageRenderData), clayrb_from_ruby_any_Clay_ImageRenderData, clayrb_to_ruby_any_Clay_ImageRenderData, 1 },
    { "CustomRenderData", sizeof(Clay_CustomRenderData), clayrb_from_ruby_any_Clay_CustomRenderData, clayrb_to_ruby_any_Clay_CustomRenderData, 1 },
    { "ClipRenderData", sizeof(Clay_ClipRenderData), clayrb_from_ruby_any_Clay_ClipRenderData, clayrb_to_ruby_any_Clay_ClipRenderData, 0 },
    { "BorderRenderData", sizeof(Clay_BorderRenderData), clayrb_from_ruby_any_Clay_BorderRenderData, clayrb_to_ruby_any_Clay_BorderRenderData, 0 },
    { "ScrollContainerData", sizeof(Clay_ScrollContainerData), clayrb_from_ruby_any_Clay_ScrollContainerData, clayrb_to_ruby_any_Clay_ScrollContainerData, 0 },
    { "ElementData", sizeof(Clay_ElementData), clayrb_from_ruby_any_Clay_ElementData, clayrb_to_ruby_any_Clay_ElementData, 0 },
    { "RenderCommand", sizeof(Clay_RenderCommand), clayrb_from_ruby_any_Clay_RenderCommand, clayrb_to_ruby_any_Clay_RenderCommand, 1 },
    { "PointerData", sizeof(Clay_PointerData), clayrb_from_ruby_any_Clay_PointerData, clayrb_to_ruby_any_Clay_PointerData, 0 },
    { "ElementDeclaration", sizeof(Clay_ElementDeclaration), clayrb_from_ruby_any_Clay_ElementDeclaration, clayrb_to_ruby_any_Clay_ElementDeclaration, 1 },
    { "ErrorData", sizeof(Clay_ErrorData), clayrb_from_ruby_any_Clay_ErrorData, clayrb_to_ruby_any_Clay_ErrorData, 1 },
};
const int clayrb_record_count = 33;

void clayrb_generated_init(VALUE mCore, VALUE mRaw) {
    clayrb_sym_a = ID2SYM(rb_intern("a"));
    clayrb_sym_arena_capacity_exceeded = ID2SYM(rb_intern("arena_capacity_exceeded"));
    clayrb_sym_aspect_ratio = ID2SYM(rb_intern("aspect_ratio"));
    clayrb_sym_attach_points = ID2SYM(rb_intern("attach_points"));
    clayrb_sym_attach_to = ID2SYM(rb_intern("attach_to"));
    clayrb_sym_attached_parent = ID2SYM(rb_intern("attached_parent"));
    clayrb_sym_b = ID2SYM(rb_intern("b"));
    clayrb_sym_background_color = ID2SYM(rb_intern("background_color"));
    clayrb_sym_base_id = ID2SYM(rb_intern("base_id"));
    clayrb_sym_between_children = ID2SYM(rb_intern("between_children"));
    clayrb_sym_border = ID2SYM(rb_intern("border"));
    clayrb_sym_bottom = ID2SYM(rb_intern("bottom"));
    clayrb_sym_bottom_left = ID2SYM(rb_intern("bottom_left"));
    clayrb_sym_bottom_right = ID2SYM(rb_intern("bottom_right"));
    clayrb_sym_bounding_box = ID2SYM(rb_intern("bounding_box"));
    clayrb_sym_capture = ID2SYM(rb_intern("capture"));
    clayrb_sym_center = ID2SYM(rb_intern("center"));
    clayrb_sym_center_bottom = ID2SYM(rb_intern("center_bottom"));
    clayrb_sym_center_center = ID2SYM(rb_intern("center_center"));
    clayrb_sym_center_top = ID2SYM(rb_intern("center_top"));
    clayrb_sym_child_alignment = ID2SYM(rb_intern("child_alignment"));
    clayrb_sym_child_gap = ID2SYM(rb_intern("child_gap"));
    clayrb_sym_child_offset = ID2SYM(rb_intern("child_offset"));
    clayrb_sym_clip = ID2SYM(rb_intern("clip"));
    clayrb_sym_clip_to = ID2SYM(rb_intern("clip_to"));
    clayrb_sym_color = ID2SYM(rb_intern("color"));
    clayrb_sym_command_type = ID2SYM(rb_intern("command_type"));
    clayrb_sym_config = ID2SYM(rb_intern("config"));
    clayrb_sym_content_dimensions = ID2SYM(rb_intern("content_dimensions"));
    clayrb_sym_corner_radius = ID2SYM(rb_intern("corner_radius"));
    clayrb_sym_custom = ID2SYM(rb_intern("custom"));
    clayrb_sym_custom_data = ID2SYM(rb_intern("custom_data"));
    clayrb_sym_duplicate_id = ID2SYM(rb_intern("duplicate_id"));
    clayrb_sym_element = ID2SYM(rb_intern("element"));
    clayrb_sym_element_with_id = ID2SYM(rb_intern("element_with_id"));
    clayrb_sym_elements_capacity_exceeded = ID2SYM(rb_intern("elements_capacity_exceeded"));
    clayrb_sym_error_text = ID2SYM(rb_intern("error_text"));
    clayrb_sym_error_type = ID2SYM(rb_intern("error_type"));
    clayrb_sym_expand = ID2SYM(rb_intern("expand"));
    clayrb_sym_fit = ID2SYM(rb_intern("fit"));
    clayrb_sym_fixed = ID2SYM(rb_intern("fixed"));
    clayrb_sym_floating = ID2SYM(rb_intern("floating"));
    clayrb_sym_floating_container_parent_not_found = ID2SYM(rb_intern("floating_container_parent_not_found"));
    clayrb_sym_font_id = ID2SYM(rb_intern("font_id"));
    clayrb_sym_font_size = ID2SYM(rb_intern("font_size"));
    clayrb_sym_found = ID2SYM(rb_intern("found"));
    clayrb_sym_g = ID2SYM(rb_intern("g"));
    clayrb_sym_grow = ID2SYM(rb_intern("grow"));
    clayrb_sym_height = ID2SYM(rb_intern("height"));
    clayrb_sym_horizontal = ID2SYM(rb_intern("horizontal"));
    clayrb_sym_id = ID2SYM(rb_intern("id"));
    clayrb_sym_image = ID2SYM(rb_intern("image"));
    clayrb_sym_image_data = ID2SYM(rb_intern("image_data"));
    clayrb_sym_internal_error = ID2SYM(rb_intern("internal_error"));
    clayrb_sym_layout = ID2SYM(rb_intern("layout"));
    clayrb_sym_layout_direction = ID2SYM(rb_intern("layout_direction"));
    clayrb_sym_left = ID2SYM(rb_intern("left"));
    clayrb_sym_left_bottom = ID2SYM(rb_intern("left_bottom"));
    clayrb_sym_left_center = ID2SYM(rb_intern("left_center"));
    clayrb_sym_left_to_right = ID2SYM(rb_intern("left_to_right"));
    clayrb_sym_left_top = ID2SYM(rb_intern("left_top"));
    clayrb_sym_letter_spacing = ID2SYM(rb_intern("letter_spacing"));
    clayrb_sym_line_height = ID2SYM(rb_intern("line_height"));
    clayrb_sym_max = ID2SYM(rb_intern("max"));
    clayrb_sym_min = ID2SYM(rb_intern("min"));
    clayrb_sym_min_max = ID2SYM(rb_intern("min_max"));
    clayrb_sym_newlines = ID2SYM(rb_intern("newlines"));
    clayrb_sym_none = ID2SYM(rb_intern("none"));
    clayrb_sym_offset = ID2SYM(rb_intern("offset"));
    clayrb_sym_padding = ID2SYM(rb_intern("padding"));
    clayrb_sym_parent = ID2SYM(rb_intern("parent"));
    clayrb_sym_parent_id = ID2SYM(rb_intern("parent_id"));
    clayrb_sym_passthrough = ID2SYM(rb_intern("passthrough"));
    clayrb_sym_percent = ID2SYM(rb_intern("percent"));
    clayrb_sym_percentage_over_1 = ID2SYM(rb_intern("percentage_over_1"));
    clayrb_sym_pointer_capture_mode = ID2SYM(rb_intern("pointer_capture_mode"));
    clayrb_sym_position = ID2SYM(rb_intern("position"));
    clayrb_sym_pressed = ID2SYM(rb_intern("pressed"));
    clayrb_sym_pressed_this_frame = ID2SYM(rb_intern("pressed_this_frame"));
    clayrb_sym_r = ID2SYM(rb_intern("r"));
    clayrb_sym_rectangle = ID2SYM(rb_intern("rectangle"));
    clayrb_sym_released = ID2SYM(rb_intern("released"));
    clayrb_sym_released_this_frame = ID2SYM(rb_intern("released_this_frame"));
    clayrb_sym_render_data = ID2SYM(rb_intern("render_data"));
    clayrb_sym_right = ID2SYM(rb_intern("right"));
    clayrb_sym_right_bottom = ID2SYM(rb_intern("right_bottom"));
    clayrb_sym_right_center = ID2SYM(rb_intern("right_center"));
    clayrb_sym_right_top = ID2SYM(rb_intern("right_top"));
    clayrb_sym_root = ID2SYM(rb_intern("root"));
    clayrb_sym_scissor_end = ID2SYM(rb_intern("scissor_end"));
    clayrb_sym_scissor_start = ID2SYM(rb_intern("scissor_start"));
    clayrb_sym_scroll_container_dimensions = ID2SYM(rb_intern("scroll_container_dimensions"));
    clayrb_sym_scroll_position = ID2SYM(rb_intern("scroll_position"));
    clayrb_sym_size = ID2SYM(rb_intern("size"));
    clayrb_sym_sizing = ID2SYM(rb_intern("sizing"));
    clayrb_sym_state = ID2SYM(rb_intern("state"));
    clayrb_sym_string_contents = ID2SYM(rb_intern("string_contents"));
    clayrb_sym_string_id = ID2SYM(rb_intern("string_id"));
    clayrb_sym_text = ID2SYM(rb_intern("text"));
    clayrb_sym_text_alignment = ID2SYM(rb_intern("text_alignment"));
    clayrb_sym_text_color = ID2SYM(rb_intern("text_color"));
    clayrb_sym_text_measurement_capacity_exceeded = ID2SYM(rb_intern("text_measurement_capacity_exceeded"));
    clayrb_sym_text_measurement_function_not_provided = ID2SYM(rb_intern("text_measurement_function_not_provided"));
    clayrb_sym_top = ID2SYM(rb_intern("top"));
    clayrb_sym_top_left = ID2SYM(rb_intern("top_left"));
    clayrb_sym_top_right = ID2SYM(rb_intern("top_right"));
    clayrb_sym_top_to_bottom = ID2SYM(rb_intern("top_to_bottom"));
    clayrb_sym_type = ID2SYM(rb_intern("type"));
    clayrb_sym_user_data = ID2SYM(rb_intern("user_data"));
    clayrb_sym_vertical = ID2SYM(rb_intern("vertical"));
    clayrb_sym_width = ID2SYM(rb_intern("width"));
    clayrb_sym_words = ID2SYM(rb_intern("words"));
    clayrb_sym_wrap_mode = ID2SYM(rb_intern("wrap_mode"));
    clayrb_sym_x = ID2SYM(rb_intern("x"));
    clayrb_sym_y = ID2SYM(rb_intern("y"));
    clayrb_sym_z_index = ID2SYM(rb_intern("z_index"));

    {
        VALUE m = rb_define_module_under(mCore, "LayoutDirection");
        VALUE values = rb_hash_new();
        rb_define_const(m, "LEFT_TO_RIGHT", INT2NUM(CLAY_LEFT_TO_RIGHT));
        rb_hash_aset(values, clayrb_sym_left_to_right, INT2NUM(CLAY_LEFT_TO_RIGHT));
        rb_define_const(m, "TOP_TO_BOTTOM", INT2NUM(CLAY_TOP_TO_BOTTOM));
        rb_hash_aset(values, clayrb_sym_top_to_bottom, INT2NUM(CLAY_TOP_TO_BOTTOM));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "LayoutAlignmentX");
        VALUE values = rb_hash_new();
        rb_define_const(m, "LEFT", INT2NUM(CLAY_ALIGN_X_LEFT));
        rb_hash_aset(values, clayrb_sym_left, INT2NUM(CLAY_ALIGN_X_LEFT));
        rb_define_const(m, "RIGHT", INT2NUM(CLAY_ALIGN_X_RIGHT));
        rb_hash_aset(values, clayrb_sym_right, INT2NUM(CLAY_ALIGN_X_RIGHT));
        rb_define_const(m, "CENTER", INT2NUM(CLAY_ALIGN_X_CENTER));
        rb_hash_aset(values, clayrb_sym_center, INT2NUM(CLAY_ALIGN_X_CENTER));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "LayoutAlignmentY");
        VALUE values = rb_hash_new();
        rb_define_const(m, "TOP", INT2NUM(CLAY_ALIGN_Y_TOP));
        rb_hash_aset(values, clayrb_sym_top, INT2NUM(CLAY_ALIGN_Y_TOP));
        rb_define_const(m, "BOTTOM", INT2NUM(CLAY_ALIGN_Y_BOTTOM));
        rb_hash_aset(values, clayrb_sym_bottom, INT2NUM(CLAY_ALIGN_Y_BOTTOM));
        rb_define_const(m, "CENTER", INT2NUM(CLAY_ALIGN_Y_CENTER));
        rb_hash_aset(values, clayrb_sym_center, INT2NUM(CLAY_ALIGN_Y_CENTER));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "SizingType");
        VALUE values = rb_hash_new();
        rb_define_const(m, "FIT", INT2NUM(CLAY__SIZING_TYPE_FIT));
        rb_hash_aset(values, clayrb_sym_fit, INT2NUM(CLAY__SIZING_TYPE_FIT));
        rb_define_const(m, "GROW", INT2NUM(CLAY__SIZING_TYPE_GROW));
        rb_hash_aset(values, clayrb_sym_grow, INT2NUM(CLAY__SIZING_TYPE_GROW));
        rb_define_const(m, "PERCENT", INT2NUM(CLAY__SIZING_TYPE_PERCENT));
        rb_hash_aset(values, clayrb_sym_percent, INT2NUM(CLAY__SIZING_TYPE_PERCENT));
        rb_define_const(m, "FIXED", INT2NUM(CLAY__SIZING_TYPE_FIXED));
        rb_hash_aset(values, clayrb_sym_fixed, INT2NUM(CLAY__SIZING_TYPE_FIXED));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "TextElementConfigWrapMode");
        VALUE values = rb_hash_new();
        rb_define_const(m, "WORDS", INT2NUM(CLAY_TEXT_WRAP_WORDS));
        rb_hash_aset(values, clayrb_sym_words, INT2NUM(CLAY_TEXT_WRAP_WORDS));
        rb_define_const(m, "NEWLINES", INT2NUM(CLAY_TEXT_WRAP_NEWLINES));
        rb_hash_aset(values, clayrb_sym_newlines, INT2NUM(CLAY_TEXT_WRAP_NEWLINES));
        rb_define_const(m, "NONE", INT2NUM(CLAY_TEXT_WRAP_NONE));
        rb_hash_aset(values, clayrb_sym_none, INT2NUM(CLAY_TEXT_WRAP_NONE));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "TextAlignment");
        VALUE values = rb_hash_new();
        rb_define_const(m, "LEFT", INT2NUM(CLAY_TEXT_ALIGN_LEFT));
        rb_hash_aset(values, clayrb_sym_left, INT2NUM(CLAY_TEXT_ALIGN_LEFT));
        rb_define_const(m, "CENTER", INT2NUM(CLAY_TEXT_ALIGN_CENTER));
        rb_hash_aset(values, clayrb_sym_center, INT2NUM(CLAY_TEXT_ALIGN_CENTER));
        rb_define_const(m, "RIGHT", INT2NUM(CLAY_TEXT_ALIGN_RIGHT));
        rb_hash_aset(values, clayrb_sym_right, INT2NUM(CLAY_TEXT_ALIGN_RIGHT));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "FloatingAttachPointType");
        VALUE values = rb_hash_new();
        rb_define_const(m, "LEFT_TOP", INT2NUM(CLAY_ATTACH_POINT_LEFT_TOP));
        rb_hash_aset(values, clayrb_sym_left_top, INT2NUM(CLAY_ATTACH_POINT_LEFT_TOP));
        rb_define_const(m, "LEFT_CENTER", INT2NUM(CLAY_ATTACH_POINT_LEFT_CENTER));
        rb_hash_aset(values, clayrb_sym_left_center, INT2NUM(CLAY_ATTACH_POINT_LEFT_CENTER));
        rb_define_const(m, "LEFT_BOTTOM", INT2NUM(CLAY_ATTACH_POINT_LEFT_BOTTOM));
        rb_hash_aset(values, clayrb_sym_left_bottom, INT2NUM(CLAY_ATTACH_POINT_LEFT_BOTTOM));
        rb_define_const(m, "CENTER_TOP", INT2NUM(CLAY_ATTACH_POINT_CENTER_TOP));
        rb_hash_aset(values, clayrb_sym_center_top, INT2NUM(CLAY_ATTACH_POINT_CENTER_TOP));
        rb_define_const(m, "CENTER_CENTER", INT2NUM(CLAY_ATTACH_POINT_CENTER_CENTER));
        rb_hash_aset(values, clayrb_sym_center_center, INT2NUM(CLAY_ATTACH_POINT_CENTER_CENTER));
        rb_define_const(m, "CENTER_BOTTOM", INT2NUM(CLAY_ATTACH_POINT_CENTER_BOTTOM));
        rb_hash_aset(values, clayrb_sym_center_bottom, INT2NUM(CLAY_ATTACH_POINT_CENTER_BOTTOM));
        rb_define_const(m, "RIGHT_TOP", INT2NUM(CLAY_ATTACH_POINT_RIGHT_TOP));
        rb_hash_aset(values, clayrb_sym_right_top, INT2NUM(CLAY_ATTACH_POINT_RIGHT_TOP));
        rb_define_const(m, "RIGHT_CENTER", INT2NUM(CLAY_ATTACH_POINT_RIGHT_CENTER));
        rb_hash_aset(values, clayrb_sym_right_center, INT2NUM(CLAY_ATTACH_POINT_RIGHT_CENTER));
        rb_define_const(m, "RIGHT_BOTTOM", INT2NUM(CLAY_ATTACH_POINT_RIGHT_BOTTOM));
        rb_hash_aset(values, clayrb_sym_right_bottom, INT2NUM(CLAY_ATTACH_POINT_RIGHT_BOTTOM));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "PointerCaptureMode");
        VALUE values = rb_hash_new();
        rb_define_const(m, "CAPTURE", INT2NUM(CLAY_POINTER_CAPTURE_MODE_CAPTURE));
        rb_hash_aset(values, clayrb_sym_capture, INT2NUM(CLAY_POINTER_CAPTURE_MODE_CAPTURE));
        rb_define_const(m, "PASSTHROUGH", INT2NUM(CLAY_POINTER_CAPTURE_MODE_PASSTHROUGH));
        rb_hash_aset(values, clayrb_sym_passthrough, INT2NUM(CLAY_POINTER_CAPTURE_MODE_PASSTHROUGH));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "FloatingAttachToElement");
        VALUE values = rb_hash_new();
        rb_define_const(m, "NONE", INT2NUM(CLAY_ATTACH_TO_NONE));
        rb_hash_aset(values, clayrb_sym_none, INT2NUM(CLAY_ATTACH_TO_NONE));
        rb_define_const(m, "PARENT", INT2NUM(CLAY_ATTACH_TO_PARENT));
        rb_hash_aset(values, clayrb_sym_parent, INT2NUM(CLAY_ATTACH_TO_PARENT));
        rb_define_const(m, "ELEMENT_WITH_ID", INT2NUM(CLAY_ATTACH_TO_ELEMENT_WITH_ID));
        rb_hash_aset(values, clayrb_sym_element_with_id, INT2NUM(CLAY_ATTACH_TO_ELEMENT_WITH_ID));
        rb_define_const(m, "ROOT", INT2NUM(CLAY_ATTACH_TO_ROOT));
        rb_hash_aset(values, clayrb_sym_root, INT2NUM(CLAY_ATTACH_TO_ROOT));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "FloatingClipToElement");
        VALUE values = rb_hash_new();
        rb_define_const(m, "NONE", INT2NUM(CLAY_CLIP_TO_NONE));
        rb_hash_aset(values, clayrb_sym_none, INT2NUM(CLAY_CLIP_TO_NONE));
        rb_define_const(m, "ATTACHED_PARENT", INT2NUM(CLAY_CLIP_TO_ATTACHED_PARENT));
        rb_hash_aset(values, clayrb_sym_attached_parent, INT2NUM(CLAY_CLIP_TO_ATTACHED_PARENT));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "RenderCommandType");
        VALUE values = rb_hash_new();
        rb_define_const(m, "NONE", INT2NUM(CLAY_RENDER_COMMAND_TYPE_NONE));
        rb_hash_aset(values, clayrb_sym_none, INT2NUM(CLAY_RENDER_COMMAND_TYPE_NONE));
        rb_define_const(m, "RECTANGLE", INT2NUM(CLAY_RENDER_COMMAND_TYPE_RECTANGLE));
        rb_hash_aset(values, clayrb_sym_rectangle, INT2NUM(CLAY_RENDER_COMMAND_TYPE_RECTANGLE));
        rb_define_const(m, "BORDER", INT2NUM(CLAY_RENDER_COMMAND_TYPE_BORDER));
        rb_hash_aset(values, clayrb_sym_border, INT2NUM(CLAY_RENDER_COMMAND_TYPE_BORDER));
        rb_define_const(m, "TEXT", INT2NUM(CLAY_RENDER_COMMAND_TYPE_TEXT));
        rb_hash_aset(values, clayrb_sym_text, INT2NUM(CLAY_RENDER_COMMAND_TYPE_TEXT));
        rb_define_const(m, "IMAGE", INT2NUM(CLAY_RENDER_COMMAND_TYPE_IMAGE));
        rb_hash_aset(values, clayrb_sym_image, INT2NUM(CLAY_RENDER_COMMAND_TYPE_IMAGE));
        rb_define_const(m, "SCISSOR_START", INT2NUM(CLAY_RENDER_COMMAND_TYPE_SCISSOR_START));
        rb_hash_aset(values, clayrb_sym_scissor_start, INT2NUM(CLAY_RENDER_COMMAND_TYPE_SCISSOR_START));
        rb_define_const(m, "SCISSOR_END", INT2NUM(CLAY_RENDER_COMMAND_TYPE_SCISSOR_END));
        rb_hash_aset(values, clayrb_sym_scissor_end, INT2NUM(CLAY_RENDER_COMMAND_TYPE_SCISSOR_END));
        rb_define_const(m, "CUSTOM", INT2NUM(CLAY_RENDER_COMMAND_TYPE_CUSTOM));
        rb_hash_aset(values, clayrb_sym_custom, INT2NUM(CLAY_RENDER_COMMAND_TYPE_CUSTOM));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "PointerDataInteractionState");
        VALUE values = rb_hash_new();
        rb_define_const(m, "PRESSED_THIS_FRAME", INT2NUM(CLAY_POINTER_DATA_PRESSED_THIS_FRAME));
        rb_hash_aset(values, clayrb_sym_pressed_this_frame, INT2NUM(CLAY_POINTER_DATA_PRESSED_THIS_FRAME));
        rb_define_const(m, "PRESSED", INT2NUM(CLAY_POINTER_DATA_PRESSED));
        rb_hash_aset(values, clayrb_sym_pressed, INT2NUM(CLAY_POINTER_DATA_PRESSED));
        rb_define_const(m, "RELEASED_THIS_FRAME", INT2NUM(CLAY_POINTER_DATA_RELEASED_THIS_FRAME));
        rb_hash_aset(values, clayrb_sym_released_this_frame, INT2NUM(CLAY_POINTER_DATA_RELEASED_THIS_FRAME));
        rb_define_const(m, "RELEASED", INT2NUM(CLAY_POINTER_DATA_RELEASED));
        rb_hash_aset(values, clayrb_sym_released, INT2NUM(CLAY_POINTER_DATA_RELEASED));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }
    {
        VALUE m = rb_define_module_under(mCore, "ErrorType");
        VALUE values = rb_hash_new();
        rb_define_const(m, "TEXT_MEASUREMENT_FUNCTION_NOT_PROVIDED", INT2NUM(CLAY_ERROR_TYPE_TEXT_MEASUREMENT_FUNCTION_NOT_PROVIDED));
        rb_hash_aset(values, clayrb_sym_text_measurement_function_not_provided, INT2NUM(CLAY_ERROR_TYPE_TEXT_MEASUREMENT_FUNCTION_NOT_PROVIDED));
        rb_define_const(m, "ARENA_CAPACITY_EXCEEDED", INT2NUM(CLAY_ERROR_TYPE_ARENA_CAPACITY_EXCEEDED));
        rb_hash_aset(values, clayrb_sym_arena_capacity_exceeded, INT2NUM(CLAY_ERROR_TYPE_ARENA_CAPACITY_EXCEEDED));
        rb_define_const(m, "ELEMENTS_CAPACITY_EXCEEDED", INT2NUM(CLAY_ERROR_TYPE_ELEMENTS_CAPACITY_EXCEEDED));
        rb_hash_aset(values, clayrb_sym_elements_capacity_exceeded, INT2NUM(CLAY_ERROR_TYPE_ELEMENTS_CAPACITY_EXCEEDED));
        rb_define_const(m, "TEXT_MEASUREMENT_CAPACITY_EXCEEDED", INT2NUM(CLAY_ERROR_TYPE_TEXT_MEASUREMENT_CAPACITY_EXCEEDED));
        rb_hash_aset(values, clayrb_sym_text_measurement_capacity_exceeded, INT2NUM(CLAY_ERROR_TYPE_TEXT_MEASUREMENT_CAPACITY_EXCEEDED));
        rb_define_const(m, "DUPLICATE_ID", INT2NUM(CLAY_ERROR_TYPE_DUPLICATE_ID));
        rb_hash_aset(values, clayrb_sym_duplicate_id, INT2NUM(CLAY_ERROR_TYPE_DUPLICATE_ID));
        rb_define_const(m, "FLOATING_CONTAINER_PARENT_NOT_FOUND", INT2NUM(CLAY_ERROR_TYPE_FLOATING_CONTAINER_PARENT_NOT_FOUND));
        rb_hash_aset(values, clayrb_sym_floating_container_parent_not_found, INT2NUM(CLAY_ERROR_TYPE_FLOATING_CONTAINER_PARENT_NOT_FOUND));
        rb_define_const(m, "PERCENTAGE_OVER_1", INT2NUM(CLAY_ERROR_TYPE_PERCENTAGE_OVER_1));
        rb_hash_aset(values, clayrb_sym_percentage_over_1, INT2NUM(CLAY_ERROR_TYPE_PERCENTAGE_OVER_1));
        rb_define_const(m, "INTERNAL_ERROR", INT2NUM(CLAY_ERROR_TYPE_INTERNAL_ERROR));
        rb_hash_aset(values, clayrb_sym_internal_error, INT2NUM(CLAY_ERROR_TYPE_INTERNAL_ERROR));
        rb_define_const(m, "VALUES", rb_obj_freeze(values));
    }

    rb_define_module_function(mRaw, "min_memory_size", clayrb_fn_min_memory_size, 0);
    rb_define_module_function(mRaw, "set_pointer_state", clayrb_fn_set_pointer_state, 2);
    rb_define_module_function(mRaw, "update_scroll_containers", clayrb_fn_update_scroll_containers, 3);
    rb_define_module_function(mRaw, "get_scroll_offset", clayrb_fn_get_scroll_offset, 0);
    rb_define_module_function(mRaw, "set_layout_dimensions", clayrb_fn_set_layout_dimensions, 1);
    rb_define_module_function(mRaw, "get_element_id", clayrb_fn_get_element_id, 1);
    rb_define_module_function(mRaw, "get_element_id_with_index", clayrb_fn_get_element_id_with_index, 2);
    rb_define_module_function(mRaw, "get_element_data", clayrb_fn_get_element_data, 1);
    rb_define_module_function(mRaw, "hovered", clayrb_fn_hovered, 0);
    rb_define_module_function(mRaw, "pointer_over", clayrb_fn_pointer_over, 1);
    rb_define_module_function(mRaw, "get_scroll_container_data", clayrb_fn_get_scroll_container_data, 1);
    rb_define_module_function(mRaw, "set_debug_mode_enabled", clayrb_fn_set_debug_mode_enabled, 1);
    rb_define_module_function(mRaw, "is_debug_mode_enabled", clayrb_fn_is_debug_mode_enabled, 0);
    rb_define_module_function(mRaw, "set_culling_enabled", clayrb_fn_set_culling_enabled, 1);
    rb_define_module_function(mRaw, "get_max_element_count", clayrb_fn_get_max_element_count, 0);
    rb_define_module_function(mRaw, "get_max_measure_text_cache_word_count", clayrb_fn_get_max_measure_text_cache_word_count, 0);
    rb_define_module_function(mRaw, "reset_measure_text_cache", clayrb_fn_reset_measure_text_cache, 0);
    rb_define_module_function(mRaw, "open_element", clayrb_fn_open_element, 0);
    rb_define_module_function(mRaw, "configure_open_element", clayrb_fn_configure_open_element, 1);
    rb_define_module_function(mRaw, "close_element", clayrb_fn_close_element, 0);
    rb_define_module_function(mRaw, "hash_string", clayrb_fn_hash_string, 3);
    rb_define_module_function(mRaw, "get_parent_element_id", clayrb_fn_get_parent_element_id, 0);
}

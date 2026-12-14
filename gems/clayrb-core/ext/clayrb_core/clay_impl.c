#define CLAY_IMPLEMENTATION
#include "clay.h"

#include <stdbool.h>

/* Needs clay's internals, so it lives in the implementation unit. Uses the
 * helper added by vendor/patches/0002-floating-parent-this-frame.patch. */
bool clayrb_element_declared_this_frame(uint32_t id);
bool clayrb_element_declared_this_frame(uint32_t id) {
    return Clay__GetHashMapItemDeclaredThisFrame(id) != &Clay_LayoutElementHashMapItem_DEFAULT;
}

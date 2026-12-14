# Patches to the vendored clay.h

`clay.h` here is upstream release v0.14 with the patches in this directory
applied. Each change is also marked in the header with a `clayrb patch`
comment. When upgrading clay, re-apply whichever patches upstream hasn't
fixed (`patch -p1 < patches/NNNN-*.patch` from this directory), then run
`rake generate`.

- `0001-scroll-container-capacity.patch`: v0.14 only allocates 10 entries for
  clip/scroll elements, and the 11th clip element in a frame fails with an
  "out of bounds array access" internal error. Size the array by
  `maxElementCount` instead (upstream `main` raised it to 100).
- `0002-floating-parent-this-frame.patch`: a floating element attached with
  `CLAY_ATTACH_TO_ELEMENT_WITH_ID` looked its parent up in the hash map, which
  still holds earlier frames' elements. Declared before its parent, it got
  `FLOATING_CONTAINER_PARENT_NOT_FOUND` on the first frame and, later, either
  an "out of bounds array access" internal error or another element's clip
  (the stale item's index into this frame's element array). A parent missing
  this frame was silently used with stale size/position. Now only elements
  declared this frame count (`Clay__GetHashMapItemDeclaredThisFrame`): the
  parent may come before or after (it is only needed at end of layout), a
  missing parent is reported from `Clay__CalculateFinalLayout`, and only
  `clipTo = CLAY_CLIP_TO_ATTACHED_PARENT` still needs the parent first.

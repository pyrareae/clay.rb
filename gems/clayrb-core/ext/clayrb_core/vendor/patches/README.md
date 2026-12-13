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

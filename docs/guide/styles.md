---
title: Styles
description: Reusable bundles of options with Clayrb::Style and Clayrb::TextStyle, merging and overrides.
---

# Styles

A [`Clayrb::Style`](api:Clayrb::Style) is a named, reusable set of box
options. Pass it to `box` after the id (or first, if there's no id), and add
keyword options to override parts of it:

```ruby
CARD = Clayrb::Style.new(padding: 12, gap: 8, bg: "#313244", radius: 8, direction: :column)

c.box(:card, CARD) { ... }
c.box(:wide_card, CARD, width: :grow, bg: "#45475a") { ... }   # CARD, two options changed
c.box(CARD) { ... }                                             # no id
```

Text has its own kind, [`Clayrb::TextStyle`](api:Clayrb::TextStyle), made
with `Clayrb::Style.text(...)`:

```ruby
TITLE = Clayrb::Style.text(size: 22, color: "#cdd6f4")
c.text "Settings", TITLE
c.text "Settings", TITLE, color: "#89b4fa"   # with an override
```

## An example

```ruby run height=240
require "clayrb/reactive/web"

PANEL   = Clayrb::Style.new(width: :grow, padding: 14, gap: 10, direction: :column, bg: "#313244", radius: 8,
                            text: { color: "#cdd6f4", size: 15 })
BUTTON  = Clayrb::Style.new(padding: [6, 14], radius: 6, bg: "#45475a", border: { color: "#585b70", width: 1 })
PRIMARY = BUTTON + { bg: "#89b4fa", border: { color: "#b4befe" }, text: { color: "#1e1e2e" } }
HOVER   = Clayrb::Style.new(border: { color: "#f5e0dc", width: 2 })
TITLE   = Clayrb::Style.text(size: 20, color: "#f5e0dc")
MUTED   = Clayrb::Style.text(color: "#9399b2")

Clayrb::Reactive::Web.run do |c|
  c.box(:root, width: :grow, height: :grow, padding: 16, gap: 16) do
    c.box(:account, PANEL) do
      c.text "Account", TITLE
      c.text "Signed in as ada@example.com", MUTED
      c.box(gap: 8) do
        c.box(:save, PRIMARY, hover: HOVER) { c.text "Save" }
        c.box(:cancel, BUTTON, hover: HOVER) { c.text "Cancel" }
      end
    end
    c.box(:danger, PANEL, bg: "#3b2a35") do
      c.text "Danger zone", TITLE, color: "#f38ba8"
      c.text "Deleting can't be undone.", MUTED
      c.box(:delete, BUTTON, bg: "#f38ba8", text: { color: "#1e1e2e" }, hover: HOVER) { c.text "Delete account" }
    end
  end
end
```

## Merging

`STYLE + { ... }` (or `STYLE.merge(OTHER)`) makes a new style with the other
options layered on top, the same way keyword overrides on `box` are:

- `border:`, `floating:`, `clip:` and `text:` merge field by field, so
  `PRIMARY`'s `border: { color: "#b4befe" }` above keeps `BUTTON`'s border
  width.
- Everything else is replaced whole. A fixed `width: 120` overridden by
  `width: :grow` grows, and a `padding:` is always a complete spec.

`hover:` layers the same way, so `HOVER`'s border changes the color and width
of whatever border the button had.

## Text defaults

`text:` on a box or a style sets the default text style for everything inside
it, merged option by option with the default from enclosing boxes. Above, the
panel's `text:` makes all of its text 15px and light. `PRIMARY` overrides just
the color, and a `TextStyle` passed to `c.text` is layered on top of both.

## Why styles are fast

A style is checked and translated when it's defined, then converted to the C
struct clay uses. Using it in a frame copies that struct, and keyword
overrides are applied to it field by field in C. Inline options are converted
every frame instead. For anything declared many times per frame (list rows,
table cells), a style is about twice as fast as the same options inline.

Define styles once, as constants or in a [theme](themes.md), not inside the
layout block.

## What's next

Styles name *how things look*. [Components](components.md) name *pieces of
UI*.

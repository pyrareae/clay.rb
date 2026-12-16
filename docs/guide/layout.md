---
title: Layout
description: Boxes and text, sizing, direction, padding, alignment, scrolling and floating elements.
---

# Layout

A clayrb layout is a block that declares a tree of **boxes** (rectangles that
contain other elements) and **text**. You call it once per frame:

```ruby
require "clayrb"
require "clayrb/terminal"

renderer = Clayrb::Terminal::Renderer.new(width: 60, height: 10)
ui = Clayrb::UI.new(width: 60, height: 10, measure_text: renderer)

commands = ui.layout do |c|
  c.box(:root, width: :grow, height: :grow, padding: 1) do
    c.text "Hello, clay!"
  end
end
puts renderer.to_ansi(commands)
```

`ui.layout` returns render commands, and the renderer draws them. There is no
retained widget tree: the next frame runs the block again and declares the
tree again, with whatever the data looks like then. That's what *immediate
mode* means.

The examples on this page draw on a canvas with the browser host from
[clayrb-reactive](reactive.md), `Clayrb::Reactive::Web.run { |c| ... }`,
which calls `ui.layout` for you whenever something changes. Everything inside
the block is plain clayrb. Units are pixels here. In a terminal they're
character cells.

## Boxes and text

`c.box` declares an element and runs its block to declare the children.
`c.text` declares text. The first argument to `box` is an optional **id**.

```ruby run height=180
require "clayrb/reactive/web"

Clayrb::Reactive::Web.run do |c|
  c.box(:root, width: :grow, height: :grow, padding: 16, gap: 12, text: { color: "#cdd6f4" }) do
    c.box(:card, padding: 12, bg: "#313244", radius: 8) do
      c.text "A box with padding, a background and rounded corners"
    end
    c.box(:outlined, padding: 12, border: { color: "#89b4fa", width: 2 }, radius: 8) do
      c.text "A box with a border", size: 20
    end
  end
end
```

The `text:` option on `:root` sets the default text style for everything
inside it, so the text doesn't need its own `color:`. (Without a color, text is
black.) Per-text options like `size: 20` are layered on top.

Children are laid out **left to right** by default, with `gap:` between them.

## Sizing

Each axis (`width:`, `height:`) is one of:

| value | means |
|---|---|
| `:fit` (default) | as small as the content |
| `:grow` | fill the space left in the parent, shared with other growing siblings |
| `120` | exactly 120 units |
| `"30%"` | a fraction of the parent's size |
| `grow(min: 100, max: 300)`, `fit(min: 80)` | clamped |

```ruby run height=200
require "clayrb/reactive/web"

Clayrb::Reactive::Web.run do |c|
  c.box(:root, width: :grow, height: :grow, padding: 12, gap: 8, direction: :column,
               text: { color: "#1e1e2e", size: 14 }) do
    c.box(:row1, width: :grow, gap: 8) do
      c.box(:fit, padding: 8, bg: "#f9e2af") { c.text ":fit" }
      c.box(:grow, width: :grow, padding: 8, bg: "#a6e3a1") { c.text ":grow" }
      c.box(:fixed, width: 120, padding: 8, bg: "#89b4fa") { c.text "120" }
    end
    c.box(:row2, width: :grow, gap: 8) do
      c.box(:third, width: "30%", padding: 8, bg: "#f5c2e7") { c.text "\"30%\"" }
      c.box(:clamped, width: c.grow(max: 200), padding: 8, bg: "#94e2d5") { c.text "grow(max: 200)" }
      c.box(:rest, width: :grow, padding: 8, bg: "#a6e3a1") { c.text ":grow" }
    end
    c.box(:tall, width: :grow, height: :grow, padding: 8, bg: "#45475a") do
      c.text "height: :grow takes what's left", color: "#cdd6f4"
    end
  end
end
```

Try making the editor's `120` into `:grow`, then run it again: the two
growing boxes in that row share the space.

## Direction, gap and padding

`direction: :column` stacks children top to bottom (`:row` is the default).
`gap:` is the space between children. `padding:` takes CSS-style shorthands:

```ruby
padding: 8                  # all sides
padding: [4, 12]            # vertical, horizontal
padding: [4, 12, 8]         # top, horizontal, bottom
padding: [4, 12, 8, 2]      # top, right, bottom, left
padding: { x: 12, top: 4 }  # named sides (omitted ones are 0)
```

## Alignment

`align:` positions the children inside a box: `:center`, or `[x, y]` with
`x` one of `:left`, `:center`, `:right` and `y` one of `:top`, `:center`,
`:bottom`. `align_x:` and `align_y:` set one axis.

```ruby run height=220
require "clayrb/reactive/web"

Clayrb::Reactive::Web.run do |c|
  c.box(:root, width: :grow, height: :grow, padding: 12, gap: 8, text: { color: "#cdd6f4", size: 13 }) do
    [[:left, :top], [:center, :center], [:right, :bottom]].each do |x, y|
      c.box([:cell, x], width: :grow, height: :grow, padding: 8, bg: "#313244", radius: 6, align: [x, y]) do
        c.box(padding: 8, bg: "#585b70", radius: 4) { c.text "align: [:#{x}, :#{y}]" }
      end
    end
  end
end
```

A common trick: an empty growing box pushes what follows to the far end,
like `c.box(width: :grow)` between a title and a toolbar.

## Ids

An id names an element so you can refer to it: for `hover:` styles, for
asking where it ended up (`ui.bounds(:sidebar)`), for scroll positions, and
for event handlers in clayrb-reactive. Ids are:

- a Symbol or String: `:sidebar`
- `[name, index]` for items in a list: `[:row, 3]`
- any other Array, joined into one name: `[:cell, :size]`

Anonymous boxes are fine wherever you don't need to refer back. Ids must be
unique in a frame.

## Hover

`hover:` takes options to apply while the pointer is over the element. It
needs an id.

```ruby run height=160
require "clayrb/reactive/web"

Clayrb::Reactive::Web.run do |c|
  c.box(:root, width: :grow, height: :grow, padding: 16, gap: 12, align_y: :center,
               text: { color: "#cdd6f4" }) do
    %w[Inbox Drafts Sent Archive].each_with_index do |label, i|
      c.box([:tab, i], padding: [8, 14], radius: 6, bg: "#313244",
                       hover: { bg: "#45475a", border: { color: "#89b4fa", width: 1 } }) do
        c.text label
      end
    end
  end
end
```

## Colors

Colors can be hex strings (`"#89b4fa"`, `"#89b4fa80"` with alpha, `"#fff"`),
`[r, g, b]` or `[r, g, b, a]` arrays (0 to 255), or names: `:white`,
`:black`, `:gray`, `:red`, `:green`, `:blue`, `:yellow`, `:cyan`,
`:magenta`, `:transparent`. A [theme](themes.md) can add names of its own.

## Text

`c.text(string, **options)` takes:

| option | |
|---|---|
| `color:` | text color |
| `size:` | font size |
| `font:` | font id (an index into the renderer's fonts) |
| `spacing:` | letter spacing |
| `line_height:` | line height |
| `wrap:` | `:words` (default), `:newlines` (only at `\n`) or `:none` |
| `align:` | `:left`, `:center` or `:right`, for wrapped lines |

Text wraps at word boundaries to fit its parent's width:

```ruby run height=170
require "clayrb/reactive/web"

LOREM = "clay measures each word with the renderer's measure_text and wraps lines to fit, " \
        "so text reflows when its container changes size. Narrow the browser window to watch."

Clayrb::Reactive::Web.run do |c|
  c.box(:root, width: :grow, height: :grow, padding: 12, gap: 12, text: { color: "#cdd6f4", size: 15 }) do
    c.box(:left, width: :grow, padding: 10, bg: "#313244", radius: 6) { c.text LOREM }
    c.box(:right, width: :grow, padding: 10, bg: "#313244", radius: 6) do
      c.text LOREM, align: :center, color: "#f9e2af"
    end
  end
end
```

## Scrolling

`scroll: :vertical` (or `:horizontal`, or `true` for both) makes a box a
scroll container: its content can be taller than the box and is clipped to
it, and the mouse wheel scrolls it. Click the example first: on this site an
example only takes the wheel while it has focus, so the page still scrolls.

```ruby run height=220
require "clayrb/reactive/web"

Clayrb::Reactive::Web.run do |c|
  c.box(:root, width: :grow, height: :grow, padding: 12, text: { color: "#cdd6f4" }) do
    c.box(:list, width: :grow, height: :grow, direction: :column, gap: 4, scroll: :vertical,
                 bg: "#181825", padding: 6, radius: 6) do
      50.times do |i|
        c.box([:row, i], width: :grow, padding: [4, 8], radius: 4, bg: i.even? ? "#313244" : "#1e1e2e",
                         hover: { bg: "#45475a" }) do
          c.text "Row #{i + 1}"
        end
      end
    end
  end
end
```

`ui.scroll_to(:list, y: -120)` moves a scroll container from code, and
`ui.scroll_position(:list)` reads it.

## Floating elements

A `floating:` element is taken out of the normal flow and placed relative to
its parent (`to: :parent`, the default), another element (`to: :element,
parent: :some_id`) or the root (`to: :root`). Use it for tooltips, menus and
dialogs. `attach: [element_point, parent_point]` says which point of the
floating element goes on which point of the parent. The points are
`:left_top`, `:center_center`, `:right_bottom` and so on.

```ruby run height=200
require "clayrb/reactive/web"

Clayrb::Reactive::Web.run do |c|
  c.box(:root, width: :grow, height: :grow, padding: 24, gap: 16, text: { color: "#cdd6f4" }) do
    %w[Save Share Delete].each do |label|
      c.box([:button, label], padding: [8, 14], radius: 6, bg: "#313244", hover: { bg: "#45475a" }) do
        c.text label
        if c.hovered?
          c.box(floating: { attach: %i[center_top center_bottom], offset: [0, 8], z: 10 },
                padding: [4, 8], radius: 4, bg: "#f9e2af") do
            c.text "#{label} the document", color: "#1e1e2e", size: 13
          end
        end
      end
    end
  end
end
```

`c.hovered?` asks clay whether the pointer is over the element being
declared, so it's called inside the button's block. Like all hit testing in
clay, it uses the previous frame's layout.

## What's next

Repeating the same options on every box gets old fast. [Styles](styles.md)
bundle them up.

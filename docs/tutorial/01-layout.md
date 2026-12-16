---
title: "1. Lay out the screen"
description: "Todo tutorial, step 1: a static layout with boxes, text, sizing and a scroll container."
---

# 1. Lay out the screen

Start with what the app looks like, before it does anything: a header, an
input field, the list, and a footer, stacked top to bottom. The data is a
plain array for now.

## A column of four parts

The outermost box fills the canvas and stacks its children:

```ruby
c.box(:screen, width: :grow, height: :grow, direction: :column, padding: 16, gap: 12,
               bg: "#181825", text: { color: "#cdd6f4", size: 15 }) do
  # header, field, list, footer
end
```

- `width: :grow, height: :grow` makes it fill its parent, here the whole
  canvas.
- `direction: :column` stacks children vertically, with `gap: 12` between
  them and `padding: 16` around them.
- `text:` sets the default text style for everything inside, so no text below
  needs its own color.

## The list takes the rest

The header, field and footer are as tall as their content (`:fit`, the
default). The list gets `height: :grow`, so it takes whatever height is
left, and `scroll: :vertical`, so it scrolls when the todos don't fit:

```ruby
c.box(:list, width: :grow, height: :grow, direction: :column, gap: 4, padding: 4,
             bg: "#1e1e2e", radius: 6, scroll: :vertical) do
  TODOS.each_with_index do |title, i|
    c.box([:row, i], ...) { ... }
  end
end
```

Rows are built in a plain Ruby loop. Each needs a different id, and
`[:row, i]` makes one per index.

## Rows

A row lays out left to right (the default direction): a checkbox, then the
title. `align_y: :center` centers them vertically. The checkbox is an empty
fixed-size box with a border:

```ruby
c.box(width: 18, height: 18, radius: 4, border: { color: "#7f849c", width: 2 })
```

## The whole program

```ruby run height=360
require "clayrb/reactive/web"

TODOS = ["Buy milk", "Write the tutorial", "Water the plants"].freeze

Clayrb::Reactive::Web.run do |c|
  c.box(:screen, width: :grow, height: :grow, direction: :column, padding: 16, gap: 12,
                 bg: "#181825", text: { color: "#cdd6f4", size: 15 }) do
    # Header
    c.box(:header, width: :grow, align_y: :center) do
      c.text "todos", size: 26, color: "#89b4fa"
    end

    # The input field (only a placeholder for now)
    c.box(:field, width: :grow, padding: [8, 12], radius: 6, bg: "#1e1e2e",
                  border: { color: "#313244", width: 1 }) do
      c.text "What needs doing?", color: "#7f849c"
    end

    # The list
    c.box(:list, width: :grow, height: :grow, direction: :column, gap: 4, padding: 4,
                 bg: "#1e1e2e", radius: 6, scroll: :vertical) do
      TODOS.each_with_index do |title, i|
        c.box([:row, i], width: :grow, gap: 12, padding: [8, 12], align_y: :center, radius: 6) do
          c.box(width: 18, height: 18, radius: 4, border: { color: "#7f849c", width: 2 })
          c.text title
        end
      end
    end

    # Footer
    c.box(:footer, width: :grow, align_y: :center) do
      c.text "#{TODOS.size} items left", color: "#7f849c"
    end
  end
end
```

Try adding a dozen more todos to `TODOS` and run it again. Click the canvas,
then scroll the list with the wheel.

## How it runs

`Clayrb::Reactive::Web.run do |c| ... end` puts the layout on the page's
canvas, and calls the block whenever the frame needs redrawing (when the
canvas is resized, for example). The block is plain clayrb. In
[step 4](04-components.md) it becomes a component.

**Learn more:** [Layout](../guide/layout.md) covers sizing, alignment,
padding shorthands and the rest.

[Next: a theme →](02-theme.md)

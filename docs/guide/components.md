---
title: Components
description: Reusable pieces of UI with Clayrb::Component, props and children.
---

# Components

A component is a piece of UI you can render by name. In plain clayrb it's
any object with a `render(c)` method. Subclass
[`Clayrb::Component`](api:Clayrb::Component) and take your props in
`initialize`:

```ruby
class Badge < Clayrb::Component
  def initialize(label:, color: "#89b4fa")
    @label = label
    @color = color
  end

  def render(c)
    c.box(padding: [2, 8], radius: 10, bg: @color) { c.text @label, color: "#1e1e2e", size: 12 }
  end
end

c.render Badge, label: "new"          # a class and its props: Badge.new(label: "new").render(c)
c.render Badge.new(label: "beta")     # or an instance
```

## Children

A block passed to `c.render` comes in as the component's block. Call it
where the children should go:

```ruby
class Card < Clayrb::Component
  def initialize(title:) = @title = title

  def render(c, &children)
    c.box(CARD) do
      c.text @title, TITLE
      children&.call(c)
    end
  end
end

c.render(Card, title: "Inbox") { c.text "No new mail" }
```

## Putting it together

```ruby run height=280
require "clayrb/reactive/web"

CARD  = Clayrb::Style.new(width: :grow, padding: 12, gap: 8, direction: :column, bg: "#313244", radius: 8)
TITLE = Clayrb::Style.text(size: 17, color: "#f5e0dc")

class Badge < Clayrb::Component
  def initialize(label:, color: "#89b4fa")
    @label = label
    @color = color
  end

  def render(c)
    c.box(padding: [2, 8], radius: 10, bg: @color) { c.text @label, color: "#1e1e2e", size: 12 }
  end
end

class Card < Clayrb::Component
  def initialize(title:, badge: nil)
    @title = title
    @badge = badge
  end

  def render(c, &children)
    c.box(CARD) do
      c.box(gap: 8, align_y: :center) do
        c.text @title, TITLE
        c.render Badge, label: @badge if @badge
      end
      children&.call(c)
    end
  end
end

TASKS = { "Write docs" => "#a6e3a1", "Fix layout bug" => "#f38ba8", "Release 0.2" => "#f9e2af" }

Clayrb::Reactive::Web.run do |c|
  c.box(:root, width: :grow, height: :grow, padding: 16, gap: 12, text: { color: "#cdd6f4", size: 14 }) do
    c.render(Card, title: "Tasks", badge: TASKS.size.to_s) do
      TASKS.each { |task, color| c.box(gap: 8) { c.render Badge, label: "●", color: color; c.text task } }
    end
    c.render(Card, title: "Notes") do
      c.text "Components are plain Ruby objects, so they can take any arguments, " \
             "hold helpers and use constants like any other class."
    end
  end
end
```

## Plain components have no state

`c.render Badge, ...` creates a new `Badge` every frame, renders it and drops
it. That's the immediate mode way: the data lives in your program, and the
component turns it into boxes. It suits most UI.

When a piece of UI needs state of its own that lasts between frames (whether
a row is hovered, what's typed in a field, a timer), use
[`Clayrb::Reactive::Component`](reactive.md). It's rendered the same way, but
clayrb-reactive keeps its instance alive for as long as it stays on screen.

## What's next

[Themes](themes.md) give your styles and colors names that can change
at runtime.

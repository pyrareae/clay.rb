---
title: "4. Components"
description: "Todo tutorial, step 4: split the screen into reactive components with props, keys and provide/inject."
---

# 4. Components

One big block works for a mock-up, but the app is about to grow: rows will
get hover state and buttons, the footer will get filters, and the field will
take typing. Time to split it into
[reactive components](../guide/reactive.md).

## A component

A [`Clayrb::Reactive::Component`](api:Clayrb::Reactive::Component) has a
`render(c)` method that declares its part of the screen, and optionally
`setup`, which runs once when it first appears. Its inputs are **props**:

```ruby
class TodoItem < Clayrb::Reactive::Component
  prop :todo

  def render(c)
    c.box(id(:row), :row, hover: { bg: :surface }) do
      ...
      c.text todo.title
    end
  end
end
```

- `prop :todo` declares the prop and a `todo` reader. Passing a prop that
  wasn't declared raises, which catches typos.
- `id(:row)` is an id unique to this instance. Every `TodoItem` has an
  `id(:row)`, and they don't collide. That's why the `[:row, todo.id]` ids
  from step 3 aren't needed any more.

## Rendering components

`c.render TodoItem, todo: todo` renders one. In a list, also pass a **key**:

```ruby
store.todos.each { |todo| c.render TodoItem, key: todo.id, todo: todo }
```

A reactive component keeps its instance, and with it any state, for as long
as each frame renders it in the same place. Without a key, "the same place"
means "the same position among its siblings". Delete the first todo and every
row would get the state of the one below it. With `key: todo.id`, each row's
instance stays with its todo. Rows have no state yet, but they will in the
next step.

## Sharing the store

The rows and the footer both need the store. Passing it through every level
as a prop gets tedious, so the root component **provides** it and any
descendant **injects** it:

```ruby
class App < Clayrb::Reactive::Component
  prop :store

  def setup
    provide(:store, store)
  end
  ...
end

class Footer < Clayrb::Reactive::Component
  def render(c)
    store = inject(:store)
    ...
  end
end
```

## Mounting the root

Instead of a layout block, the host renders a root component with its props:

```ruby
Clayrb::Reactive::Web.run(root: App, props: { store: store }, app_options: { theme: DARK })
```

## The whole program

```ruby run height=360
require "clayrb/reactive/web"

DARK = Clayrb::Theme.new(
  colors: { base: "#1e1e2e", mantle: "#181825", surface: "#313244", surface_hi: "#45475a",
            muted: "#7f849c", text: "#cdd6f4", accent: "#89b4fa", done: "#a6e3a1", danger: "#f38ba8" },
  sizes: { xs: 4, sm: 8, md: 12, lg: 16, radius: 6, body: 15, title: 26 },
  styles: {
    screen: Clayrb::Style.new(width: :grow, height: :grow, direction: :column, padding: :lg, gap: :md,
                              bg: :mantle, text: { color: :text, size: :body }),
    title: Clayrb::Style.text(size: :title, color: :accent),
    muted: Clayrb::Style.text(color: :muted),
    field: Clayrb::Style.new(width: :grow, padding: [:sm, :md], radius: :radius, bg: :base,
                             border: { color: :surface, width: 1 }),
    list: Clayrb::Style.new(width: :grow, height: :grow, direction: :column, gap: :xs, padding: :xs,
                            bg: :base, radius: :radius),
    row: Clayrb::Style.new(width: :grow, gap: :md, padding: [:sm, :md], align_y: :center, radius: :radius),
    check: Clayrb::Style.new(width: 18, height: 18, radius: 4, align: :center,
                             border: { color: :muted, width: 2 }),
    button: Clayrb::Style.new(padding: [:xs, :sm], radius: :radius)
  }
)

class Todo
  extend Clayrb::Signals::Attrs

  attr_reader :id
  signal_attr :title
  signal_attr :done, default: false

  def initialize(id, title)
    @id = id
    self.title = title
  end
end

class Store
  extend Clayrb::Signals::Attrs

  signal_attr(:todos) { [] }
  computed_attr(:remaining) { todos.count { |t| !t.done } }

  def initialize = @next_id = 0

  def add(title)
    title = title.strip
    return if title.empty?

    self.todos = [*todos, Todo.new(@next_id += 1, title)]
  end

  def remove(todo) = self.todos = todos.reject { |t| t.equal?(todo) }
  def clear_done = self.todos = todos.reject(&:done)
end

class App < Clayrb::Reactive::Component
  prop :store

  def setup
    provide(:store, store)
  end

  def render(c)
    c.box(:screen, :screen) do
      c.box(:header, width: :grow, align_y: :center) do
        c.text "todos", :title
      end
      c.box(:field, :field) do
        c.text "What needs doing?", :muted
      end
      c.box(:list, :list, scroll: :vertical) do
        store.todos.each { |todo| c.render TodoItem, key: todo.id, todo: todo }
      end
      c.render Footer
    end
  end
end

class TodoItem < Clayrb::Reactive::Component
  prop :todo

  def render(c)
    todo = self.todo
    c.box(id(:row), :row, hover: { bg: :surface }) do
      c.box(id(:check), :check, bg: todo.done ? :done : :transparent,
                                border: { color: todo.done ? :done : :muted }) do
        c.text "✓", color: :base, size: 13 if todo.done
      end
      c.text todo.title, color: todo.done ? :muted : :text
    end
  end
end

class Footer < Clayrb::Reactive::Component
  def render(c)
    store = inject(:store)
    c.box(:footer, width: :grow, align_y: :center) do
      n = store.remaining
      c.text "#{n} item#{'s' unless n == 1} left", :muted
    end
  end
end

store = Store.new
["Buy milk", "Write the tutorial", "Water the plants"].each { |title| store.add(title) }
store.todos.first.done = true

Clayrb::Reactive::Web.run(root: App, props: { store: store }, app_options: { theme: DARK })
```

It looks the same as before, apart from the hover highlight on rows (`hover:`
in `TodoItem`). The timer is gone, so the first todo starts out done instead.

**Learn more:** [Components](../guide/components.md) for plain components,
[Reactive components](../guide/reactive.md) for these.

[Next: clicks →](05-events.md)

---
title: "5. Clicks"
description: "Todo tutorial, step 5: event handlers to toggle and delete todos, and per-component state."
---

# 5. Clicks

Time to make it do things: click a row to toggle it, hover over a row to show
a delete button, and clear finished todos from the footer.

## Handlers on elements

In a reactive component, `c.box` takes event handlers: `on_click:`,
`on_press:`, `on_enter:`, `on_leave:`, `on_drag:`, `on_wheel:`, `on_key:`.
A handler is a lambda that takes the event or nothing:

```ruby
c.box(id(:row), :row, on_click: -> { todo.done = !todo.done }) do
  ...
end
```

The handler writes a signal, and the frame redraws because it read
`todo.done`. There's no "refresh the view" step anywhere.

## State that belongs to a component

The delete button should only show while the pointer is over the row. That's
state that belongs to *this row*, not to the model, so it lives in the
component, made in `setup`:

```ruby
class TodoItem < Clayrb::Reactive::Component
  prop :todo

  def setup
    @hover = signal(false)
  end

  def render(c)
    c.box(id(:row), :row, bg: @hover.value ? :surface : :base,
                          on_enter: -> { @hover.value = true },
                          on_leave: -> { @hover.value = false },
                          on_click: -> { todo.done = !todo.done }) do
      ...
      delete_button(c) if @hover.value
    end
  end
end
```

`setup` runs once per instance, and the instance lasts as long as the row
stays on screen. This is why the rows have `key: todo.id`: when a todo above
is deleted, each `@hover` stays with the right row.

## Bubbling and `stop!`

The delete button sits *inside* the row. Pointer events **bubble**: a click on
the button runs the button's `on_click`, then the row's, then any further
out, until one calls `e.stop!`. Without `stop!`, deleting a todo would also
toggle it:

```ruby
c.box(id(:delete), :button, hover: { bg: :surface_hi },
                            on_click: ->(e) { e.stop!; store.remove(todo) }) do
  c.text "delete", color: :danger
end
```

## The whole program

New: `TodoItem#setup`, the handlers, the delete button, and a "clear done"
button in the footer.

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
        c.box(nil, :row) { c.text "Nothing here", :muted } if store.todos.empty?
      end
      c.render Footer
    end
  end
end

class TodoItem < Clayrb::Reactive::Component
  prop :todo

  def setup
    @hover = signal(false)
  end

  def render(c)
    todo = self.todo
    c.box(id(:row), :row, bg: @hover.value ? :surface : :base,
                          on_enter: -> { @hover.value = true },
                          on_leave: -> { @hover.value = false },
                          on_click: -> { todo.done = !todo.done }) do
      c.box(id(:check), :check, bg: todo.done ? :done : :transparent,
                                border: { color: todo.done ? :done : :muted }) do
        c.text "✓", color: :base, size: 13 if todo.done
      end
      c.text todo.title, color: todo.done ? :muted : :text
      c.box(width: :grow)
      delete_button(c, todo) if @hover.value
    end
  end

  private

  def delete_button(c, todo)
    store = inject(:store)
    c.box(id(:delete), :button, hover: { bg: :surface_hi },
                                on_click: ->(e) { e.stop!; store.remove(todo) }) do
      c.text "delete", color: :danger
    end
  end
end

class Footer < Clayrb::Reactive::Component
  def render(c)
    store = inject(:store)
    c.box(:footer, width: :grow, gap: :sm, align_y: :center) do
      n = store.remaining
      c.text "#{n} item#{'s' unless n == 1} left", :muted
      c.box(width: :grow)
      c.box(id(:clear), :button, hover: { bg: :surface }, on_click: -> { store.clear_done }) do
        c.text "clear done"
      end
    end
  end
end

store = Store.new
["Buy milk", "Write the tutorial", "Water the plants", "Learn clayrb"].each { |title| store.add(title) }

Clayrb::Reactive::Web.run(root: App, props: { store: store }, app_options: { theme: DARK })
```

Things to try:

- Delete the first todo while hovering: the next row moves up under the
  pointer and shows *its* delete button.
- Remove `e.stop!` from the delete handler and run it again. The todo is
  toggled as it's deleted. That's harmless here, but it's the kind of bug
  bubbling causes.

**Learn more:** [Events](../guide/reactive.md#events) and
[keys](../guide/reactive.md#state-lives-with-the-instance-keys).

[Next: typing →](06-input.md)

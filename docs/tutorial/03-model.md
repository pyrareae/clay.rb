---
title: "3. The model"
description: "Todo tutorial, step 3: model todos with signals, so the screen follows the data."
---

# 3. The model

The todos are a frozen array. To change them, and have the screen follow,
they need to be **reactive**: when a todo changes, whatever displays it
should know. That's what [signals](../guide/signals.md) do.

## Signals in a nutshell

A signal holds a value and remembers who read it. A computed is a value
derived from signals. An effect re-runs when what it read changes:

```ruby console
include Clayrb::Signals::Methods

todos = signal(["Buy milk"])
count = computed { todos.value.size }
effect { puts "#{count.value} todo(s)" }

todos.value = [*todos.value, "Walk the dog"]
todos.value = [*todos.value, "Water the plants"]
```

clayrb-reactive treats a whole frame as one effect. When a signal the layout
read changes, the frame is built and drawn again. When nothing changes,
nothing runs.

## A reactive model

[`Clayrb::Signals::Attrs`](api:Clayrb::Signals::Attrs) makes this easy for
ordinary classes. `signal_attr` declares an attribute stored in a signal,
with normal `title` / `title=` methods, and `computed_attr` declares a derived
one:

```ruby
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

  signal_attr(:todos) { [] }   # a block: each Store gets its own array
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
```

Two details matter:

- **Replace, don't mutate.** `add` assigns a new array instead of
  `todos << todo`. Changing an array in place isn't a write, so nobody would
  be told. (`todos_signal.mutate { |a| a << todo }` would work too.)
- **`remaining` depends on every todo's `done`**, because computing it read
  them all. Toggling any todo updates it, with no bookkeeping on your part.

Each todo gets an `id`. The next step uses it to tell todos apart.

## Watching it react

Nothing can change the store yet, because there are no event handlers. To
see the screen follow the data anyway, the program below flips the first
todo every second with a timer. `run` returns the host, and
`host.app.every(1) { }` schedules a block on the app:

```ruby
host = Clayrb::Reactive::Web.run(...) { |c| ... }
host.app.every(1) { store.todos.first.done = !store.todos.first.done }
```

The timer only writes a signal. Redrawing is the frame's business: it read
`todo.done` and `store.remaining`, so it's drawn again.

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

store = Store.new
["Buy milk", "Write the tutorial", "Water the plants"].each { |title| store.add(title) }

host = Clayrb::Reactive::Web.run(app_options: { theme: DARK }) do |c|
  c.box(:screen, :screen) do
    c.box(:header, width: :grow, align_y: :center) do
      c.text "todos", :title
    end

    c.box(:field, :field) do
      c.text "What needs doing?", :muted
    end

    c.box(:list, :list, scroll: :vertical) do
      store.todos.each do |todo|
        c.box([:row, todo.id], :row) do
          c.box([:check, todo.id], :check, bg: todo.done ? :done : :transparent,
                                           border: { color: todo.done ? :done : :muted }) do
            c.text "✓", color: :base, size: 13 if todo.done
          end
          c.text todo.title, color: todo.done ? :muted : :text
        end
      end
    end

    c.box(:footer, width: :grow, align_y: :center) do
      n = store.remaining
      c.text "#{n} item#{'s' unless n == 1} left", :muted
    end
  end
end

# Until there are event handlers: flip the first todo every second.
host.app.every(1) { store.todos.first.done = !store.todos.first.done }
```

The checkbox now fills in when its todo is done. The border override
`border: { color: ... }` keeps the style's width and only changes the color.

**Learn more:** [Signals](../guide/signals.md).

[Next: components →](04-components.md)

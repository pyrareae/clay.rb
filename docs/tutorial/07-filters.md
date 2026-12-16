---
title: "7. Filters"
description: "Todo tutorial, step 7: all / active / done filters with a signal and a computed."
---

# 7. Filters

Lists grow. The footer gets three buttons, **all**, **active** and **done**,
that choose which todos the list shows.

## State in the model

Which filter is chosen is one more attribute of the store, and the todos it
lets through are a computed:

```ruby
class Store
  FILTERS = %i[all active done].freeze

  signal_attr :filter, default: :all
  computed_attr(:visible) do
    case filter
    when :active then todos.reject(&:done)
    when :done then todos.select(&:done)
    else todos
    end
  end
  ...
end
```

`visible` reads `filter`, `todos` and (for two of the filters) each todo's
`done`, so it's recalculated when any of those change, and only then.
Toggling a todo while "active" is shown makes it disappear from the list.

The list renders `store.visible` instead of `store.todos`. Keys matter here
again: a row that's filtered out is unmounted, and one that comes back is a
new instance.

## Buttons from data

The filter buttons are a loop over `Store::FILTERS`. Each needs its own id,
and `id(:filter, f)` makes one per filter. The active one is drawn
differently:

```ruby
Store::FILTERS.each do |f|
  active = store.filter == f
  c.box(id(:filter, f), :button, bg: active ? :surface : :mantle, hover: { bg: :surface_hi },
                                 on_click: -> { store.filter = f }) do
    c.text f.to_s, color: active ? :accent : :text
  end
end
```

## The whole program

New: `Store::FILTERS`, `filter`, `visible`, the footer's buttons, and the list
showing `store.visible`.

```ruby run height=380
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

  FILTERS = %i[all active done].freeze

  signal_attr(:todos) { [] }
  signal_attr :filter, default: :all
  computed_attr(:remaining) { todos.count { |t| !t.done } }
  computed_attr(:visible) do
    case filter
    when :active then todos.reject(&:done)
    when :done then todos.select(&:done)
    else todos
    end
  end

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
    @draft = signal("")
  end

  def render(c)
    c.box(:screen, :screen) do
      c.box(:header, width: :grow, align_y: :center) do
        c.text "todos", :title
      end
      c.render TextField, model: @draft, placeholder: "What needs doing? (Enter adds it)",
                          on_submit: lambda { |text|
                            store.add(text)
                            @draft.value = ""
                          }
      c.box(:list, :list, scroll: :vertical) do
        store.visible.each { |todo| c.render TodoItem, key: todo.id, todo: todo }
        c.box(nil, :row) { c.text "Nothing here", :muted } if store.visible.empty?
      end
      c.render Footer
    end
  end
end

class TextField < Clayrb::Reactive::Component
  prop :model
  prop :placeholder, default: ""
  prop :on_submit

  def setup
    @blink = signal(true)
    every(0.5) { @blink.value = !@blink.value if focused?(id(:field)) }
  end

  def render(c)
    text = model.value
    focused = focused?(id(:field))
    c.box(id(:field), :field, focusable: true, focus: { border: { color: :accent } },
                              on_key: ->(e) { key(e) }) do
      if text.empty? && !focused
        c.text placeholder, :muted
      else
        c.text text + (focused && @blink.value ? "|" : " ")
      end
    end
  end

  private

  def key(e)
    if e.char then model.update { |text| text + e.char }
    elsif e.key == :backspace then model.update { |text| text[0...-1] }
    elsif e.key == :enter then on_submit&.call(model.value)
    else return
    end
    @blink.value = true
    e.stop!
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
      Store::FILTERS.each do |f|
        active = store.filter == f
        c.box(id(:filter, f), :button, bg: active ? :surface : :mantle, hover: { bg: :surface_hi },
                                       on_click: -> { store.filter = f }) do
          c.text f.to_s, color: active ? :accent : :text
        end
      end
      c.box(id(:clear), :button, hover: { bg: :surface }, on_click: -> { store.clear_done }) do
        c.text "clear done"
      end
    end
  end
end

store = Store.new
["Buy milk", "Write the tutorial", "Water the plants", "Learn clayrb"].each { |title| store.add(title) }
store.todos.first.done = true

Clayrb::Reactive::Web.run(root: App, props: { store: store }, app_options: { theme: DARK })
```

Choose **active**, then click a todo: it's done, so it leaves the list. That's
the computed at work, with no code in the click handler about filters.

**Learn more:** [computeds](../guide/signals.md#signals-computeds-and-effects).

[Next: finishing touches →](08-finishing.md)

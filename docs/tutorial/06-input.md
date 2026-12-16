---
title: "6. Typing"
description: "Todo tutorial, step 6: a text field component with focus, key handling, a blinking cursor and a signal passed as a prop."
---

# 6. Typing

clay draws text but has no text input, so the app needs its own: a box that
can take keyboard focus, keeps what's typed in a signal, and calls back when
<kbd>Enter</kbd> is pressed.

## Focus and keys

Two options make a box keyboard-aware:

- `focusable: true`: clicking it focuses it, and <kbd>Tab</kbd> moves focus
  between focusable boxes.
- `on_key:`: called with each key while the box (or something inside it) has
  focus.

`focus:` styles a focused box the way `hover:` styles a hovered one:

```ruby
c.box(id(:field), :field, focusable: true, focus: { border: { color: :accent } },
                          on_key: ->(e) { key(e) }) do
  ...
end
```

A key event has `e.char` for typed text, or `e.key` for named keys like
`:enter` and `:backspace`:

```ruby
def key(e)
  if e.char then model.update { |text| text + e.char }
  elsif e.key == :backspace then model.update { |text| text[0...-1] }
  elsif e.key == :enter then on_submit.call(model.value)
  else return
  end
  e.stop!
end
```

`signal.update { |old| new }` sets a signal from its current value.

## Who owns the text?

The field could keep the text in a signal of its own, but then the app
couldn't clear it after adding a todo. So the **app** owns the signal and
passes the signal itself as a prop:

```ruby
# in App
def setup
  provide(:store, store)
  @draft = signal("")
end

c.render TextField, model: @draft, placeholder: "What needs doing?",
                    on_submit: ->(text) { store.add(text); @draft.value = "" }
```

The field reads and writes `model.value`. The app can read it too (to disable
a button while it's empty, say) and reset it. This is Vue's `v-model` in
plain Ruby.

## A blinking cursor

`every(seconds) { }` in `setup` schedules a timer that belongs to the
component and stops when it goes away. A signal flipped twice a second, read
in `render`, makes a cursor:

```ruby
def setup
  @blink = signal(true)
  every(0.5) { @blink.value = !@blink.value if focused?(id(:field)) }
end
```

Between ticks nothing runs at all. The app draws two frames a second while
the field has focus, and none while it doesn't.

## The whole program

New: the `TextField` component, and `@draft` in `App`. Click the field and
type, then press <kbd>Enter</kbd>.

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
        store.todos.each { |todo| c.render TodoItem, key: todo.id, todo: todo }
        c.box(nil, :row) { c.text "Nothing here", :muted } if store.todos.empty?
      end
      c.render Footer
    end
  end
end

# A single-line text input bound to a signal (`model:`).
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
    @blink.value = true # keep the cursor visible while typing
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
      c.box(id(:clear), :button, hover: { bg: :surface }, on_click: -> { store.clear_done }) do
        c.text "clear done"
      end
    end
  end
end

store = Store.new
["Buy milk", "Write the tutorial", "Water the plants"].each { |title| store.add(title) }

Clayrb::Reactive::Web.run(root: App, props: { store: store }, app_options: { theme: DARK })
```

This is a minimal field: no cursor movement, no selection. Making it
fuller is a good exercise. Try <kbd>←</kbd>/<kbd>→</kbd> with a `@cursor`
signal holding a position in the text.

**Learn more:** [Focus and keys](../guide/reactive.md#focus-and-keys) and
[timers](../guide/reactive.md#timers-and-lifecycle).

[Next: filters →](07-filters.md)

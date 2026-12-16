---
title: "8. Finishing touches"
description: "Todo tutorial, step 8: a light theme switched at runtime, saving todos to localStorage with an effect, and running the app outside the browser."
---

# 8. Finishing touches

Two last features: a light theme, and todos that survive a page reload.

## A light theme

Every color in the app is a token, so a light theme only has to say what the
tokens mean in it. `merge` makes a child theme that inherits the rest (sizes,
styles):

```ruby
LIGHT = DARK.merge(colors: { base: "#eff1f5", mantle: "#e6e9ef", surface: "#ccd0da", surface_hi: "#bcc0cc",
                             muted: "#8c8fa1", text: "#4c4f69", accent: "#1e66f5", done: "#40a02b",
                             danger: "#d20f39" })
```

Which theme is in use is app state, so it's a signal. `c.with_theme(theme) { }`
builds everything inside the block with that theme:

```ruby
def render(c)
  c.with_theme(@dark.value ? DARK : LIGHT) do
    c.box(:screen, :screen) do
      ...
    end
  end
end
```

Switching themes costs nothing per frame: each style is compiled once per
theme it's used with, and both are cached after the first switch.

## Saving with an effect

Saving is a side effect of the data changing, and an
[effect](../guide/signals.md#signals-computeds-and-effects) is a block that
re-runs when what it read changes. This one reads every todo, through
`store.dump`:

```ruby
def setup
  ...
  effect { STORAGE.setItem(SAVE_KEY, store.dump) }
end
```

Add, toggle, rename or delete a todo, and it saves. An effect made in
`setup` belongs to the component, so it stops when the app does. There's no
save button and no "dirty" flag.

`STORAGE` is the browser's `localStorage`, reached through ruby.wasm's
[`js` gem](https://github.com/ruby/ruby.wasm/tree/main/packages/gems/js):

```ruby
require "js"
STORAGE = JS.global[:localStorage]
saved = STORAGE.getItem(SAVE_KEY)   # JS::Null if there's nothing saved yet
```

## The whole program

New: `LIGHT`, the theme button in the header, `Store#dump` and `#load`, and
the saving effect. Add a todo, then reload the page.

```ruby run height=400
require "clayrb/reactive/web"
require "js"
require "json"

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
LIGHT = DARK.merge(colors: { base: "#eff1f5", mantle: "#e6e9ef", surface: "#ccd0da", surface_hi: "#bcc0cc",
                             muted: "#8c8fa1", text: "#4c4f69", accent: "#1e66f5", done: "#40a02b",
                             danger: "#d20f39" })

STORAGE = JS.global[:localStorage]
SAVE_KEY = "clayrb-tutorial-todos"

class Todo
  extend Clayrb::Signals::Attrs

  attr_reader :id
  signal_attr :title
  signal_attr :done, default: false

  def initialize(id, title, done: false)
    @id = id
    self.title = title
    self.done = done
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

  def add(title, done: false)
    title = title.strip
    return if title.empty?

    self.todos = [*todos, Todo.new(@next_id += 1, title, done: done)]
  end

  def remove(todo) = self.todos = todos.reject { |t| t.equal?(todo) }
  def clear_done = self.todos = todos.reject(&:done)

  def dump = JSON.generate(todos.map { |t| { title: t.title, done: t.done } })
  def load(json) = JSON.parse(json).each { |t| add(t["title"], done: t["done"]) }
end

class App < Clayrb::Reactive::Component
  prop :store

  def setup
    provide(:store, store)
    @draft = signal("")
    @dark = signal(true)
    effect { STORAGE.setItem(SAVE_KEY, store.dump) }
  end

  def render(c)
    c.with_theme(@dark.value ? DARK : LIGHT) do
      c.box(:screen, :screen) do
        c.box(:header, width: :grow, align_y: :center) do
          c.text "todos", :title
          c.box(width: :grow)
          c.box(id(:theme), :button, hover: { bg: :surface }, on_click: -> { @dark.value = !@dark.value }) do
            c.text @dark.value ? "light" : "dark", :muted
          end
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
saved = STORAGE.getItem(SAVE_KEY)
if saved == JS::Null
  ["Buy milk", "Write the tutorial", "Water the plants"].each { |title| store.add(title) }
else
  store.load(saved.to_s)
end

Clayrb::Reactive::Web.run(root: App, props: { store: store })
```

## Outside the browser

Nothing above the last few lines knows it's in a browser, apart from
`localStorage`. To run the app in a terminal or a desktop window, change the
host:

```ruby
require "clayrb/reactive/terminal"
Clayrb::Reactive::Terminal.run(root: App, props: { store: store })

# or
require "clayrb/reactive/raylib"
Clayrb::Reactive::Raylib.run(root: App, props: { store: store }, title: "todos", width: 640, height: 480)
```

Two things need adapting:

- **Sizes.** In a terminal the unit is a character cell, so padding 16
  would be 16 columns. Give the terminal a theme with its own sizes,
  `DARK.merge(sizes: { xs: 0, sm: 0, md: 1, lg: 1, ... })`, and turn the
  checkbox's fixed `18` into a size token too.
- **Saving.** Swap `localStorage` for a file: `File.write(path, store.dump)`
  in the same effect.

The repository's
[`examples/reactive_todo`](https://github.com/pyrareae/clay.rb/tree/main/examples/reactive_todo)
is a sibling of this app, set up to run in a terminal, a raylib window and
the browser.

## Where to go from here

You've used nearly all of clayrb: layout, styles, themes, signals,
components, events, focus, timers and effects. Some ideas to take the app
further:

- **Editing**: double-click a title to edit it. `on_click` gets
  `e.clicks == 2`, and the `TextField` can be reused with a signal holding the
  title.
- **Keyboard navigation**: ↑/↓ to move a selection, space to toggle. See the
  [picker example](../guide/reactive.md#focus-and-keys).
- **Drag to reorder**: `on_drag:` with `e.dy`, as in the
  [cards example](../guide/reactive.md#events).
- **Undo**: keep a history of `todos` arrays. Each write replaces the array,
  so the old ones are still intact.

The [API reference](../api/index.html) documents every class and option.

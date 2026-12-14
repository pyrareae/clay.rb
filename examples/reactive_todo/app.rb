# frozen_string_literal: true

require "clayrb/reactive"

# A todo list built with clayrb-reactive. Renderer-agnostic: the mains pass
# a Theme with the unit size (terminal: 1 cell, raylib: pixels).
module ReactiveTodo
  C = Clayrb::Color
  BASE = C["#1e1e2e"]
  MANTLE = C["#181825"]
  SURFACE0 = C["#313244"]
  SURFACE1 = C["#45475a"]
  OVERLAY = C["#7f849c"]
  TEXT = C["#cdd6f4"]
  BLUE = C["#89b4fa"]
  GREEN = C["#a6e3a1"]
  RED = C["#f38ba8"]

  # Sizes per renderer.
  Theme = Data.define(:u, :text, :title) do
    def half = [u / 2, 1].max
    def quarter = u > 1 ? u / 4 : 0
    # Borders are drawn inside a box: in a terminal they'd cover a 1-row text.
    def borders? = u > 1
  end
  TERMINAL = Theme.new(u: 1, text: 1, title: 1)
  RAYLIB = Theme.new(u: 8, text: 18, title: 26)

  # The model: plain Ruby with reactive attributes.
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

    def initialize(titles = [])
      @next_id = 0
      titles.each { |t| add(t) }
    end

    def add(title)
      title = title.strip
      return if title.empty?

      self.todos = [*todos, Todo.new(@next_id += 1, title)]
    end

    def remove(todo) = self.todos = todos.reject { |t| t.equal?(todo) }
    def clear_done = self.todos = todos.reject(&:done)
  end

  # Root component.
  class App < Clayrb::Reactive::Component
    prop :theme
    prop :store
    prop :clock, default: -> { Time.now }

    def setup
      provide(:theme, theme)
      provide(:store, store)
      @now = signal(clock.call)
      every(1) { @now.value = clock.call }
      @draft = signal("")
    end

    def render(c)
      t = theme
      c.box(:root, width: :grow, height: :grow, direction: :column, bg: MANTLE, padding: t.u, gap: t.u) do
        c.box(width: :grow, direction: :row, align_y: :center) do
          c.text "todos", color: BLUE, size: t.title
          c.box(width: :grow)
          c.text @now.value.strftime("%H:%M:%S"), color: OVERLAY, size: t.text
        end
        c.render TextField, model: @draft, placeholder: "What needs doing? (Enter adds)",
                            on_submit: lambda { |text|
                              store.add(text)
                              @draft.value = ""
                            }
        c.box(:list, width: :grow, height: :grow, direction: :column, bg: BASE, radius: t.half,
                     scroll: :vertical, padding: t.quarter) do
          store.visible.each { |todo| c.render TodoItem, key: todo.id, todo: todo }
          c.text "nothing here", color: OVERLAY, size: t.text if store.visible.empty?
        end
        c.render Footer
      end
    end
  end

  # A single-line text input bound to a signal (`model:`), like v-model.
  class TextField < Clayrb::Reactive::Component
    prop :model
    prop :placeholder, default: ""
    prop :on_submit

    def setup
      @blink = signal(true)
      every(0.5) { @blink.value = !@blink.value if focused?(id(:field)) }
      on_mount { focus(id(:field)) }
    end

    def render(c)
      t = inject(:theme)
      text = model.value
      focused = focused?(id(:field))
      look, focus_look = if t.borders?
                           [{ bg: BASE, border: { color: SURFACE0, width: 1 } }, { border: { color: BLUE, width: 1 } }]
                         else
                           [{ bg: BASE }, { bg: SURFACE0 }]
                         end
      c.box(id(:field), width: :grow, padding: [t.quarter, t.half], radius: t.half, **look, focus: focus_look,
                        focusable: true, on_key: method(:key)) do
        if text.empty? && !focused
          c.text placeholder, color: OVERLAY, size: t.text
        else
          c.text text + (focused && @blink.value ? "_" : " "), color: TEXT, size: t.text
        end
      end
    end

    private

    def key(e)
      if e.char
        model.update { _1 + e.char }
      elsif e.key == :backspace
        model.update { _1[0...-1] }
      elsif e.key == :enter
        on_submit&.call(model.value)
      else
        return
      end
      @blink.value = true
      e.stop!
    end
  end

  # One row. Hover state is local to each instance; `key: todo.id` keeps it
  # attached to the right todo when the list changes.
  class TodoItem < Clayrb::Reactive::Component
    prop :todo

    def setup
      @hover = signal(false)
    end

    def render(c)
      t = inject(:theme)
      store = inject(:store)
      todo = self.todo
      c.box(id(:row), width: :grow, direction: :row, gap: t.u, padding: [t.quarter, t.half], align_y: :center,
                      bg: @hover.value ? SURFACE0 : BASE, radius: t.half,
                      on_enter: -> { @hover.value = true }, on_leave: -> { @hover.value = false },
                      on_click: ->(e) { todo.done = !todo.done if e.clicks == 1 }) do
        c.text todo.done ? "[x]" : "[ ]", color: todo.done ? GREEN : OVERLAY, size: t.text
        c.text todo.title, color: todo.done ? OVERLAY : TEXT, size: t.text
        c.box(width: :grow)
        if @hover.value
          c.box(id(:delete), padding: [0, t.half], radius: t.half, hover: { bg: SURFACE1 },
                             on_click: ->(e) { e.stop!; store.remove(todo) }) do
            c.text "delete", color: RED, size: t.text
          end
        end
      end
    end
  end

  class Footer < Clayrb::Reactive::Component
    def render(c)
      t = inject(:theme)
      store = inject(:store)
      c.box(:footer, width: :grow, direction: :row, gap: t.u, align_y: :center) do
        n = store.remaining
        c.text "#{n} item#{'s' unless n == 1} left", color: OVERLAY, size: t.text
        c.box(width: :grow)
        Store::FILTERS.each do |f|
          active = store.filter == f
          c.box([:filter, f], padding: [0, t.half], radius: t.half, bg: active ? SURFACE1 : MANTLE,
                              hover: { bg: SURFACE0 }, on_click: -> { store.filter = f }) do
            c.text f.to_s, color: active ? BLUE : TEXT, size: t.text
          end
        end
        c.box(:clear, padding: [0, t.half], radius: t.half, hover: { bg: SURFACE0 },
                      on_click: -> { store.clear_done }) do
          c.text "clear done", color: TEXT, size: t.text
        end
      end
    end
  end
end

---
title: Reactive components
description: clayrb-reactive, components with state, props, event handlers, focus and keys, timers, lifecycle, provide/inject, and frames drawn on demand.
---

# Reactive components

[clayrb-reactive](api:Clayrb::Reactive) puts [signals](signals.md) and clay
together:

- **Components with state.** A component's `setup` runs once, and its
  signals survive from frame to frame.
- **Event handlers on elements**: `on_click:`, `on_drag:`, `on_key:` and more,
  instead of hit-testing ids after the fact.
- **Frames on demand.** A frame is built and drawn only when a signal it read
  changed, the pointer moved onto a different element, or the window was
  resized. An idle app does nothing at all.

clay is still immediate mode underneath: nothing is diffed. The whole frame is
one tracked effect. When anything it read changes, it runs again and declares
the tree again.

## A component

```ruby run height=200
require "clayrb/reactive/web"

class Counter < Clayrb::Reactive::Component
  prop :label, default: "Count"
  prop :step, default: 1

  def setup
    @count = signal(0)
    @double = computed { @count.value * 2 }
  end

  def render(c)
    c.box(id(:button), padding: [8, 14], radius: 6, bg: "#313244", hover: { bg: "#45475a" },
                       on_click: -> { @count.value += step }) do
      c.text "#{label}: #{@count.value} (doubled: #{@double.value})", color: "#cdd6f4"
    end
  end
end

class Counters < Clayrb::Reactive::Component
  def render(c)
    c.box(:root, width: :grow, height: :grow, padding: 16, gap: 12, direction: :column) do
      c.render Counter
      c.render Counter, label: "By fives", step: 5
    end
  end
end

Clayrb::Reactive::Web.run(root: Counters)
```

- **`setup`** runs once per instance, before its first render. Make its
  state there: `signal`, `computed`, `effect` and `watch` are available as
  methods, and everything made in `setup` is disposed when the component goes
  away.
- **`render(c)`** runs every frame the app draws. `c` is the builder you know
  from the [layout guide](layout.md), with more options for events.
- **`prop :name, default:`** declares a prop and a reader for it. Props are
  reactive, so a `computed` in `setup` that reads one follows it. Passing a
  prop that wasn't declared raises.
- **`id(:part)`** gives an element id unique to the instance. The two
  counters above both have an `id(:button)`, and they don't collide.

`Clayrb::Reactive::Web.run(root: Counters)` mounts the root component on the
page's canvas. In a terminal it's `Clayrb::Reactive::Terminal.run(root:
Counters)`, and in a window `Clayrb::Reactive::Raylib.run(root: Counters)`.
See [Running it](hosts.md).

## Events

Every `c.box` takes handler options. Handlers receive an
[`Event`](api:Clayrb::Reactive::Event), or nothing if the lambda takes no
arguments.

| option | fires when | useful event fields |
|---|---|---|
| `on_click:` | pressed and released over the element | `clicks` (2 for a double click) |
| `on_press:`, `on_release:` | the button goes down / up over it | `x`, `y` |
| `on_enter:`, `on_leave:` | the pointer moves onto / off it (doesn't bubble) | |
| `on_drag:` | pressed here, then moved, wherever the pointer goes | `phase` (`:start`, `:move`, `:end`), `dx`, `dy` from the start |
| `on_wheel:` | the wheel turns over it | `dx`, `dy` |
| `on_key:` | a key or text arrives while it, or something focusable inside it, has focus | `key`, `char`, `mods` |

Pointer and key events **bubble** from the innermost element outward until a
handler calls `e.stop!`. Handlers run batched, so ten writes cause one frame.

```ruby run height=260
require "clayrb/reactive/web"

class Card < Clayrb::Reactive::Component
  prop :label
  prop :color
  prop :start

  def setup
    @pos = signal(start)
    @dragging = signal(false)
  end

  def render(c)
    x, y = @pos.value
    c.box(id(:card), floating: { offset: [x, y] }, padding: [12, 16], radius: 8, bg: color,
                     border: { color: @dragging.value ? "#f5e0dc" : color, width: 2 },
                     on_drag: ->(e) { drag(e) }) do
      c.text label, color: "#1e1e2e"
    end
  end

  private

  def drag(e)
    case e.phase
    when :start
      @origin = @pos.value
      @dragging.value = true
    when :move then @pos.value = [@origin[0] + e.dx, @origin[1] + e.dy]
    when :end then @dragging.value = false
    end
  end
end

class Board < Clayrb::Reactive::Component
  def render(c)
    c.box(:board, width: :grow, height: :grow) do
      c.text "Drag the cards around", color: "#7f849c"
      c.render Card, label: "Drag me", color: "#89b4fa", start: [40, 60]
      c.render Card, label: "Me too", color: "#a6e3a1", start: [240, 120]
    end
  end
end

Clayrb::Reactive::Web.run(root: Board)
```

## State lives with the instance: keys

A reactive component keeps its instance (and its signals) for as long as each
frame renders it **in the same place**: same class, same parent component,
same position among its siblings. A frame that doesn't render it unmounts it.

In a list that changes order, position isn't identity. Give each item a
`key:`, like Vue's `:key` or React's `key`:

```ruby run height=280
require "clayrb/reactive/web"

class Person < Clayrb::Reactive::Component
  prop :name

  def setup
    @clicks = signal(0)
  end

  def render(c)
    c.box(id(:row), width: :grow, padding: [6, 10], radius: 6, bg: "#313244", hover: { bg: "#45475a" },
                    on_click: -> { @clicks.value += 1 }) do
      c.text name, color: "#cdd6f4"
      c.box(width: :grow)
      c.text "clicked #{@clicks.value}×", color: "#9399b2"
    end
  end
end

class People < Clayrb::Reactive::Component
  def setup
    @names = signal(%w[Ada Grace Edsger Barbara])
    @keyed = signal(true)
  end

  def render(c)
    c.box(:root, width: :grow, height: :grow, padding: 12, gap: 6, direction: :column,
                 text: { color: "#cdd6f4", size: 14 }) do
      c.box(gap: 8) do
        button(c, :rotate, "Rotate the list") { @names.value = @names.value.rotate }
        button(c, :keyed, @keyed.value ? "key: name (on)" : "key: name (off)") { @keyed.value = !@keyed.value }
      end
      @names.value.each do |name|
        c.render Person, key: (name if @keyed.value), name: name
      end
    end
  end

  private

  def button(c, name, label, &action)
    c.box(id(name), padding: [4, 10], radius: 6, bg: "#45475a", hover: { bg: "#585b70" }, on_click: action) do
      c.text label
    end
  end
end

Clayrb::Reactive::Web.run(root: People)
```

Click a few names, then rotate. With keys, each count stays with its name.
Turn keys off and rotate again: the counts stay in place while the names move
past them.

## Focus and keys

`focusable: true` makes an element focusable: clicking it focuses it, and
<kbd>Tab</kbd> / <kbd>Shift</kbd>+<kbd>Tab</kbd> cycle through focusable
elements in the order they were declared. `focus:` takes options to apply
while it's focused, like `hover:`. `on_key:` gets keys while the element (or
something inside it) has focus:

```ruby run height=260
require "clayrb/reactive/web"

class Picker < Clayrb::Reactive::Component
  ITEMS = ["Layout", "Styles", "Components", "Themes", "Signals"].freeze

  def setup
    @selected = signal(0)
    @chosen = signal(nil)
    on_mount { focus(id(:list)) }
  end

  def render(c)
    c.box(:root, width: :grow, height: :grow, padding: 12, gap: 12, text: { color: "#cdd6f4" }) do
      c.box(id(:list), width: 220, padding: 4, gap: 2, direction: :column, radius: 6, bg: "#181825",
                       border: { color: "#45475a", width: 1 }, focus: { border: { color: "#89b4fa", width: 2 } },
                       focusable: true, on_key: ->(e) { key(e) }) do
        ITEMS.each_with_index do |item, i|
          c.box(id(:item, i), width: :grow, padding: [4, 8], radius: 4, bg: i == @selected.value ? "#45475a" : "#181825",
                              on_click: -> { @selected.value = i }) do
            c.text item
          end
        end
      end
      c.box(direction: :column, gap: 6) do
        c.text focused?(id(:list)) ? "↑ ↓ to move, Enter to choose" : "Click the list to focus it", color: "#9399b2"
        c.text "Chose: #{@chosen.value || '-'}"
      end
    end
  end

  private

  def key(e)
    case e.key
    when :up then @selected.value = (@selected.value - 1) % ITEMS.size
    when :down then @selected.value = (@selected.value + 1) % ITEMS.size
    when :enter then @chosen.value = ITEMS[@selected.value]
    else return
    end
    e.stop!
  end
end

Clayrb::Reactive::Web.run(root: Picker)
```

- Key events go to the focused element first and bubble out from there,
  then to app-wide handlers registered with `app.on_key { |e| }`.
- `e.key` is a Symbol for named keys (`:enter`, `:up`, `:backspace`,
  `:tab`, ...) and for <kbd>Ctrl</kbd>/<kbd>Alt</kbd> + letter (`:a` with
  `e.ctrl?`). Typed text arrives as `e.char` instead, with `e.key` nil.
- `focus(id)` moves focus from code, and `focused?(id)` is tracked, so a
  frame that reads it redraws when focus moves.

## Timers and lifecycle

`every(seconds) { }` and `after(seconds) { }` schedule timers owned by the
component. `on_mount { }` runs after the component's first frame has been
laid out, and `on_unmount { }` when a frame no longer renders it. Timers,
effects and watchers made in `setup` stop on unmount by themselves.

```ruby run height=150
require "clayrb/reactive/web"

class Stopwatch < Clayrb::Reactive::Component
  def setup
    @tenths = signal(0)
    every(0.1) { @tenths.value += 1 }
    on_mount { puts "stopwatch mounted" }
    on_unmount { puts "stopwatch unmounted after #{@tenths.value / 10.0}s" }
  end

  def render(c)
    c.text format("%.1f s", @tenths.value / 10.0), color: "#a6e3a1", size: 28
  end
end

class Demo < Clayrb::Reactive::Component
  def setup
    @running = signal(true)
  end

  def render(c)
    c.box(:root, width: :grow, height: :grow, padding: 16, gap: 16, align_y: :center) do
      c.box(id(:toggle), padding: [6, 12], radius: 6, bg: "#45475a", hover: { bg: "#585b70" },
                         on_click: -> { @running.value = !@running.value }) do
        c.text @running.value ? "Remove it" : "Add it", color: "#cdd6f4"
      end
      c.render Stopwatch if @running.value
    end
  end
end

Clayrb::Reactive::Web.run(root: Demo)
```

Removing the stopwatch unmounts it, which stops its timer. Adding it again
creates a new instance that starts from zero.

## Passing values down: provide and inject

Props are passed one level at a time. For something many components need,
like the app's store or theme, a component can `provide(key, value)` it to
all of its descendants, and any of them can `inject(key)` it (Vue's
provide/inject, Solid's context):

```ruby
class App < Clayrb::Reactive::Component
  prop :store

  def setup = provide(:store, store)

  def render(c) = c.render(Toolbar)
end

class Toolbar < Clayrb::Reactive::Component
  def render(c)
    store = inject(:store)        # inject(:store, default) if it may be missing
    c.text "#{store.count} items"
  end
end
```

`app.provide(key, value)` sets app-wide values.

## Layouts that depend on their own size

`c.bounds(id)` returns an element's position and size from the last frame,
and it's tracked. If the bounds are different after the frame, another frame
is drawn, until they settle. Use it for things like "how many rows fit".

## Things to know

- A change re-runs every component's `render`, because clay lays out whole
  frames. Keep `render` cheap: do the work in computeds.
- `hover:` and `c.hovered?` read clay directly. Moving the pointer to a
  different element draws a frame, and moving within the same element
  doesn't.
- Handlers are dispatched against the last *completed* frame, the same
  layout clay hit-tests, so they always match what's on screen.

## What's next

[Running it](hosts.md) shows the terminal, raylib and browser hosts, and how
to drive an app from a loop of your own. Or start the
[tutorial](../tutorial/index.md), which builds a complete app with all of
this.

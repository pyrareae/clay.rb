# clayrb-reactive

A Vue/Solid-style reactive layer for [clayrb](../clayrb): components whose
state survives frames, signals ([clayrb-signals](../clayrb-signals)), event
handlers on elements, keyboard focus, timers, and frames that are only built
and drawn when something they depend on changed.

clay is immediate mode: every frame declares the whole tree. So this layer
doesn't diff anything. The whole frame is one tracked effect, and what
reactivity buys is:

- **On-demand frames**: idle apps don't lay out or draw. A frame runs when a
  signal it read changes, when input changes what's under the pointer, or on
  resize, focus change, or a `c.bounds` value that moved.
- **State next to the UI**: `setup` runs once per component instance;
  `render` every frame.
- **Handlers next to elements** instead of hit-testing ids after the fact.

```ruby
require "clayrb/reactive"
require "clayrb/reactive/terminal" # or "clayrb/reactive/raylib"

class Counter < Clayrb::Reactive::Component
  prop :label, default: "Count"

  def setup
    @count = signal(0)
    @double = computed { @count.value * 2 }
    every(1) { @count.value += 1 }       # cancelled on unmount
  end

  def render(c)
    c.box(id(:button), padding: [0, 1], bg: :blue, hover: { bg: :red },
                       on_click: ->(e) { @count.value += e.clicks }) do
      c.text "#{label}: #{@count.value} (x2 = #{@double.value})"
    end
  end
end

Clayrb::Reactive::Terminal.run(root: Counter, props: { label: "Ticks" })
```

See [`examples/reactive_todo.rb`](../../examples/reactive_todo.rb) for a fuller
app (text input, keyed list items, provide/inject, filters) that runs in a
terminal or a raylib window, and
[`examples/reactive_file_browser.rb`](../../examples/reactive_file_browser.rb)
for the file browser example ported to it: same model and screen, with
handlers on elements instead of a hit-test chain, computeds instead of
manual caches, and a watcher + timer for the image settle delay.

## Components

- `prop :name, default:` declares a prop and a reactive reader. Unknown props
  raise.
- `setup` runs once. Anything it creates (`signal`, `computed`, `effect`,
  `watch`, `every`/`after`, `on_cleanup`) belongs to the instance and is
  stopped when it unmounts.
- `render(c, &children)` runs every frame. A block passed to `c.render` comes
  in as `children`.
- Lifecycle: `on_mount { }` runs after the first frame it was laid out in
  (children first). `on_unmount { }` runs when a frame no longer renders it.
- Identity: the same class at the same place under the same parent
  component. Use `c.render Item, key: item.id` in lists, like Vue's `:key`.
- `id(:part)` is an element id unique to the instance.
- `provide(key, value)` / `inject(key, default)` pass values down the tree,
  like Vue's provide/inject or Solid's context. `App#provide` sets app-wide
  values.

## Elements

`c.box` takes everything `Clayrb::Builder#box` does, plus:

| option | when |
|---|---|
| `on_click:` | pressed and released over the element; `e.clicks` is 2 for a double click |
| `on_press:` / `on_release:` | button down / up |
| `on_enter:` / `on_leave:` | pointer moves onto / off the element (doesn't bubble) |
| `on_drag:` | pressed here, then moved: `e.phase` (`:start`, `:move`, `:end`) and `e.dx`/`e.dy` from the start |
| `on_wheel:` | wheel over it; `e.stop!` keeps clay scroll containers from scrolling |
| `on_key:` | key/text while it, or a focusable element inside it, has focus |
| `focusable:` | a click focuses it; Tab / Shift+Tab cycle |
| `focus:` | option Hash applied while focused, like `hover:` |

- Handlers take an `Event`, or no arguments.
- Pointer and key events bubble outward until `e.stop!`. Key events reach
  `app.on_key { }` handlers last.
- Handlers run batched and untracked.
- Dispatch uses the last completed frame, the same one clay hit-tests, so
  handlers always match what's on screen.

`c.focused?(id)` and `c.bounds(id)` are tracked, so a frame that reads them
redraws when they change. `c.bounds` lets a layout depend on its own size:
another frame is drawn until the bounds stop changing.

## Running it

`Clayrb::Reactive::Terminal.run` and `Clayrb::Reactive::Raylib.run` run the
loop: input, then `app.tick`, then `app.frame` if `app.dirty?`, then sleep
until input or `app.next_timeout`. The terminal host sleeps in `select` and
uses no CPU when idle. The raylib host polls input at the window's FPS
without drawing.

For a loop of your own:

```ruby
app = Clayrb::Reactive::App.new(width:, height:, measure_text: renderer, root: MyApp)
app.on_wake = -> { wake_my_loop }   # called (from any thread) when a frame or posted work is due
loop do
  app.pointer(x, y, down: pressed)   # when the pointer moves or the button changes
  app.wheel(dx, dy); app.key(:enter, mods: [:ctrl]); app.text("a")
  app.tick                           # due timers, blocks from app.post
  draw(app.frame) if app.dirty?
  wait_for_input(app.next_timeout)   # nil: nothing scheduled
end
```

`app.post { }` is the way in from other threads (e.g. background loading).
An `App` can stand in for a `Clayrb::UI` in `Clayrb::Raylib::Window#step(app, input: false)`.

## Limits and next steps

- One effect per frame: a change re-runs every component's `render`, which
  is how clay works anyway. Skipping unchanged subtrees would need a
  record/replay API in clayrb-core.
- Hover styles (`hover:`) and `c.hovered?` read clay directly. A pointer that
  moves to a different element triggers a frame; moving within the same
  element doesn't.
- After a frame raises, clay's hit-test data is from the partial frame until
  the next good one.
- No text-editing widget yet (the todo example has a minimal one), no
  animation helpers (use `every`).

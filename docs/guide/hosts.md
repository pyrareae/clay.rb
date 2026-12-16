---
title: Running it
nav_title: Running it
description: Renderers and hosts, terminal, raylib and the browser, plus driving a reactive app from your own loop and embedding clayrb in a web page.
---

# Running it

A layout needs two things from where it runs: a way to **measure text** while
clay lays out, and a way to **draw** the render commands that come out. A
renderer provides both. A **host** adds the loop around them: input, frames
and timers.

## Plain clayrb: you own the loop

With just the DSL, you build frames when you want them and hand the commands
to a renderer:

```ruby
require "clayrb"
require "clayrb/terminal"

renderer = Clayrb::Terminal::Renderer.new(width: 80, height: 24)
ui = Clayrb::UI.new(width: 80, height: 24, measure_text: renderer)

draw = ->(selected) do
  commands = ui.layout do |c|
    c.box(:root, width: :grow, height: :grow, direction: :column, padding: 1) do
      %w[one two three].each_with_index do |item, i|
        c.text item, color: i == selected ? :yellow : :white
      end
    end
  end
  print renderer.to_ansi(commands)
end
```

Feed input in before a frame with `ui.pointer(x, y, down:)`,
`ui.scroll(dx, dy, dt:)` and `ui.resize(w, h)`. After it, `ui.bounds(:id)` and
`ui.pointer_over?(:id)` say what ended up where.

| renderer | gem | units | draws with |
|---|---|---|---|
| `Clayrb::Terminal::Renderer` | clayrb-terminal | character cells | `to_ansi(commands)`, `to_plain(commands)` |
| `Clayrb::Raylib::Renderer` | clayrb-raylib | pixels (HiDPI aware) | a raylib window; `Clayrb::Raylib.run { \|window\| }` |
| `Clayrb::Web::Renderer` | clayrb-web | CSS pixels | a `<canvas>`, from Ruby in ruby.wasm |

Renderers know nothing about the DSL, so a renderer for another backend only
has to implement `measure_text(text, config)` and draw the commands.

## Reactive apps: the host owns the loop

For a [reactive](reactive.md) app, a host runs the whole loop:

```ruby
require "clayrb/reactive/terminal"
Clayrb::Reactive::Terminal.run(root: App, props: { store: store })

require "clayrb/reactive/raylib"
Clayrb::Reactive::Raylib.run(root: App, title: "My app", width: 800, height: 600, fonts: ["Inter.ttf"])

require "clayrb/reactive/web"
Clayrb::Reactive::Web.run("#app", root: App, background: "#1e1e2e")
```

The terminal host sleeps in `select` and uses no CPU while idle. The raylib
host polls input at the window's frame rate but only lays out and draws when
something changed. The browser host returns at once, because the browser owns
the event loop.

### Your own loop

[`Clayrb::Reactive::App`](api:Clayrb::Reactive::App) is the app without a
host, for embedding it in a loop you already have:

```ruby
app = Clayrb::Reactive::App.new(width: 800, height: 600, measure_text: renderer, root: App)
app.on_wake = -> { wake_my_loop }    # a frame or posted work is due (any thread)

loop do
  app.pointer(x, y, down: pressed)   # when the pointer moves or the button changes
  app.key(:enter, mods: [:ctrl])     # named keys
  app.text("a")                      # typed text
  app.tick                           # due timers, blocks from app.post
  draw(app.frame) if app.dirty?
  wait_for_input(app.next_timeout)   # nil: nothing scheduled
end
```

`app.post { }` is how other threads hand work to the UI thread (say, results
of background loading).

## In the browser

clayrb-web runs Ruby, clayrb and your app inside
[ruby.wasm](https://github.com/ruby/ruby.wasm). clayrb-core's C extension,
with clay, is compiled to WebAssembly and linked into the Ruby binary. Every
example on this site runs that way.

Build it from the repository (the first build compiles Ruby for WebAssembly,
which takes a while; later builds only relink):

```sh
bundle exec rake web:build   # ruby.wasm + page + demos into web/dist
bundle exec rake web:serve   # http://localhost:8000/?demo=todo
```

Then load it in a page with `boot()` from `clayrb-web.js`. Your Ruby files
are mounted at `/app`, and the first one is required:

```html
<canvas id="app" style="width: 100vw; height: 100vh"></canvas>
<script type="module">
  import { boot } from "./clayrb-web.js";
  await boot({ wasm: "./ruby.wasm", base: "./app/", files: ["main.rb", "lib/widgets.rb"] });
</script>
```

```ruby
# main.rb
require "clayrb/reactive/web"
require_relative "lib/widgets"

Clayrb::Reactive::Web.run("#app", root: Widgets::App, background: "#1e1e2e",
                                  fonts: ["Inter, sans-serif", "ui-monospace, monospace"])
```

Window options (`Clayrb::Reactive::Web.run` passes them through):

| option | |
|---|---|
| `fonts:` | CSS font-family lists, indexed by `font:` id. Text is measured with the canvas's `measureText`. If you use a web font, wait for `document.fonts.ready` before booting. |
| `background:` | CSS color the canvas is cleared to (default: transparent) |
| `capture_wheel:` | `true` (default): the wheel always goes to the layout. `:focused`: only while the canvas has focus, for a canvas inside a scrolling page, like the examples here. |
| `scroll_speed:` | multiplier for wheel deltas |

The canvas is drawn at `devicePixelRatio`, so text stays sharp, and it follows
its CSS size. `host.stop` stops a reactive app, and `host.window.close`
detaches it from the page, for tearing one down and mounting another (this
site does that each time you press Run).

Without clayrb-reactive, `Clayrb::Web.window("#app")` gives a window to drive
a `Clayrb::UI` yourself, with `window.animate(ui) { |c| ... }` to build a
frame on every animation frame.

There are limits: ruby.wasm has no threads and no real filesystem (only the
files you mounted, read-only), and it's about 8 MB gzipped. See
[`web/README.md`](https://github.com/pyrareae/clay.rb/blob/main/web/README.md)
for how frames get to the canvas and other details.

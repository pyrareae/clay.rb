# clayrb in the browser

Ruby, clayrb and your app run inside [ruby.wasm](https://github.com/ruby/ruby.wasm);
`clayrb-web` draws on a `<canvas>`. clayrb-core's C extension (and clay) is
compiled to WebAssembly and linked statically into the Ruby binary.

```sh
bundle exec rake web:build   # ruby.wasm + page + demos into web/dist
bundle exec rake web:serve   # http://localhost:8000/?demo=todo (or ?demo=dashboard)
```

The first `web:build` downloads the WASI SDK and Ruby's sources and compiles
Ruby twice (a host Ruby to drive the build, then the WebAssembly one), which
takes a while; later builds reuse `web/build/` and only relink and repack.
Rebuild after changing anything under `gems/` (gems are packed into
ruby.wasm). Demo files under `web/demos/` and `examples/` only need
`rake web:assets`.

## Layout

| path | what |
|---|---|
| `gems/clayrb-web` | `Clayrb::Web`: renderer, frame encoder, key mapping, `Window` (browser glue, needs the `js` gem) |
| `gems/clayrb-web/js/clayrb-web.js` | `ClayrbCanvas` (draws frames, measures text) and `boot()` (starts ruby.wasm) |
| `gems/clayrb-reactive/lib/clayrb/reactive/web.rb` | `Clayrb::Reactive::Web`: event-driven host for reactive apps |
| `web/Gemfile` | the gems packed into ruby.wasm |
| `web/build.rb` | `rbwasm build`, plus a workaround (below) |
| `web/demos/` | entry points for the demo page |
| `web/tools/run.mjs` | runs a Ruby file in ruby.wasm under Node (smoke tests, benchmarks) |

## Writing an app

The page calls `boot()`, which mounts your Ruby files at `/app` and requires
the first one:

```html
<canvas id="app" style="width: 100vw; height: 100vh"></canvas>
<script type="module">
  import { boot } from "./clayrb-web.js";
  await boot({ wasm: "./ruby.wasm", base: "./app/", files: ["main.rb", "lib/widgets.rb"] });
</script>
```

A reactive app (draws only when something changed):

```ruby
require "clayrb/reactive/web"

class Counter < Clayrb::Reactive::Component
  def setup = @count = signal(0)

  def render(c)
    c.box(id(:button), padding: 8, bg: "#313244", on_click: -> { @count.value += 1 }) do
      c.text "Clicked #{@count.value} times", color: "#cdd6f4", size: 18
    end
  end
end

Clayrb::Reactive::Web.run("#app", root: Counter, background: "#1e1e2e")
```

Or a plain `Clayrb::UI`, laid out every animation frame:

```ruby
require "clayrb"
require "clayrb/web"

window = Clayrb::Web.window("#app", background: "#1e1e2e")
ui = Clayrb::UI.new(width: window.width, height: window.height, measure_text: window.renderer)
window.animate(ui) { |c| c.box(:root, width: :grow, height: :grow, padding: 16) { c.text "hello" } }
```

Neither call blocks: the browser owns the event loop, and Ruby runs in event
handlers and animation frames.

- **Units** are CSS pixels; the canvas is drawn at `devicePixelRatio`, so
  text stays sharp on HiDPI screens. Size the canvas with CSS; the layout
  follows (a `ResizeObserver` feeds new sizes in).
- **Fonts** are CSS font-family lists, indexed by clay's `font_id`:
  `fonts: ["Inter, sans-serif", "ui-monospace, monospace"]`. Text is measured
  with the canvas's `measureText`. If you use a web font, wait for it
  (`document.fonts.ready`) before booting, or measurements made with the
  fallback font stick.
- **Images**: `window.renderer.load_image("cat.png")` (a URL, or any
  `JS::Object` `drawImage` accepts) returns an image for `image:`. It draws
  once decoded; the reactive host redraws when it loads.
- **Wheel**: by default the wheel over the canvas always goes to the
  layout. For a canvas inside a scrolling page, `capture_wheel: :focused`
  only takes it while the canvas has focus.
- **Tearing down**: `host.stop` stops a reactive app and `window.close`
  removes the window's listeners and hidden input from the page, so another
  app can be mounted on a new canvas (the docs playground does this).
- **Keys** arrive as the same symbols as in the terminal and raylib hosts
  (`:enter`, `:up`, Ctrl/Alt + letter as `:a` with mods); typed characters as
  text. The canvas takes focus when clicked.

## How a frame gets drawn

clay measures text while it lays out, synchronously, so `measure_text` calls
straight into JavaScript (`ClayrbCanvas#measure`, cached per word in Ruby).
Drawing is batched instead: `Clayrb::Web::Encoder` packs the frame's
commands into Float32s (plus a JSON array of strings) and hands the whole
frame to `ClayrbCanvas#draw` in one call. Packing floats is much faster
than `JSON.generate`, which is noticeably slow on them in ruby.wasm.

## The OpenSSL workaround

`rbwasm build` first compiles a host Ruby from the same sources to drive the
cross build. Its `openssl` extension doesn't build against OpenSSL 4 (e.g.
Fedora 45), so `web/build.rb` builds that host Ruby without it; nothing in the
build needs it. The WebAssembly Ruby is unaffected.

## Limitations

- No threads in ruby.wasm (`Thread.new` raises), so nothing that relies on
  one: `App#post` from another thread has no other thread to come from.
- No real filesystem: `/app` holds the files you mounted, read-only.
- Image tint (`image:` with `bg:`) isn't applied.
- ruby.wasm is 27 MB (7.9 MB gzipped) with the `full` stdlib profile; `rake web:wasm` strips
  debug info unless `DEBUG=1`. Trimming the stdlib is a TODO.

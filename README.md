# clayrb

Ruby bindings for [clay](https://github.com/nicbarker/clay), the single-header
C UI layout library, split into small gems:

| gem | module | what it is | depends on |
|---|---|---|---|
| [`clayrb-core`](https://rubygems.org/gems/clayrb-core) | `Clayrb::Core` | C extension; bindings **generated** from `clay.h` | - |
| [`clayrb`](https://rubygems.org/gems/clayrb) | `Clayrb::UI` | block DSL, styles, components | core |
| [`clayrb-terminal`](https://rubygems.org/gems/clayrb-terminal) | `Clayrb::Terminal` | ANSI / plain-text renderer | core |
| [`clayrb-raylib`](https://rubygems.org/gems/clayrb-raylib) | `Clayrb::Raylib` | raylib window renderer | core, raylib-bindings |
| [`clayrb-signals`](https://rubygems.org/gems/clayrb-signals) | `Clayrb::Signals` | signals, computeds, effects (Vue/Solid style), no clay | - |
| [`clayrb-reactive`](https://rubygems.org/gems/clayrb-reactive) | `Clayrb::Reactive` | stateful components, event handlers, on-demand frames; terminal, raylib and web hosts | clayrb, signals |
| [`clayrb-web`](https://rubygems.org/gems/clayrb-web) | `Clayrb::Web` | browser `<canvas>` renderer for Ruby in ruby.wasm (see [`web/`](web/README.md)) | core, js (in the browser) |

## Installation

The gems are on [rubygems.org](https://rubygems.org/gems/clayrb). Add the DSL
and the renderer you want; clayrb-core builds its C extension on install, so
you need a C compiler:

```ruby
# Gemfile
gem "clayrb"
gem "clayrb-terminal"   # and/or clayrb-raylib, clayrb-web
gem "clayrb-reactive"   # optional: components, events, on-demand frames
```

`clayrb-signals` doesn't depend on clay at all and can be used on its own.
Each gem's source is in `gems/<name>`.

Renderers never depend on the DSL. The contract between layers is clayrb-core's
render-command format plus a `measure_text(text, config) -> [w, h]` callable.

```ruby
require "clayrb"
require "clayrb/terminal"

renderer = Clayrb::Terminal::Renderer.new(width: 60, height: 10)
ui = Clayrb::UI.new(width: 60, height: 10, measure_text: renderer)

commands = ui.layout do |c|
  c.box(:root, width: :grow, height: :grow, padding: 1, gap: 1, border: { color: :blue }) do
    c.box(:nav, width: 14, height: :grow, bg: "#313244") { c.text "Inbox" }
    c.box(:main, width: :grow) { c.text "Hello, clay!", color: :white }
  end
end
puts renderer.to_ansi(commands)
```

See [`examples/walkthrough.rb`](examples/walkthrough.rb) for a tour of every
layer, from `Clayrb::Core::Raw` (1:1 with C) up to components.

**Documentation:** [pyrareae.github.io/clay.rb](https://pyrareae.github.io/clay.rb/)
has a guide and a step-by-step tutorial whose examples run in the browser
(ruby.wasm), plus the API docs. Its source is in [`docs/`](docs/build.rb):

```sh
bundle exec rake web:wasm docs docs:serve   # http://localhost:8000
```

### Themes

clay has no theming: every element carries concrete colors and sizes. A
`Clayrb::Theme` adds named tokens that styles and options refer to:

```ruby
DARK = Clayrb::Theme.new(
  colors: { surface: "#313244", text: "#cdd6f4", accent: :blue }, # :blue aliases a palette color
  sizes: { sm: 1, md: 2 },
  fonts: { mono: 1 },
  styles: { card: Clayrb::Style.new(bg: :surface, padding: :md, text: { color: :text }),
            code: Clayrb::Style.text(font: :mono, color: :accent) }
)
LIGHT = DARK.merge(colors: { surface: "#eff1f5", text: "#4c4f69" })

ui = Clayrb::UI.new(width: 60, height: 10, measure_text: renderer, theme: DARK)
ui.layout do |c|
  c.box(:card, :card, gap: :sm) do       # the theme's :card style, a size token
    c.text "inherits the card's text color"
    c.text "puts 1", :code
  end
  c.with_theme(LIGHT) { c.box(:inset, :card) }
end
ui.theme = LIGHT # from the next frame on
```

- Tokens work in colors (`bg:`, border and text `color:`), sizes (`padding:`,
  `gap:`, `radius:`, fixed `width:`/`height:`, border widths, text
  `size:`/`spacing:`/`line_height:`) and text `font:`.
- Every theme inherits `Theme::DEFAULT`, whose colors are the built-in names
  (`:red`, `:white`, ...), so code without a theme is unchanged, and a theme can
  redefine them.
- A `Style` compiles once per theme it is used with (once in total if it has
  no tokens), so switching themes doesn't make frames slower.
- `text:` on a box or Style sets the default text style for everything inside,
  layered option by option on the one inherited from outer boxes.

`examples/file_browser/theme.rb` puts a palette, named styles and per-renderer
sizes (pixels for raylib, cells for the terminal) in one theme.

## Development

To work on clayrb itself, from a checkout:

```sh
bundle install
bundle exec rake compile   # builds the clayrb-core extension
bundle exec ruby examples/walkthrough.rb
bundle exec ruby examples/terminal_demo.rb --live   # j/k, q
bundle exec ruby examples/raylib_demo.rb           # needs a display
bundle exec ruby examples/file_browser.rb /usr/bin # file browser + preview (--terminal for TUI)
bundle exec ruby examples/reactive_todo.rb         # clayrb-reactive todo list (--terminal for TUI)
bundle exec ruby examples/reactive_file_browser.rb # the file browser on clayrb-reactive (--terminal for TUI)
bundle exec rake web:build web:serve               # in the browser via ruby.wasm (slow first build; see web/README.md)
```

### Platform support

clayrb is developed and tested on Linux. **macOS and Windows are untested:
we're looking for testers.** If you try it on either, please open an issue
saying what worked and what didn't, even if everything did.

On Windows, the terminal host for clayrb-reactive (`--terminal` in the
examples) is known not to work yet: it relies on `SIGWINCH` and `IO.select`
on the console. The raylib window and plain ANSI output should work.

### HiDPI and Wayland

`Clayrb::Raylib.run` turns on HiDPI by default: layouts are built in logical
units, raylib renders into a framebuffer at the display scale, and fonts are
rasterized at `font_load_size × scale` (and reloaded if the scale changes).

The raylib bundled with `raylib-bindings` is X11-only on Linux, so on Wayland it
runs through XWayland. That works at any single scale, but XWayland has one
global scale, so a window on a monitor with a different scale is sized wrongly.
For native Wayland (correct fractional scaling per monitor), build raylib with
GLFW's Wayland backend (`cmake -DPLATFORM=Desktop -DGLFW_BUILD_WAYLAND=ON
-DBUILD_SHARED_LIBS=ON`) and point clayrb at it:

```sh
CLAYRB_RAYLIB_LIB=/path/to/libraylib.so bundle exec ruby examples/raylib_demo.rb
# or Clayrb::Raylib.run(lib: "/path/to/libraylib.so") / Clayrb::Raylib.load!(lib: ...)
```

### Images

`Clayrb::Raylib.load_texture(path)` loads an image for `image:` elements
and raises `Clayrb::Raylib::ImageLoadError` with an explanation when it can't.
The raylib bundled with `raylib-bindings` is built without JPEG, TGA and PSD
support. PNG, BMP, GIF (first frame) and QOI work. For JPEG, use a raylib
build with `SUPPORT_FILEFORMAT_JPG` via `CLAYRB_RAYLIB_LIB`.

A `.devcontainer` is provided for headless work (everything except opening a
raylib window).

## How the core bindings are generated

`gems/clayrb-core/tools/generate.rb` runs `cc -E` over the vendored
`ext/clayrb_core/vendor/clay.h` (pinned release, currently v0.14), parses the
declarations, and writes:

- `ext/clayrb_core/generated_bindings.{c,h}`: Hash/Array <-> struct and
  Symbol <-> enum converters for every clay type, plus a `Raw.*` wrapper for
  every function that can be bound mechanically
- `data/clay_api.json`: the parsed API, for review and diffing

Anything the header can't express (callbacks, memory ownership, union
discriminators, functions needing per-frame bookkeeping) lives in
`tools/overrides.rb` and the hand-written `ext/clayrb_core/clayrb_core.c`.

Upgrading clay: drop in a new `clay.h`, run `rake generate`, and read the
report it prints of anything it couldn't bind. Generated files are checked in,
so installing the gem needs only a C compiler. A test fails if they're stale.

Safety rules the core enforces (instead of segfaulting):

- Ruby exceptions never unwind through clay. Callbacks run under `rb_protect`
  and their exceptions are re-raised when control is back in Ruby.
- Strings handed to clay are copied into a per-frame arena.
- Ruby objects passed as `user_data`/`image_data`/`custom_data` are kept alive
  by a per-frame registry.
- Render commands raise `StaleRenderCommandsError` after the next
  `begin_layout` instead of reading freed memory.
- Unbalanced open/close, unconfigured elements and calls outside a layout raise
  `LayoutStateError`. clay's own errors become `LayoutError`, or are collected
  in `context.errors` if `raise_errors = false`.

## Performance

`bundle exec rake bench` prints per-phase frame timings for a 1,000-row list
(3,002 elements). Numbers below are interpreted Ruby 3.4, no YJIT:

| phase | ms/frame |
|---|---|
| `Raw` API with literal hashes (core + clay) | 1.9 |
| DSL, inline options | 7.0 |
| DSL with `Clayrb::Style`s | 3.1 |
| terminal render, 120×40 | 2.5 |

Tips:

- **Use `Clayrb::Style` for anything declared per frame.** A style is
  translated and converted to a C struct once (`Style#to_core`); using it is a
  memcpy, and per-use overrides are applied field by field in C. Styles
  with theme tokens are compiled once per theme.
- At the core level, `Clayrb::Core::Structs::<Name>.new(hash)` precompiles any
  clay struct. The objects own their strings and referenced Ruby objects, and
  are accepted anywhere a Hash is (`Raw.configure_open_element(decl)`,
  `Raw.configure_open_element_with(decl, overrides)`,
  `Raw.open_text_element(text, config, overrides)`).
- Element ids are hashed once and cached per UI.
- The vendored clay.h carries small patches (see
  `gems/clayrb-core/ext/clayrb_core/vendor/patches/`), currently lifting
  v0.14's limit of 10 clip/scroll elements per frame.
- clay v0.14 doesn't cull off-screen *background rectangles* (text and
  borders are culled), so long lists of backgrounds still emit commands.
  Upstream `main` has reworked this code.

## Tests

```sh
bundle exec rake test                 # everything
bundle exec rake test:clayrb-terminal # one gem
bundle exec rake test:integration
UPDATE_SNAPSHOTS=1 bundle exec rake test:integration
CLAYRB_GUI_TESTS=1 bundle exec rake test   # also opens a real raylib window
```

Each gem tests itself using **only its own dependencies**:

- **core**: the generator (on C snippets, plus "checked-in output is fresh"),
  conversions, guards and layout math, using an inline monospace
  `measure_text` lambda. No renderer.
- **clayrb (DSL)**: option translation as pure functions, then builder
  behavior asserted on render commands with the same fake measurer.
- **terminal**: hand-built render-command hashes, so it's independent of
  clay's layout engine, plus one test of the measure contract against real clay.
- **raylib**: a recording backend stands in for `::Raylib`, so draw calls are
  asserted without a GPU. The real-window test is opt-in.

Anything that needs **several gems together** lives in `test/integration` at
the repo root: DSL + terminal snapshot tests (`snapshots/*.txt`), examples
still running, and one layout driving both renderers. It sits at the root
because no published gem depends on both the DSL and a renderer, so no gem
needs a sibling as a test-only dependency.

## Releasing

All gems share a version. Bump every `version.rb`, commit, then:

```sh
bundle exec rake gems:publish
git push origin main vX.Y.Z
```

`gems:publish` runs the tests, builds the gems into `pkg/`, pushes each one
not yet on rubygems.org in dependency order (asking for an OTP code per gem;
set `GEM_HOST_OTP_CODE` to give one up front) and tags the release. If a push
fails partway, rerun it: versions already published are skipped.

## License

zlib, matching clay. See [LICENSE](LICENSE); each gem ships its own copy.
The vendored `clay.h` keeps its own zlib notice (copyright Nic Barker).

# frozen_string_literal: true

# clayrb API walkthrough
# ======================
#
# clayrb is split into gems that stack on top of each other:
#
#   clayrb-core      Clayrb::Core     generated C bindings to clay.h
#   clayrb           Clayrb::UI       idiomatic block DSL, styles, components
#   clayrb-terminal  Clayrb::Terminal renderer: ANSI / plain text
#   clayrb-raylib    Clayrb::Raylib   renderer: raylib window
#
# Renderers depend only on clayrb-core: they consume render commands and
# provide text measurement. The DSL doesn't know about any renderer.
#
# Run it from the repo root:  bundle exec ruby examples/walkthrough.rb

require "clayrb"
require "clayrb/terminal"

def section(title)
  puts "\n\e[1m== #{title} #{'=' * (60 - title.length)}\e[0m\n\n"
end

# A renderer is also a text measurer, so make one first.
renderer = Clayrb::Terminal::Renderer.new(width: 60, height: 9)

# ---------------------------------------------------------------------------
section "Layer 0: Clayrb::Core::Raw - 1:1 with clay.h"
# ---------------------------------------------------------------------------
#
# Every clay function is a module function on Raw, named in snake_case
# (Clay_SetPointerState -> Raw.set_pointer_state, Clay__OpenElement ->
# Raw.open_element). Most are generated from clay.h by
# gems/clayrb-core/tools/generate.rb.
#
# Structs are Hashes with snake_case keys; all-number structs (colors,
# padding, vectors) also take Arrays or a single Numeric. Enums are Symbols.
# Typos are caught: unknown keys and enum values raise ArgumentError.

ctx = Clayrb::Core::Context.new(width: 60, height: 9, measure_text: renderer.method(:measure_text))
Raw = Clayrb::Core::Raw

Raw.begin_layout
Raw.open_element
Raw.configure_open_element(
  id: Raw.hash_string("root", 0, 0), # == CLAY_ID("root")
  layout: {
    sizing: { width: { type: :grow }, height: { type: :grow } },
    padding: 1,                          # all four sides
    child_gap: 1,
    layout_direction: :top_to_bottom
  },
  background_color: [30, 30, 46, 255],
  border: { color: [137, 180, 250, 255], width: { left: 1, right: 1, top: 1, bottom: 1 } }
)
Raw.open_text_element("Hello from Raw", text_color: [205, 214, 244, 255])
Raw.close_element
commands = Raw.end_layout

# RenderCommands is a lazy, Enumerable view over clay's output array. Each
# command is converted to a Hash when you ask for it.
p commands.first
# => {bounding_box: {x: 0.0, ...}, render_data: {rectangle: {...}}, command_type: :rectangle, ...}

# Commands point at clay's memory, so they are only valid until the next
# begin_layout on the same context. Using them after that raises
# Clayrb::Core::StaleRenderCommandsError instead of reading garbage.
puts renderer.to_ansi(commands)

# Context#layout wraps begin/end (and cleans up if your block raises):
commands = ctx.layout do |raw|
  raw.open_element
  raw.configure_open_element(layout: { padding: [2, 2, 1, 1] })
  raw.open_text_element("Context#layout does begin/end for you")
  raw.close_element
end
puts renderer.to_plain(commands)

# Other things Core gives you:
#   Clayrb::Core::LayoutDirection::TOP_TO_BOTTOM  # enum constants (=> 1)
#   Clayrb::Core::RenderCommandType::VALUES       # {none: 0, rectangle: 1, ...}
#   Clayrb::Core::CLAY_VERSION                    # vendored clay.h version
#   ctx.errors / Clayrb::Core::LayoutError        # clay's error handler, surfaced
#   Raw.on_hover { |id, pointer| }                # callbacks run under rb_protect
#   user_data: / image: { image_data: obj }       # any Ruby object rides through
#                                                 #   clay's void* to the renderer

# ---------------------------------------------------------------------------
section "Layer 1: Clayrb::UI - the block DSL"
# ---------------------------------------------------------------------------
#
# The same thing with friendly options. Sizes take :grow, :fit, a number
# (fixed), "50%", or the helpers grow(min:, max:) / fit / fixed / percent.

ui = Clayrb::UI.new(width: 60, height: 9, measure_text: renderer)

commands = ui.layout do |c|
  c.box(:root, width: :grow, height: :grow, padding: 1, gap: 2, direction: :row,
               bg: "#1e1e2e", border: { color: "#89b4fa" }) do
    c.box(:sidebar, width: 14, height: :grow, padding: [0, 1], direction: :column, bg: "#313244") do
      %w[Inbox Starred Sent].each_with_index do |label, i|
        c.box([:nav, i], width: :grow) { c.text label, color: :white } # [name, i] == CLAY_IDI
      end
    end
    c.box(:main, width: c.grow(min: 20), height: :grow, direction: :column, gap: 1) do
      c.text "Welcome back!", color: "#f9e2af"
      c.text "Layouts are plain Ruby: loops, conditionals and methods just work.", color: "#cdd6f4"
    end
  end
end
puts renderer.to_ansi(commands)

# Blocks that take no argument are instance_exec'd on the builder - terser,
# but `self` changes, so your own methods and ivars aren't reachable inside:
commands = ui.layout do
  box(:root, width: :grow, height: :grow, align: :center) { text "instance_exec style" }
end
puts renderer.to_plain(commands)

# After a frame you can ask where things ended up (handy for hit testing):
p ui.bounds(:root) # => {x: 0.0, y: 0.0, width: 60.0, height: 9.0}

# ---------------------------------------------------------------------------
section "Layer 2: Styles - reusable, pre-normalized options"
# ---------------------------------------------------------------------------
#
# A Style translates DSL options to a core declaration once, when it's
# defined. Using it each frame is a hash merge. Styles compose with + and
# take per-use overrides.

PANEL = Clayrb::Style.new(padding: 1, bg: "#313244", direction: :column, gap: 1)
ACCENT = PANEL + { border: { color: "#f38ba8" } }
TITLE = Clayrb::Style.text(color: "#f9e2af")

commands = ui.layout do |c|
  c.box(:root, width: :grow, height: :grow, direction: :row, gap: 1, bg: "#1e1e2e") do
    c.box(:a, PANEL, width: :grow, height: :grow) { c.text "Panel", TITLE }
    c.box(:b, ACCENT, width: :grow, height: :grow) { c.text "Accent", TITLE, color: :white }
  end
end
puts renderer.to_ansi(commands)

# ---------------------------------------------------------------------------
section "Layer 3: Components"
# ---------------------------------------------------------------------------
#
# Anything with #render(builder) is a component; Clayrb::Component is an
# optional base class. A block passed to c.render becomes the children.

class Card < Clayrb::Component
  STYLE = Clayrb::Style.new(padding: 1, gap: 1, direction: :column, bg: "#45475a", width: :grow, height: :grow)

  def initialize(title:) = @title = title

  def render(c, &children)
    c.box(STYLE) do
      c.text @title, color: "#a6e3a1"
      children&.call(c)
    end
  end
end

commands = ui.layout do |c|
  c.box(:root, width: :grow, height: :grow, gap: 1, padding: 1, bg: "#1e1e2e") do
    c.render Card, title: "CPU" do
      c.text "42%"
    end
    c.render Card.new(title: "Memory") # instances work too
  end
end
puts renderer.to_ansi(commands)

# ---------------------------------------------------------------------------
section "Interaction (per frame)"
# ---------------------------------------------------------------------------
#
# Feed input before each layout; read hover state while declaring.
#
#   ui.pointer(mouse_x, mouse_y, down: pressed)  # also fires on_hover callbacks
#   ui.scroll(dx, dy, dt: frame_time)            # momentum scrolling via clay
#   commands = ui.layout do |c|
#     c.box(:button, padding: 1) do
#       c.on_hover { |id, pointer| clicked! if pointer[:state] == :pressed_this_frame }
#       c.text "Click me", color: c.hovered? ? :yellow : :white
#     end
#     c.box(:list, height: 10, scroll: :vertical) { ... }  # scroll container
#   end

# clay hit-tests the pointer against the *previous* frame's layout, so a
# real app feeds input every frame. Simulate two frames with the mouse
# resting over box "one":
buttons = lambda do |c|
  c.box(:root, width: :grow, height: :grow, direction: :row, padding: 1, gap: 1) do
    %w[one two].each do |name|
      c.box(name, width: 10, height: 3, padding: 1, border: { color: :gray }) do
        c.text(c.hovered? ? "#{name}*" : name)
      end
    end
  end
end
2.times do
  ui.pointer(3, 2)
  commands = ui.layout(&buttons)
end
puts renderer.to_plain(commands)

# ---------------------------------------------------------------------------
section "Renderers"
# ---------------------------------------------------------------------------
#
# A renderer is any object with:
#   measure_text(text, config) -> [width, height]   (pass it as measure_text:)
#   render(commands)                                (draw a frame)
#
#   Clayrb::Terminal::Renderer.new(width:, height:) # cells; #to_plain / #to_ansi
#   Clayrb::Raylib::Renderer.new(fonts: [...])      # pixels; see raylib_demo.rb
#
# Because the DSL and renderers only meet at Clayrb::Core's render-command
# format, a layout written once renders on either.
puts "See examples/terminal_demo.rb and examples/raylib_demo.rb"

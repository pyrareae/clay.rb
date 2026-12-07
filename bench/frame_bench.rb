# frozen_string_literal: true

# Per-phase frame timings for a list-heavy layout.
#
#   bundle exec ruby bench/frame_bench.rb [rows=1000] [--yjit]
#
# Phases:
#   raw        Raw API with literal hashes (core conversion + clay)
#   dsl        Clayrb::UI layout of the same tree (DSL translation + core + clay)
#   dsl_style  same, rows using a precomputed Style
#   iterate    converting every render command to a Hash (what renderers do)
#   terminal   Clayrb::Terminal::Renderer#to_ansi over the commands

require "clayrb"
require "clayrb/terminal"

ROWS = (ARGV.find { |a| a =~ /\A\d+\z/ } || 1000).to_i
W = 120
H = 40
renderer = Clayrb::Terminal::Renderer.new(width: W, height: H)
measure = renderer.method(:measure_text)

def bench(label, iterations: 30)
  yield # warm up (also fills clay's text measurement cache)
  t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  iterations.times { yield }
  ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - t0) * 1000 / iterations
  printf("%-10s %8.3f ms/frame\n", label, ms)
  ms
end

ctx = Clayrb::Core::Context.new(width: W, height: H, measure_text: measure)
raw = Clayrb::Core::Raw
row_layout = { sizing: { width: { type: :grow }, height: { type: :fit } }, padding: { left: 1, right: 1 },
               child_gap: 2, layout_direction: :left_to_right }.freeze
label_cfg = { text_color: [205, 214, 244, 255] }.freeze
names = Array.new(ROWS) { |i| "file_#{i}.txt" }
sizes = Array.new(ROWS) { |i| "#{i * 37 % 9999} KB" }

puts "rows=#{ROWS} (#{ROWS * 3 + 2} elements), ruby #{RUBY_VERSION}#{' +YJIT' if defined?(RubyVM::YJIT) && RubyVM::YJIT.enabled?}"

bench("raw") do
  ctx.layout do
    raw.open_element
    raw.configure_open_element(layout: { sizing: { width: { type: :grow }, height: { type: :grow } },
                                         layout_direction: :top_to_bottom },
                               clip: { vertical: true })
    ROWS.times do |i|
      raw.open_element
      raw.configure_open_element(layout: row_layout, background_color: i.even? ? [49, 50, 68, 255] : [30, 30, 46, 255])
      raw.open_text_element(names[i], label_cfg)
      raw.open_text_element(sizes[i], label_cfg)
      raw.close_element
    end
    raw.close_element
  end
end

ui = Clayrb::UI.new(width: W, height: H, measure_text: renderer)
dsl_frame = proc do |c|
  c.box(:list, width: :grow, height: :grow, direction: :column, clip: :vertical) do
    ROWS.times do |i|
      c.box([:row, i], width: :grow, padding: [0, 1], gap: 2, direction: :row, bg: i.even? ? "#313244" : "#1e1e2e") do
        c.text names[i], color: "#cdd6f4"
        c.text sizes[i], color: "#cdd6f4"
      end
    end
  end
end
bench("dsl") { ui.layout(&dsl_frame) }

EVEN = Clayrb::Style.new(width: :grow, padding: [0, 1], gap: 2, direction: :row, bg: "#313244")
ODD = Clayrb::Style.new(width: :grow, padding: [0, 1], gap: 2, direction: :row, bg: "#1e1e2e")
LABEL = Clayrb::Style.text(color: "#cdd6f4")
style_frame = proc do |c|
  c.box(:list, width: :grow, height: :grow, direction: :column, clip: :vertical) do
    ROWS.times do |i|
      c.box([:row, i], i.even? ? EVEN : ODD) do
        c.text names[i], LABEL
        c.text sizes[i], LABEL
      end
    end
  end
end
bench("dsl_style") { ui.layout(&style_frame) }

commands = ui.layout(&style_frame)
puts "  (#{commands.size} render commands; culling drops off-screen rows)"
bench("iterate") { commands.each { |c| c } }
bench("terminal") { renderer.to_ansi(commands) }

ctx.make_current
Clayrb::Core::Raw.set_culling_enabled(false)
ui.context.make_current
Clayrb::Core::Raw.set_culling_enabled(false)
all = ui.layout(&style_frame)
puts "  culling off: #{all.size} render commands"
bench("iter_all") { all.each { |c| c } }

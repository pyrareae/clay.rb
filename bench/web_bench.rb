# frozen_string_literal: true

# Frame timings for the browser path, runnable natively and inside ruby.wasm
# so the two can be compared:
#
#   bundle exec ruby bench/web_bench.rb [rows=200]
#   node web/tools/run.mjs web/dist/ruby.wasm bench/web_bench.rb [rows=200]
#
# Phases (pixel units, a 1280x800 window, the list scrolls so culling
# keeps only visible rows):
#   dsl        Clayrb::UI layout of a list (DSL + core + clay)
#   dashboard  the shared dashboard example
#   encode     Clayrb::Web::Encoder.encode_frame over the list's commands
#                (what Renderer#render does before its one call into JS)
#   measure    a frame whose 1000 words are all new to clay's cache (each one
#                calls measure_text; in the browser that's a JS call)

require "clayrb"
require "clayrb/web"
require_relative "../examples/shared/dashboard"

ROWS = (ARGV.find { |a| a =~ /\A\d+\z/ } || 200).to_i
W = 1280
H = 800
MEASURE = ->(text, config) { [text.size * config[:font_size] * 0.55, config[:font_size] * 1.25] }

def bench(label, iterations: 50)
  yield # warm up (also fills clay's text measurement cache)
  t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  iterations.times { yield }
  ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - t0) * 1000 / iterations
  printf("%-10s %8.3f ms/frame\n", label, ms)
  ms
end

wasm = RUBY_PLATFORM.include?("wasm")
puts "rows=#{ROWS}, ruby #{RUBY_VERSION} #{RUBY_PLATFORM}#{' +YJIT' if defined?(RubyVM::YJIT) && RubyVM::YJIT.enabled?}"

ui = Clayrb::UI.new(width: W, height: H, measure_text: MEASURE)
names = Array.new(ROWS) { |i| "file_#{i}.txt" }
sizes = Array.new(ROWS) { |i| "#{i * 37 % 9999} KB" }
list = proc do |c|
  c.box(:list, width: :grow, height: :grow, direction: :column, clip: :vertical) do
    ROWS.times do |i|
      c.box([:row, i], width: :grow, padding: [2, 8], gap: 16, direction: :row,
                       bg: i.even? ? "#313244" : "#1e1e2e", radius: 4) do
        c.text names[i], color: "#cdd6f4", size: 16
        c.text sizes[i], color: "#cdd6f4", size: 16
      end
    end
  end
end
bench("dsl") { ui.layout(&list) }

commands = ui.layout(&list)
puts "  (#{commands.size} render commands)"
frame = Clayrb::Web::Encoder.encode_frame(commands)
puts "  (#{frame.sum(&:bytesize)} bytes per encoded frame)"
bench("encode") { Clayrb::Web::Encoder.encode_frame(commands) }

dash = Clayrb::UI.new(width: W, height: H, measure_text: MEASURE)
bench("dashboard") do
  dash.layout { |c| c.render Dashboard, unit: 8, text_size: 16, stats: DEMO_STATS, log: DEMO_LOG }
end

words = Array.new(1000) { |i| "w#{i}" }.join(" ")
fresh = Clayrb::UI.new(width: W, height: H, measure_text: MEASURE)
n = 0
bench("measure", iterations: 10) do
  fresh.reset_measure_cache
  n += 1
  fresh.layout { |c| c.box(:p, width: :grow) { c.text words, size: 16 + (n % 2) } }
end
puts "(wasm)" if wasm

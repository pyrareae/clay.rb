# frozen_string_literal: true

# The shared dashboard (examples/shared/dashboard.rb), laid out and drawn
# every animation frame. Hover and click the sidebar, scroll the log.
require "clayrb"
require "clayrb/web"
require_relative "../examples/shared/dashboard"

window = Clayrb::Web.window("#app", background: Dashboard::BG)
ui = Clayrb::UI.new(width: window.width, height: window.height, measure_text: window.renderer)
selected = 0
# Several events can arrive between frames, so remember where presses
# happened rather than asking where the pointer is when the frame runs.
presses = []
down = false
window.on(:pointer) do |x, y, now_down|
  presses << [x, y] if now_down && !down
  down = now_down
end

inside = ->(b, x, y) { b && x >= b[:x] && x < b[:x] + b[:width] && y >= b[:y] && y < b[:y] + b[:height] }

window.animate(ui) do |c|
  presses.each do |x, y|
    Dashboard::NAV.each_index { |i| selected = i if inside.(ui.bounds([:nav, i]), x, y) }
  end
  presses.clear
  c.render Dashboard, unit: 8, text_size: 16, selected: selected, stats: DEMO_STATS, log: DEMO_LOG
end

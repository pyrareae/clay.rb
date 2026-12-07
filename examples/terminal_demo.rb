# frozen_string_literal: true

# Renders the shared dashboard in your terminal.
#
#   bundle exec ruby examples/terminal_demo.rb          # one frame, full colour
#   bundle exec ruby examples/terminal_demo.rb --plain  # no ANSI codes
#   bundle exec ruby examples/terminal_demo.rb --live   # j/k to change page, q to quit

require "clayrb"
require "clayrb/terminal"
require_relative "shared/dashboard"

cols, rows = Clayrb::Terminal.size
rows -= 1 # leave room for the shell prompt
renderer = Clayrb::Terminal::Renderer.new(width: cols, height: rows)
ui = Clayrb::UI.new(width: cols, height: rows, measure_text: renderer)

frame = lambda do |selected|
  ui.layout do |c|
    c.render Dashboard, unit: 1, text_size: 1, selected: selected, stats: DEMO_STATS, log: DEMO_LOG
  end
end

if ARGV.include?("--live")
  require "io/console"
  selected = 0
  Clayrb::Terminal.fullscreen do
    $stdin.raw do
      loop do
        renderer.render(frame.call(selected))
        case $stdin.getc
        when "q", "\u0003" then break
        when "j" then selected = (selected + 1) % Dashboard::NAV.size
        when "k" then selected = (selected - 1) % Dashboard::NAV.size
        end
      end
    end
  end
else
  commands = frame.call(0)
  puts ARGV.include?("--plain") ? renderer.to_plain(commands) : renderer.to_ansi(commands)
end

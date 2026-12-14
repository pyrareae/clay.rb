# frozen_string_literal: true

# A todo list built with clayrb-reactive (signals, components, events).
# Frames are only drawn when something changed: watch the CPU idle.
#
#   bundle exec ruby examples/reactive_todo.rb              # raylib window
#   bundle exec ruby examples/reactive_todo.rb --terminal   # full-screen TUI (mouse works too)
#   bundle exec ruby examples/reactive_todo.rb --once       # print one frame as plain text
#
# Type and press Enter to add; click a row to toggle it; hover for delete;
# Tab moves focus; Ctrl+C (terminal) or closing the window quits.

require_relative "reactive_todo/app"

store = ReactiveTodo::Store.new(["Try clayrb-reactive", "Click me to toggle", "Hover me to delete"])

if ARGV.include?("--once")
  require "clayrb/terminal"
  cols, rows = Clayrb::Terminal.size
  renderer = Clayrb::Terminal::Renderer.new(width: cols, height: rows - 1)
  app = Clayrb::Reactive::App.new(width: cols, height: rows - 1, measure_text: renderer, root: ReactiveTodo::App,
                                  props: { theme: ReactiveTodo::TERMINAL, store: store,
                                           clock: -> { Time.at(0).utc } })
  app.frame
  puts renderer.to_plain(app.frame)
  app.dispose
elsif ARGV.include?("--terminal")
  require "clayrb/reactive/terminal"
  Clayrb::Reactive::Terminal.run(root: ReactiveTodo::App, props: { theme: ReactiveTodo::TERMINAL, store: store })
else
  require "clayrb/reactive/raylib"
  font = begin
    path = ENV["CLAYRB_FONT"] || `fc-match -f '%{file}' sans 2>/dev/null`.strip
    path.empty? || !File.exist?(path) ? nil : path
  rescue Errno::ENOENT
    nil
  end
  Clayrb::Reactive::Raylib.run(root: ReactiveTodo::App, props: { theme: ReactiveTodo::RAYLIB, store: store },
                               title: "clayrb-reactive todo", width: 640, height: 480, fonts: [font].compact)
end

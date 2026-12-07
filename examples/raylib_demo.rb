# frozen_string_literal: true

# Renders the shared dashboard in a raylib window. Hover the sidebar, scroll
# the log with the mouse wheel.
#
#   bundle exec ruby examples/raylib_demo.rb
#   CLAYRB_FONT=/path/to/font.ttf bundle exec ruby examples/raylib_demo.rb
#   bundle exec ruby examples/raylib_demo.rb --screenshot   # 30 frames, saves clayrb_raylib_demo.png
#   bundle exec ruby examples/raylib_demo.rb --no-hidpi     # 1 layout unit = 1 framebuffer pixel
#   CLAYRB_RAYLIB_LIB=/path/to/libraylib.so bundle exec ruby examples/raylib_demo.rb
#     ^ use your own raylib build, e.g. with GLFW's Wayland backend

require "clayrb"
require "clayrb/raylib"
require_relative "shared/dashboard"

def find_font
  return ENV["CLAYRB_FONT"] if ENV["CLAYRB_FONT"]

  path = `fc-match -f '%{file}' sans 2>/dev/null`.strip
  path.empty? || !File.exist?(path) ? nil : path
rescue Errno::ENOENT
  nil
end

screenshot = ARGV.include?("--screenshot")

Clayrb::Raylib.run(title: "clayrb + raylib", fonts: [find_font].compact,
                   hidpi: !ARGV.include?("--no-hidpi"),
                   frames: screenshot ? 30 : nil,
                   screenshot: screenshot ? "clayrb_raylib_demo.png" : nil) do |window|
  ui = Clayrb::UI.new(width: window.width, height: window.height, measure_text: window.renderer)
  selected = 0

  window.frame(ui) do |c|
    c.render Dashboard, unit: 8, text_size: 18, selected: selected, stats: DEMO_STATS, log: DEMO_LOG
    # Clicking a nav item: check hover state of each item from this frame.
    Dashboard::NAV.each_index do |i|
      selected = i if ui.pointer_over?([:nav, i]) && Raylib.IsMouseButtonPressed(Raylib::MOUSE_BUTTON_LEFT)
    end
  end
end

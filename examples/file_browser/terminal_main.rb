# frozen_string_literal: true

require "clayrb"
require "clayrb/terminal"
require "io/console"
require_relative "app"

module FileBrowser
  # Images in a terminal: the renderer draws String image_data as centered alt
  # text over a shaded box, sized with the real aspect ratio.
  class TerminalMedia
    def fetch(preview)
      w, h = preview.dimensions || [4, 3]
      { image: "#{preview.entry.display_name} #{w}x#{h}", width: w, height: h }
    end

    def close; end
  end

  module TerminalMain
    module_function

    def build(path, width:, height:)
      renderer = Clayrb::Terminal::Renderer.new(width: width, height: height)
      ui = Clayrb::UI.new(width: width, height: height, measure_text: renderer)
      app = App.new(path, ui: ui, metrics: Theme::TERMINAL, media: TerminalMedia.new, settle: 0)
      [app, renderer]
    end

    # One frame to stdout (two layouts so the viewport size is known).
    def once(path, plain: false, select: nil)
      cols, rows = Clayrb::Terminal.size
      app, renderer = build(path, width: cols, height: rows - 1)
      app.select_name(select) if select
      app.layout
      commands = app.layout
      puts plain ? renderer.to_plain(commands) : renderer.to_ansi(commands)
    end

    KEYS = {
      "\e[A" => :up, "\e[B" => :down, "\e[C" => :right, "\e[D" => :left,
      "\e[5~" => :page_up, "\e[6~" => :page_down, "\e[H" => :home, "\e[F" => :end,
      "\e[1~" => :home, "\e[4~" => :end, "\r" => :enter, "\n" => :enter,
      "\x7f" => :backspace, "\e[1;3A" => :parent, "\e[15~" => :reload
    }.freeze

    def live(path)
      cols, rows = Clayrb::Terminal.size
      app, renderer = build(path, width: cols, height: rows)
      ui = app.ui
      Clayrb::Terminal.fullscreen do
        $stdout.write("\e[?1000h\e[?1006h") # SGR mouse: clicks + wheel
        $stdin.raw do
          loop do
            cols, rows = Clayrb::Terminal.size
            if cols != ui.width || rows != ui.height
              ui.resize(cols, rows)
              renderer.width = cols
              renderer.height = rows
            end
            t0 = clock
            # Also purges clay's stale scroll/clip slots (see App#layout).
            ui.scroll(0, 0, dt: 0.016)
            commands = app.layout
            t1 = clock
            frame = renderer.to_ansi(commands)
            $stdout.write("\e[H", frame)
            $stdout.flush
            t2 = clock
            app.stats.record(layout_ms: (t1 - t0) * 1000, render_ms: (t2 - t1) * 1000,
                             commands: commands.size)
            break unless handle_input(app, read_input)
          end
        end
      ensure
        $stdout.write("\e[?1006l\e[?1000l")
      end
    end

    def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    def read_input
      $stdin.wait_readable
      buf = $stdin.read_nonblock(64, exception: false)
      buf.is_a?(String) ? buf : ""
    end

    # Returns false to quit.
    def handle_input(app, buf)
      until buf.empty?
        if (m = buf.match(/\A\e\[<(\d+);(\d+);(\d+)([Mm])/))
          buf = m.post_match
          mouse(app, m[1].to_i, m[2].to_i, m[3].to_i, m[4] == "M")
        elsif (seq = KEYS.keys.select { |k| buf.start_with?(k) }.max_by(&:length))
          buf = buf[seq.length..]
          app.key(KEYS[seq])
        else
          ch = buf[0]
          buf = buf[1..]
          case ch
          when "q", "\u0003" then return false
          when "\e"
            return false if buf.empty? # lone Esc quits
            buf = buf.sub(/\A\[[\d;<]*[~A-Za-z]/, "") # drop unknown sequences
          when "\u0008" then app.key(:toggle_hidden)
          else app.type_char(ch) if ch.match?(/[[:print:]]/)
          end
        end
      end
      true
    end

    # SGR coordinates are 1-based cells. Clay hit tests with inclusive edges,
    # so aim at the cell's center or a click lands on two adjacent rows.
    def mouse(app, button, col, row, press)
      x = col - 0.5
      y = row - 0.5
      app.ui.pointer(x, y, down: press && button.zero?)
      case button
      when 0 then app.pointer(x, y, pressed: press, released: !press)
      when 64 then app.wheel(1)
      when 65 then app.wheel(-1)
      end
      app.ui.pointer(x, y, down: false) unless press
    end
  end
end

# frozen_string_literal: true

require "io/console"
require "clayrb/terminal" # needs the clayrb-terminal gem
require_relative "../reactive"
require_relative "terminal/input"

module Clayrb
  module Reactive
    # Runs an App full-screen in a terminal: keyboard, mouse (click, drag,
    # hover, wheel) and resize, drawing only when the app is dirty and
    # otherwise sleeping until input, a timer, or App#post.
    #
    #     Clayrb::Reactive::Terminal.run(root: MyApp)
    #     Clayrb::Reactive::Terminal.run { |c| c.text "hello" }
    #
    # Ctrl+C quits, as does App#quit!. Layout units are character cells.
    module Terminal
      # Rows (cells) scrolled per wheel notch.
      WHEEL_STEP = 3
      # How long a trailing Esc waits for the rest of its sequence.
      ESC_TIMEOUT = 0.04

      MOUSE_MODES = { click: 1000, drag: 1002, motion: 1003 }.freeze

      module_function

      # Builds an App sized to the terminal and runs it until it quits.
      # Returns the App (disposed).
      # @param mouse [:motion, :drag, :click, false] what mouse reporting to
      #   ask for: :motion includes hover, :drag only moves with a button down
      # @param app_options passed to App.new (root:, props:, ...)
      def run(input: $stdin, output: $stdout, mouse: :motion, **app_options, &block)
        cols, rows = Clayrb::Terminal.size
        renderer = Clayrb::Terminal::Renderer.new(width: cols, height: rows)
        app = App.new(width: cols, height: rows, measure_text: renderer, **app_options, &block)
        Host.new(app, renderer, input: input, output: output, mouse: mouse).run
        app
      ensure
        app&.dispose
      end

      # The input/draw loop for an App and a Clayrb::Terminal::Renderer.
      class Host
        attr_reader :app, :renderer

        def initialize(app, renderer, input: $stdin, output: $stdout, mouse: :motion)
          if mouse && !MOUSE_MODES.key?(mouse)
            raise ArgumentError, "mouse: must be one of #{MOUSE_MODES.keys.inspect} or false"
          end

          @app = app
          @renderer = renderer
          @input = input
          @output = output
          @mouse = mouse
          @parser = Input.new
          @down = false
        end

        def run
          @wake_r, wake_w = IO.pipe
          wake = -> { wake_w.write_nonblock(".", exception: false) }
          @app.on_wake = wake
          previous_winch = ::Signal.trap("WINCH") { wake.call }
          Clayrb::Terminal.fullscreen(io: @output) do
            @output.write(mouse_on) if @mouse
            @input.raw { main_loop }
          ensure
            @output.write(mouse_off) if @mouse
          end
        ensure
          ::Signal.trap("WINCH", previous_winch || "DEFAULT")
          @app.on_wake = nil
          @wake_r&.close
          wake_w&.close
        end

        # Applies one input event (see Input) to the app.
        def apply(event)
          case event
          in [:key, :c, [:ctrl]] then @app.quit!
          in [:key, key, mods] then @app.key(key, mods: mods)
          in [:text, text] then @app.text(text)
          in [:mouse, button, col, row, press, _motion, _mods] then mouse(button, col, row, press)
          end
        end

        private

        def main_loop
          until @app.quit?
            sync_size
            draw if @app.dirty?
            ready, = IO.select([@input, @wake_r], nil, nil, @app.next_timeout)
            if ready
              @wake_r.read_nonblock(1024, exception: false) if ready.include?(@wake_r)
              read_input if ready.include?(@input)
            end
            @app.tick
          end
        end

        # The tty is in raw mode, which turns off output processing: a bare
        # "\n" moves down without returning to column 0, so rows end with
        # "\r\n".
        def draw
          commands = @app.frame
          @output.write("\e[H", @renderer.to_ansi(commands).gsub("\n", "\r\n"))
          @output.flush
        end

        def sync_size
          cols, rows = Clayrb::Terminal.size
          return if cols == @app.width && rows == @app.height

          @renderer.width = cols
          @renderer.height = rows
          @app.resize(cols, rows)
        end

        def read_input
          loop do
            buf = @input.read_nonblock(4096, exception: false)
            return if buf.nil? # EOF

            @parser.feed(buf).each { |e| apply(e) } if buf.is_a?(String)
            break unless @parser.pending?
            # A sequence split across reads: give the rest a moment to arrive.
            unless @input.wait_readable(ESC_TIMEOUT)
              @parser.flush.each { |e| apply(e) }
              break
            end
          end
        end

        # SGR cells are 1-based; clay hit tests with inclusive edges, so aim
        # at the cell's center.
        def mouse(button, col, row, press)
          x = col - 0.5
          y = row - 0.5
          case button
          when 0
            @down = press
            @app.pointer(x, y, down: press)
          when 64..67
            @app.pointer(x, y, down: @down)
            dx, dy = { 64 => [0, 1], 65 => [0, -1], 66 => [1, 0], 67 => [-1, 0] }.fetch(button)
            @app.wheel(dx * WHEEL_STEP, dy * WHEEL_STEP)
          else
            @app.pointer(x, y, down: @down)
          end
        end

        def mouse_on = "\e[?#{MOUSE_MODES.fetch(@mouse)}h\e[?1006h"
        def mouse_off = "\e[?1006l\e[?#{MOUSE_MODES.fetch(@mouse)}l"
      end
    end
  end
end

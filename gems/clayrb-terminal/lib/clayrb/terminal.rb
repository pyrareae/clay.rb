# frozen_string_literal: true

require "io/console"
require "clayrb/core"
require_relative "terminal/version"
require_relative "terminal/width"
require_relative "terminal/canvas"
require_relative "terminal/renderer"

module Clayrb
  # Terminal renderer for clay render commands (ANSI truecolor or plain text).
  module Terminal
    module_function

    # [columns, rows] from $COLUMNS/$LINES, the controlling terminal, or the fallback.
    def size(fallback: [80, 24])
      return [Integer(ENV["COLUMNS"]), Integer(ENV["LINES"])] if ENV["COLUMNS"] && ENV["LINES"]

      rows, cols = IO.console&.winsize
      cols && rows&.positive? ? [cols, rows] : fallback
    rescue StandardError
      fallback
    end

    # Alternate screen + hidden cursor for full-screen apps; restores on exit.
    def fullscreen(io: $stdout)
      io.write("\e[?1049h\e[?25l")
      yield
    ensure
      io.write("\e[0m\e[?25h\e[?1049l")
    end
  end
end

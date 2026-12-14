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
      # Terminals send Backspace as DEL or ^H (so Ctrl+H can't toggle hidden
      # files here: "." does, see #apply).
      "\x7f" => :backspace, "\b" => :backspace, "\e[1;3A" => :parent, "\e[15~" => :reload
    }.freeze

    def live(path)
      cols, rows = Clayrb::Terminal.size
      app, renderer = build(path, width: cols, height: rows)
      ui = app.ui
      parser = InputParser.new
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
            commands = app.layout
            t1 = clock
            frame = renderer.to_ansi(commands)
            $stdout.write("\e[H", frame)
            $stdout.flush
            t2 = clock
            app.stats.record(layout_ms: (t1 - t0) * 1000, render_ms: (t2 - t1) * 1000,
                             commands: commands.size)
            break unless apply(app, read_input(parser))
          end
        end
      ensure
        $stdout.write("\e[?1006l\e[?1000l")
      end
    end

    def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    # How long a trailing Esc waits for the rest of its sequence before it
    # counts as a lone Esc keypress.
    ESC_TIMEOUT = 0.04

    # Blocks until there's input. stdin at EOF (e.g. the terminal went away)
    # quits: it would stay readable forever with nothing to read.
    def read_input(parser, io = $stdin)
      io.wait_readable
      events = []
      loop do
        buf = io.read_nonblock(64, exception: false)
        return events.concat(parser.flush, [[:quit]]) if buf.nil?

        events.concat(parser.feed(buf)) if buf.is_a?(String)
        return events unless parser.pending?
        # A sequence split across reads: give the rest a moment to arrive.
        return events.concat(parser.flush) unless io.wait_readable(ESC_TIMEOUT)
      end
    end

    # Turns raw terminal bytes into events, holding back an incomplete
    # trailing escape sequence (or UTF-8 character) until the next feed, since
    # a read can end anywhere, e.g. in the middle of a mouse wheel report.
    #   [:mouse, button, col, row, press]  [:key, sym]  [:char, str]  [:quit]
    class InputParser
      INCOMPLETE = /\A\e(?:\[[\d;<]*)?\z/n # Esc, or a CSI cut short

      def initialize = @pending = "".b

      def pending? = !@pending.empty?

      def feed(bytes)
        buf = @pending + bytes.b
        @pending = "".b
        events = []
        until buf.empty?
          if (m = buf.match(/\A\e\[<(\d+);(\d+);(\d+)([Mm])/n))
            buf = m.post_match
            events << [:mouse, m[1].to_i, m[2].to_i, m[3].to_i, m[4] == "M"]
          elsif (seq = KEYS.keys.select { |k| buf.start_with?(k) }.max_by(&:length))
            buf = buf.byteslice(seq.bytesize..)
            events << [:key, KEYS[seq]]
          elsif buf.match?(INCOMPLETE)
            @pending = buf # wait for the rest of the sequence
            break
          elsif (m = buf.match(/\A\e\[[\d;<]*[~A-Za-z]/n))
            buf = m.post_match # drop unknown sequences
          elsif (n = utf8_length(buf.getbyte(0))) > buf.bytesize &&
                buf.byteslice(1..).bytes.all? { (_1 & 0xC0) == 0x80 }
            @pending = buf # split UTF-8 character
            break
          else
            ch = buf.byteslice(0, n).force_encoding(Encoding::UTF_8)
            buf = buf.byteslice(n..)
            case ch
            when "q", "\u0003" then events << [:quit]
            when "\e" then nil # Esc + something else, e.g. Alt+key: ignored
            else events << [:char, ch] if ch.valid_encoding? && ch.match?(/[[:print:]]/)
            end
          end
        end
        events
      end

      # The input went quiet: whatever is held back is complete as it is. A
      # lone Esc quits; a cut-off sequence is dropped.
      def flush
        pending = @pending
        @pending = "".b
        pending == "\e" ? [[:quit]] : []
      end

      private

      def utf8_length(byte)
        case byte
        when 0xC0..0xDF then 2
        when 0xE0..0xEF then 3
        when 0xF0..0xF7 then 4
        else 1
        end
      end
    end

    # Applies one buffer of input; returns false to quit. Without a parser the
    # buffer is taken as complete (a trailing lone Esc quits). With one,
    # incomplete sequences carry over to the next call.
    def handle_input(app, buf, parser = nil)
      events = parser ? parser.feed(buf) : (once = InputParser.new).feed(buf) + once.flush
      apply(app, events)
    end

    # Clay multiplies wheel deltas by 10; one notch scrolls App::WHEEL_ROWS
    # rows (1 cell each), like the file list.
    CLAY_WHEEL = App::WHEEL_ROWS / 10.0

    # Applies one frame's worth of input; returns false to quit.
    # "." toggles hidden files (as in nnn) unless it continues a name being
    # typed, so typeahead for "foo.txt" still works.
    def apply(app, events)
      state = { wheel: 0.0 }
      events.each do |type, *args|
        case type
        when :quit then return false
        when :mouse then mouse(app, state, *args)
        when :key then app.key(args[0])
        when :char
          args[0] == "." && !app.typing? ? app.key(:toggle_hidden) : app.type_char(args[0])
        end
      end
      true
    ensure
      scroll_clay(app.ui, state) if state
    end

    # SGR coordinates are 1-based cells. Clay hit tests with inclusive edges,
    # so aim at the cell's center or a click lands on two adjacent rows.
    def mouse(app, state, button, col, row, press)
      x = col - 0.5
      y = row - 0.5
      down = press && button.zero?
      app.ui.pointer(x, y, down: down)
      state[:pointer] = [x, y, down]
      case button
      when 0 then app.pointer(x, y, pressed: press, released: !press)
      when 64, 65
        notches = button == 64 ? 1 : -1
        app.wheel(notches) # our virtualized list, if the pointer is over it
        state[:wheel] += notches * CLAY_WHEEL
        state[:wheel_at] = [x, y]
      end
      return if press

      app.ui.pointer(x, y, down: false)
      state[:pointer] = [x, y, false]
    end

    # Clay scroll containers (the text preview) take the wheel too. Clay only
    # handles one scroll update per layout (a second one before the next
    # layout is lost), so the notches of a batch are summed and fed once,
    # with the pointer where the wheel turned; then the pointer is put back.
    def scroll_clay(ui, state)
      return if state[:wheel].zero?

      x, y = state[:wheel_at]
      moved = state[:pointer] != [x, y, false]
      ui.pointer(x, y, down: false) if moved
      ui.scroll(0, state[:wheel], dt: 0)
      ui.pointer(*state[:pointer][0, 2], down: state[:pointer][2]) if moved
    end
  end
end

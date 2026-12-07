# frozen_string_literal: true

module Clayrb
  module Terminal
    # A grid of character cells with optional fg/bg colors, plus a clip stack.
    # Coordinates are cells; colors are frozen [r, g, b] arrays or nil.
    #
    # Stored as three flat arrays (chars, fg, bg) indexed by y * width + x, so
    # a frame allocates a handful of objects rather than one per cell.
    class Canvas
      # Placeholder occupying the right half of a double-width character.
      WIDE_TAIL = ""
      SPACE = " "
      Cell = Struct.new(:char, :fg, :bg)

      attr_reader :width, :height

      def initialize(width, height)
        @width = width
        @height = height
        size = width * height
        @chars = Array.new(size, SPACE)
        @fg = Array.new(size)
        @bg = Array.new(size)
        @clips = [[0, 0, width, height]]
      end

      # A snapshot of one cell (for tests and custom renderers).
      def [](x, y)
        return nil unless x >= 0 && y >= 0 && x < @width && y < @height

        i = (y * @width) + x
        Cell.new(@chars[i], @fg[i], @bg[i])
      end

      def push_clip(x0, y0, x1, y1)
        cx0, cy0, cx1, cy1 = @clips.last
        @clips << [[x0, cx0].max, [y0, cy0].max, [x1, cx1].min, [y1, cy1].min]
      end

      def pop_clip
        @clips.pop if @clips.length > 1
      end

      def visible?(x, y)
        cx0, cy0, cx1, cy1 = @clips.last
        x >= cx0 && x < cx1 && y >= cy0 && y < cy1
      end

      def fill(x0, y0, x1, y1, bg)
        cx0, cy0, cx1, cy1 = @clips.last
        x0 = cx0 if x0 < cx0
        y0 = cy0 if y0 < cy0
        x1 = cx1 if x1 > cx1
        y1 = cy1 if y1 > cy1
        return if x1 <= x0

        len = x1 - x0
        y = y0
        while y < y1
          i = (y * @width) + x0
          @chars.fill(SPACE, i, len)
          @fg.fill(nil, i, len)
          @bg.fill(bg, i, len)
          y += 1
        end
      end

      def put(x, y, char, fg: nil, bg: :keep)
        return unless visible?(x, y)

        i = (y * @width) + x
        @chars[i] = char
        @fg[i] = fg if fg
        @bg[i] = bg unless bg == :keep
      end

      # Writes a string starting at (x, y); wide chars take two cells.
      def write(x, y, str, fg: nil)
        cx0, cy0, cx1, cy1 = @clips.last
        return if y < cy0 || y >= cy1

        row = y * @width
        if str.ascii_only?
          str.each_char do |ch|
            if x >= cx0 && x < cx1
              @chars[row + x] = ch
              @fg[row + x] = fg if fg
            end
            x += 1
            break if x >= cx1
          end
          return
        end

        str.each_grapheme_cluster do |g|
          w = Width.of(g)
          next if w.zero?

          put(x, y, g, fg: fg)
          put(x + 1, y, WIDE_TAIL, fg: fg) if w == 2
          x += w
        end
      end

      # Plain text, one line per row, trailing whitespace trimmed.
      def to_plain
        Array.new(@height) { |y| @chars[y * @width, @width].join.rstrip }.join("\n")
      end

      # ANSI truecolor output, one line per row. Escape codes are only emitted
      # when the colors change.
      def to_ansi
        out = +""
        @height.times do |y|
          out << "\n" if y.positive?
          fg = bg = nil
          i = y * @width
          stop = i + @width
          while i < stop
            cfg = @fg[i]
            cbg = @bg[i]
            unless cfg == fg && cbg == bg
              out << "\e[0m"
              out << "\e[38;2;" << cfg.join(";") << "m" if cfg
              out << "\e[48;2;" << cbg.join(";") << "m" if cbg
              fg = cfg
              bg = cbg
            end
            out << @chars[i]
            i += 1
          end
          out << "\e[0m"
        end
        out
      end
    end
  end
end

# frozen_string_literal: true

module Clayrb
  module Terminal
    # A grid of character cells with optional fg/bg colors, plus a clip stack.
    # Coordinates are cells; colors are [r, g, b] Integer arrays or nil.
    class Canvas
      Cell = Struct.new(:char, :fg, :bg)
      # Placeholder occupying the right half of a double-width character.
      WIDE_TAIL = ""

      attr_reader :width, :height

      def initialize(width, height)
        @width = width
        @height = height
        @rows = Array.new(height) { Array.new(width) { Cell.new(" ", nil, nil) } }
        @clips = [[0, 0, width, height]]
      end

      def [](x, y) = @rows[y]&.[](x)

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
        each_visible(x0, y0, x1, y1) do |cell|
          cell.char = " "
          cell.fg = nil
          cell.bg = bg
        end
      end

      def put(x, y, char, fg: nil, bg: :keep)
        return unless visible?(x, y)

        cell = @rows[y][x]
        cell.char = char
        cell.fg = fg if fg
        cell.bg = bg unless bg == :keep
      end

      # Writes a string starting at (x, y); wide chars take two cells.
      def write(x, y, str, fg: nil)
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
        @rows.map { |row| row.map(&:char).join.rstrip }.join("\n")
      end

      # ANSI truecolor output, one line per row.
      def to_ansi
        @rows.map do |row|
          out = +""
          fg = bg = nil
          row.each do |cell|
            if cell.fg != fg || cell.bg != bg
              out << "\e[0m"
              out << "\e[38;2;#{cell.fg.join(';')}m" if cell.fg
              out << "\e[48;2;#{cell.bg.join(';')}m" if cell.bg
              fg = cell.fg
              bg = cell.bg
            end
            out << cell.char
          end
          out << "\e[0m"
        end.join("\n")
      end

      private

      def each_visible(x0, y0, x1, y1)
        cx0, cy0, cx1, cy1 = @clips.last
        ([y0, cy0].max...[y1, cy1].min).each do |y|
          row = @rows[y]
          ([x0, cx0].max...[x1, cx1].min).each { |x| yield row[x] }
        end
      end
    end
  end
end

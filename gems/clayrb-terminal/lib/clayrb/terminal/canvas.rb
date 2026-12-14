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
        @narrow = {}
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
          row = y * @width
          split_wide(row, x0, x1)
          i = row + x0
          @chars.fill(SPACE, i, len)
          @fg.fill(nil, i, len)
          @bg.fill(bg, i, len)
          y += 1
        end
      end

      # Draws `char` at (x, y), optionally setting the cell's background.
      # Same rules as #write: control characters are replaced, a wide char
      # takes two cells (or becomes a space if only one of them is visible),
      # and a string of several characters takes several cells.
      def put(x, y, char, fg: nil, bg: :keep)
        narrow = @narrow.fetch(char) { @narrow[char] = narrow_char?(char) }
        return write_cells(x, y, char, fg, bg) unless narrow
        return unless visible?(x, y)

        row = y * @width
        split_wide(row, x, x + 1)
        i = row + x
        @chars[i] = char
        @fg[i] = fg if fg
        @bg[i] = bg unless bg == :keep
      end

      # Writes a string starting at (x, y); wide chars take two cells.
      # Control characters are drawn as Width::REPLACEMENT and tabs as
      # Width::TAB, matching Width.of.
      def write(x, y, str, fg: nil)
        write_cells(x, y, str, fg, :keep)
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

      private

      def write_cells(x, y, str, fg, bg)
        cx0, cy0, cx1, cy1 = @clips.last
        return if y < cy0 || y >= cy1

        str = Width.sanitize(str)
        row = y * @width
        return write_ascii(row, x, str, fg, bg, cx0, cx1) if str.ascii_only?

        str.each_grapheme_cluster do |g|
          break if x >= cx1

          w = Width.cluster_width(g)
          if w == 2
            if x >= cx0 && x + 1 < cx1
              split_wide(row, x, x + 2)
              set(row + x, g, fg, bg)
              set(row + x + 1, WIDE_TAIL, fg, bg)
            elsif x + 1 >= cx0 # half visible: draw a space in that half
              cell = x >= cx0 ? x : x + 1
              split_wide(row, cell, cell + 1)
              set(row + cell, SPACE, fg, bg)
            end
          elsif w == 1 && x >= cx0
            split_wide(row, x, x + 1)
            set(row + x, g, fg, bg)
          end
          x += w
        end
      end

      # Fast path: sanitized ASCII is one cell per byte.
      def write_ascii(row, x, str, fg, bg, cx0, cx1)
        s = x < cx0 ? cx0 : x
        e = x + str.length
        e = cx1 if e > cx1
        return if e <= s

        split_wide(row, s, e)
        i = s
        while i < e
          @chars[row + i] = str[i - x]
          i += 1
        end
        @fg.fill(fg, row + s, e - s) if fg
        @bg.fill(bg, row + s, e - s) unless bg == :keep
      end

      def set(i, char, fg, bg)
        @chars[i] = char
        @fg[i] = fg if fg
        @bg[i] = bg unless bg == :keep
      end

      # Before cells [x0, x1) of a row are overwritten: blank the other half of
      # any wide char straddling either edge, so no orphan half is left behind
      # (an orphan WIDE_TAIL prints nothing and shifts the rest of the row).
      def split_wide(row, x0, x1)
        @chars[row + x0 - 1] = SPACE if @chars[row + x0] == WIDE_TAIL # x0 > 0: tails never start a row
        @chars[row + x1] = SPACE if x1 < @width && @chars[row + x1] == WIDE_TAIL
      end

      # True if `char` is a single, safe, one-column cell (cached per canvas:
      # #put is called per cell with a handful of distinct border/fill chars).
      def narrow_char?(char)
        Width.sanitize(char).equal?(char) && char.length == 1 && Width.cluster_width(char) == 1
      end
    end
  end
end

# frozen_string_literal: true

module Clayrb
  module Terminal
    # Approximate terminal display width (wcwidth-style), without dependencies.
    # Good enough for layout: combining marks are 0, East Asian wide/fullwidth
    # and most emoji are 2, everything else 1.
    module Width
      WIDE_RANGES = [
        0x1100..0x115F, 0x2E80..0x303E, 0x3041..0x33FF, 0x3400..0x4DBF,
        0x4E00..0x9FFF, 0xA000..0xA4CF, 0xAC00..0xD7A3, 0xF900..0xFAFF,
        0xFE30..0xFE4F, 0xFF00..0xFF60, 0xFFE0..0xFFE6,
        0x1F300..0x1F64F, 0x1F900..0x1F9FF, 0x20000..0x3FFFD
      ].freeze
      ZERO_RANGES = [0x0300..0x036F, 0x200B..0x200F, 0xFE00..0xFE0F].freeze

      module_function

      def of(str)
        return str.length if str.ascii_only?

        str.each_grapheme_cluster.sum { |g| cluster_width(g) }
      end

      def cluster_width(g)
        cp = g.ord
        return 0 if cp < 32 || ZERO_RANGES.any? { |r| r.cover?(cp) }

        WIDE_RANGES.any? { |r| r.cover?(cp) } ? 2 : 1
      end
    end
  end
end

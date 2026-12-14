# frozen_string_literal: true

module Clayrb
  module Terminal
    # Approximate terminal display width (wcwidth-style), without dependencies.
    # Good enough for layout: combining marks are 0, East Asian wide/fullwidth
    # and most emoji are 2, everything else 1.
    #
    # Text is sanitized before measuring or drawing (see .sanitize): control
    # characters never reach the terminal, so the width here is always the
    # width of what the Canvas actually draws.
    module Width
      # Drawn in place of a control character (1 column, ASCII so it can't be
      # "ambiguous width" in a CJK terminal).
      REPLACEMENT = "?"
      # Tabs expand to a fixed run of spaces. Tab stops would make a word's
      # width depend on its column, which clay's measure callback can't know.
      TAB = "    "
      # C0 (the caller splits lines on "\n" first; a stray "\n" here is
      # replaced too), DEL and C1. Tab is in the class and expanded separately.
      CONTROL = /[\x00-\x1f\x7f\u0080-\u009f]/

      # Wide (2-column) code points. Mostly the East Asian Width "W"/"F" ranges.
      #
      # Emoji are the fuzzy part: terminals disagree, and wcwidth tables lag
      # Unicode. Trade-offs made here:
      # - U+2600..U+27BF (Misc Symbols, Dingbats) and other BMP symbol blocks
      #   only list the EAW "W" code points (the default-emoji-presentation
      #   ones like ⚡ ✅ ❌). Text symbols TUIs rely on (✓ ★ ☐ ❤) stay 1.
      # - The supplementary emoji blocks (U+1F300..U+1F64F, U+1F680..U+1F6FF,
      #   U+1F900..U+1F9FF, U+1FA70..U+1FAFF) are claimed whole, as many
      #   wcwidth implementations do: nearly everything there is emoji, the
      #   few text-presentation ones (e.g. U+1F321 thermometer) come out 1
      #   column too wide unless followed by VS16.
      # - Any cluster containing VS16 (U+FE0F) is 2 (emoji presentation).
      # - ZWJ sequences / skin tones are one grapheme cluster, sized by their
      #   first code point.
      WIDE_RANGES = [
        0x1100..0x115F, 0x231A..0x231B, 0x2329..0x232A, 0x23E9..0x23EC, 0x23F0..0x23F0,
        0x23F3..0x23F3, 0x25FD..0x25FE, 0x2614..0x2615, 0x2648..0x2653, 0x267F..0x267F,
        0x2693..0x2693, 0x26A1..0x26A1, 0x26AA..0x26AB, 0x26BD..0x26BE, 0x26C4..0x26C5,
        0x26CE..0x26CE, 0x26D4..0x26D4, 0x26EA..0x26EA, 0x26F2..0x26F3, 0x26F5..0x26F5,
        0x26FA..0x26FA, 0x26FD..0x26FD, 0x2705..0x2705, 0x270A..0x270B, 0x2728..0x2728,
        0x274C..0x274C, 0x274E..0x274E, 0x2753..0x2755, 0x2757..0x2757, 0x2795..0x2797,
        0x27B0..0x27B0, 0x27BF..0x27BF, 0x2B1B..0x2B1C, 0x2B50..0x2B50, 0x2B55..0x2B55,
        0x2E80..0x303E, 0x3041..0x33FF, 0x3400..0x4DBF, 0x4E00..0x9FFF, 0xA000..0xA4CF,
        0xAC00..0xD7A3, 0xF900..0xFAFF, 0xFE30..0xFE4F, 0xFF00..0xFF60, 0xFFE0..0xFFE6,
        0x1F004..0x1F004, 0x1F0CF..0x1F0CF, 0x1F18E..0x1F18E, 0x1F191..0x1F19A,
        0x1F200..0x1F202, 0x1F210..0x1F23B, 0x1F240..0x1F248, 0x1F250..0x1F251,
        0x1F300..0x1F64F, 0x1F680..0x1F6FF, 0x1F7E0..0x1F7EB, 0x1F900..0x1F9FF,
        0x1FA70..0x1FAFF, 0x20000..0x3FFFD
      ].freeze
      ZERO_RANGES = [0x0300..0x036F, 0x200B..0x200F, 0xFE00..0xFE0F].freeze
      VS16 = "\uFE0F"

      module_function

      # Returns `str` safe to send to a terminal: valid UTF-8, tabs expanded
      # to TAB, other control characters replaced with REPLACEMENT. Returns
      # `str` itself when there is nothing to change (the common case).
      def sanitize(str)
        unless str.ascii_only?
          str = str.encode(Encoding::UTF_8, invalid: :replace, undef: :replace, replace: "�") unless str.encoding == Encoding::UTF_8
          str = str.scrub("�") unless str.valid_encoding?
        end
        return str unless str.match?(CONTROL)

        str.gsub(CONTROL) { |c| c == "\t" ? TAB : REPLACEMENT }
      end

      def of(str)
        str = sanitize(str)
        return str.length if str.ascii_only?

        str.each_grapheme_cluster.sum { |g| cluster_width(g) }
      end

      # Width of one (sanitized) grapheme cluster.
      def cluster_width(g)
        cp = g.ord
        return 2 if g.length > 1 && g.include?(VS16) # emoji presentation, e.g. ❤️ 1️⃣
        return 1 if cp < 0x7f # ASCII; a control here would be drawn as REPLACEMENT
        return 0 if ZERO_RANGES.any? { |r| r.cover?(cp) }

        wide?(cp) ? 2 : 1
      end

      def wide?(cp)
        r = WIDE_RANGES.bsearch { |range| range.end >= cp }
        r ? r.cover?(cp) : false
      end
    end
  end
end

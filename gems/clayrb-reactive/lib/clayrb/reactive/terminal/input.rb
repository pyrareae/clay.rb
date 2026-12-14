# frozen_string_literal: true

module Clayrb
  module Reactive
    module Terminal
      # Turns raw terminal bytes into input events. A read can end anywhere
      # (mid escape sequence, mid UTF-8 character), so an incomplete tail is
      # held back until the next #feed, or until #flush when input went quiet.
      #
      # Events:
      #
      #     [:key, Symbol, mods]                 e.g. [:key, :up, []], [:key, :c, [:ctrl]]
      #     [:text, String]                      printable text
      #     [:mouse, button, x, y, press, motion, mods]
      #                                          button: 0 left 1 middle 2 right 3 none,
      #                                          64/65 wheel up/down, 66/67 left/right;
      #                                          x/y: 1-based cells (SGR)
      class Input
        KEYS = {
          "A" => :up, "B" => :down, "C" => :right, "D" => :left, "H" => :home, "F" => :end,
          "P" => :f1, "Q" => :f2, "R" => :f3, "S" => :f4, "Z" => :tab # Z: Shift+Tab
        }.freeze

        TILDE = {
          1 => :home, 2 => :insert, 3 => :delete, 4 => :end, 5 => :page_up, 6 => :page_down,
          7 => :home, 8 => :end, 15 => :f5, 17 => :f6, 18 => :f7, 19 => :f8, 20 => :f9,
          21 => :f10, 23 => :f11, 24 => :f12
        }.freeze

        # Backspace sends DEL (0x7f) or BS (0x08, i.e. Ctrl+H) depending on the
        # terminal, so both are Backspace and Ctrl+H can't be told apart.
        CONTROL = { "\r" => :enter, "\n" => :enter, "\t" => :tab, "\x7f" => :backspace, "\b" => :backspace,
                    "\e" => :escape }.freeze

        INCOMPLETE = /\A\e(?:[\[O][\x30-\x3f]*)?\z/n # Esc, or a CSI/SS3 cut short

        def initialize = @pending = "".b

        def pending? = !@pending.empty?

        def feed(bytes)
          buf = @pending + bytes.b
          @pending = "".b
          events = []
          until buf.empty?
            if (m = buf.match(/\A\e\[<(\d+);(\d+);(\d+)([Mm])/n))
              buf = m.post_match
              events << mouse(m[1].to_i, m[2].to_i, m[3].to_i, m[4] == "M")
            elsif (m = buf.match(/\A\e(?:\[(?:1;)?(\d*)|O)([ABCDFHPQRSZ])/n))
              buf = m.post_match
              mods = modifiers(m[1])
              mods |= [:shift] if m[2] == "Z"
              events << [:key, KEYS.fetch(m[2]), mods]
            elsif (m = buf.match(/\A\e\[(\d+)(?:;(\d+))?~/n))
              buf = m.post_match
              key = TILDE[m[1].to_i]
              events << [:key, key, modifiers(m[2])] if key
            elsif buf.match?(INCOMPLETE)
              @pending = buf
              break
            elsif (m = buf.match(/\A\e[\[O][\x30-\x3f]*[\x20-\x2f]*[\x40-\x7e]/n))
              buf = m.post_match # unknown sequence: dropped
            elsif buf.getbyte(0) == 0x1b
              # Esc + key: Alt+key
              inner = feed_one(buf.byteslice(1..))
              if inner.nil?
                @pending = buf
                break
              end
              event, rest = inner
              buf = rest
              events << add_alt(event)
            else
              one = feed_one(buf)
              if one.nil?
                @pending = buf
                break
              end
              event, buf = one
              events << event if event
            end
          end
          events
        end

        # Input went quiet: a held-back lone Esc is the Escape key; any other
        # cut-off sequence is dropped.
        def flush
          pending = @pending
          @pending = "".b
          pending == "\e" ? [[:key, :escape, []]] : []
        end

        private

        # One plain character (not an escape sequence): [event, rest], or nil
        # if it's an incomplete UTF-8 sequence.
        def feed_one(buf)
          return nil if buf.empty?

          n = utf8_length(buf.getbyte(0))
          if n > buf.bytesize
            return nil if buf.byteslice(1..).bytes.all? { (_1 & 0xC0) == 0x80 }

            n = 1
          end
          ch = buf.byteslice(0, n).force_encoding(Encoding::UTF_8)
          rest = buf.byteslice(n..)
          event = if (key = CONTROL[ch])
                    [:key, key, []]
                  elsif ch.bytesize == 1 && ch.ord < 32
                    [:key, (ch.ord + 96).chr.to_sym, [:ctrl]] # Ctrl+A = 1 ... Ctrl+Z = 26
                  elsif ch.valid_encoding? && ch.match?(/[[:print:]]/)
                    [:text, ch]
                  end
          [event, rest]
        end

        def add_alt(event)
          case event
          in [:key, key, mods] then [:key, key, mods | [:alt]]
          in [:text, ch] then [:key, ch.downcase.to_sym, ch == ch.downcase ? [:alt] : %i[alt shift]]
          else event
          end
        end

        # xterm modifier parameter: 1 + (shift 1 | alt 2 | ctrl 4)
        def modifiers(param)
          bits = param.to_s.empty? ? 0 : param.to_i - 1
          return [] if bits <= 0

          mods = []
          mods << :shift if bits.anybits?(1)
          mods << :alt if bits.anybits?(2)
          mods << :ctrl if bits.anybits?(4)
          mods
        end

        def mouse(code, x, y, press)
          mods = []
          mods << :shift if code.anybits?(4)
          mods << :alt if code.anybits?(8)
          mods << :ctrl if code.anybits?(16)
          motion = code.anybits?(32)
          button = code & ~(4 | 8 | 16 | 32)
          [:mouse, button, x, y, press, motion, mods]
        end

        def utf8_length(byte)
          case byte
          when 0xC0..0xDF then 2
          when 0xE0..0xEF then 3
          when 0xF0..0xF7 then 4
          else 1
          end
        end
      end
    end
  end
end

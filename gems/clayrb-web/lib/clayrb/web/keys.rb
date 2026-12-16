# frozen_string_literal: true

module Clayrb
  module Web
    # DOM keyboard events -> the key Symbols the other hosts use (:enter,
    # :up, :a, ...), so apps handle keys the same way in every renderer.
    module Keys
      NAMED = {
        "Enter" => :enter, "Tab" => :tab, "Backspace" => :backspace, "Delete" => :delete,
        "Insert" => :insert, "Escape" => :escape,
        "ArrowUp" => :up, "ArrowDown" => :down, "ArrowLeft" => :left, "ArrowRight" => :right,
        "Home" => :home, "End" => :end, "PageUp" => :page_up, "PageDown" => :page_down
      }.merge((1..12).to_h { |i| ["F#{i}", :"f#{i}"] }).freeze

      # Keys whose browser default (moving focus, scrolling the page, going
      # back) would fight the app.
      PREVENT_DEFAULT = %i[tab backspace up down left right home end page_up page_down].freeze

      module_function

      # Classifies a keydown event's `key` string and modifier flags.
      # Returns one of
      #   [:key, Symbol, mods]   a named key, or Ctrl/Alt + letter or digit
      #   [:text, String]        typed text
      #   nil                    nothing to deliver (bare modifiers, dead keys,
      #                          Meta shortcuts left to the browser)
      def classify(key, shift: false, ctrl: false, alt: false, meta: false)
        mods = mods(shift: shift, ctrl: ctrl, alt: alt)
        if (sym = NAMED[key])
          return [:key, sym, mods]
        end
        return nil if meta # Cmd+C and friends belong to the browser
        return nil unless key.length == 1 # "Shift", "Dead", "Unidentified", ...

        if ctrl || alt
          k = key.downcase
          return k.match?(/\A[a-z0-9]\z/) ? [:key, k.to_sym, mods] : nil
        end
        [:text, key]
      end

      # Should the keydown's default action be prevented? Never for text:
      # that would stop it reaching the input element it's read from.
      def prevent_default?(classified)
        return false unless classified

        classified[0] == :key && PREVENT_DEFAULT.include?(classified[1])
      end

      # Modifier symbols from a DOM event-like object's flags.
      def mods(shift:, ctrl:, alt:)
        [(:shift if shift), (:ctrl if ctrl), (:alt if alt)].compact
      end
    end
  end
end

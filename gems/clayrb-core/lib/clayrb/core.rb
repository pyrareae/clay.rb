# frozen_string_literal: true

require_relative "core/version"
require "clayrb/clayrb_core"

module Clayrb
  # Low-level binding to clay.h.
  #
  #     Clayrb::Core::Context  - owns clay's arena + callbacks; one is "current"
  #     Clayrb::Core::Raw      - 1:1 module functions over clay's C API, mostly
  #                              generated from clay.h (see tools/generate.rb)
  #     Clayrb::Core::RenderCommands - lazy, Enumerable view of a frame's output
  #
  # Structs are passed as Hashes with snake_case keys (Arrays/Numerics are
  # accepted for all-number structs like colors and padding). Enums are Symbols.
  module Core
    class Context
      # @param width [Numeric] layout width (in whatever unit your renderer uses)
      # @param height [Numeric]
      # @param measure_text [#call] (text, config) -> [width, height]
      # @param max_element_count [Integer] clay element capacity (default 8192)
      # @param max_measure_text_cache_word_count [Integer] (default 2x elements)
      def initialize(width:, height:, measure_text: nil, max_element_count: nil,
                     max_measure_text_cache_word_count: nil)
        _setup(width, height, max_element_count, max_measure_text_cache_word_count)
        self.measure_text = measure_text if measure_text
      end

      # Set the text measurement callable, or pass a block.
      def measure_text(callable = nil, &block)
        self.measure_text = callable || block
      end

      # Runs a full frame against this context: begin_layout, yield, end_layout.
      # Returns the frame's RenderCommands.
      def layout(width: nil, height: nil)
        make_current
        Raw.set_layout_dimensions([width, height]) if width && height
        Raw.begin_layout
        begin
          yield Raw
        rescue Exception # rubocop:disable Lint/RescueException
          # Keep clay consistent, then let the original error propagate.
          # Raw.end_layout acts on the *current* context, so get back to this
          # one first in case the block switched away.
          if in_layout?
            _force_current
            Raw.end_layout rescue nil # rubocop:disable Style/RescueModifier
          end
          raise
        end
        _force_current if in_layout?
        Raw.end_layout
      end
    end

    class LayoutError
      # [Array<Hash>] every error clay reported this frame (Hashes with :type and :message;
      # :floating_container_parent_not_found ones also carry the missing :parent_id)
      attr_reader :errors
      # [RenderCommands] the (possibly imperfect) frame that was still produced
      attr_reader :render_commands
    end

    class RenderCommands
      def inspect = "#<#{self.class} size=#{valid? ? size : 'stale'}>"
    end
  end
end

# frozen_string_literal: true

require "minitest/autorun"
require "clayrb/web"

module WebTestHelpers
  WHITE = { r: 255, g: 255, b: 255, a: 255 }.freeze
  NO_RADIUS = { top_left: 0, top_right: 0, bottom_left: 0, bottom_right: 0 }.freeze

  # Hand-built render commands in clayrb-core's format.
  def cmd(type, x, y, w, h, data = nil)
    { bounding_box: { x: x, y: y, width: w, height: h }, command_type: type,
      render_data: data, id: 0, z_index: 0, user_data: nil }
  end

  # Stands in for JsDrawer: measures 10px per character, records draws.
  class FakeDrawer
    attr_reader :draws, :measured, :images

    def initialize
      @draws = []
      @measured = []
      @images = []
    end

    def measure(text, font_id, size, spacing)
      @measured << [text, font_id, size, spacing]
      text.length * 10.0
    end

    # Decoded back to one array, strings in place of their indexes.
    def draw(numbers, strings, clear)
      nums, strs = Clayrb::Web::Encoder.unpack(numbers, strings)
      @draws << [nums, strs, clear]
    end
    def context = :ctx

    def register_image(source)
      @images << source
      @images.size - 1
    end
  end
end

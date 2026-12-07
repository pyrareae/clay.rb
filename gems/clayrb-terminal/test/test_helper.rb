# frozen_string_literal: true

require "minitest/autorun"
require "clayrb/terminal"

module TerminalTestHelpers
  WHITE = { r: 255, g: 255, b: 255, a: 255 }.freeze
  NO_RADIUS = { top_left: 0, top_right: 0, bottom_left: 0, bottom_right: 0 }.freeze

  # Hand-built render commands in clayrb-core's format, so renderer tests
  # don't depend on clay's layout engine.
  def cmd(type, x, y, w, h, data = nil)
    { bounding_box: { x: x, y: y, width: w, height: h }, command_type: type,
      render_data: data, id: 0, z_index: 0, user_data: nil }
  end

  def rect(x, y, w, h, color = WHITE) = cmd(:rectangle, x, y, w, h, rectangle: { background_color: color, corner_radius: NO_RADIUS })

  def text(x, y, str, color = WHITE)
    cmd(:text, x, y, str.length, 1, text: { string_contents: str, text_color: color, font_id: 0, font_size: 0,
                                             letter_spacing: 0, line_height: 0 })
  end

  def border(x, y, w, h, width: 1, radius: 0, color: WHITE)
    widths = { left: width, right: width, top: width, bottom: width, between_children: 0 }
    radii = NO_RADIUS.transform_values { radius }
    cmd(:border, x, y, w, h, border: { color: color, corner_radius: radii, width: widths })
  end
end

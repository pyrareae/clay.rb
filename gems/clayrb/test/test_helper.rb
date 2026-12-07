# frozen_string_literal: true

require "minitest/autorun"
require "clayrb"

module UITestHelpers
  # 1 unit per character, 1 unit per line. No renderer involved.
  MONO = ->(text, _config) { [text.length, 1] }

  def new_ui(width: 40, height: 10) = Clayrb::UI.new(width: width, height: height, measure_text: MONO)

  def rects(cmds) = cmds.map { |c| [c[:command_type], *c[:bounding_box].values_at(:x, :y, :width, :height).map(&:to_i)] }
end

# frozen_string_literal: true

require "minitest/autorun"
require "clayrb/core"

module CoreTestHelpers
  Raw = Clayrb::Core::Raw

  # Monospace measurer: 1 unit per character, 1 unit tall. Keeps layout
  # arithmetic obvious in assertions - no renderer needed.
  MONO = ->(text, _config) { [text.length, 1] }

  def new_context(width: 40, height: 10, measure_text: MONO, **opts)
    Clayrb::Core::Context.new(width: width, height: height, measure_text: measure_text, **opts)
  end

  def element(decl = {})
    Raw.open_element
    Raw.configure_open_element(decl)
    yield if block_given?
    Raw.close_element
  end

  def grow = { type: :grow }
  def fixed(n) = { type: :fixed, size: { min_max: [n, n] } }
  def box(cmd) = cmd[:bounding_box].values_at(:x, :y, :width, :height)
end

# frozen_string_literal: true

module Clayrb
  # Sizing helpers, mixed into the builder (and usable as Clayrb::Sizing.grow).
  # Each returns the Clayrb::Core hash for one Clay_SizingAxis.
  module Sizing
    extend self

    GROW = { type: :grow }.freeze
    FIT = { type: :fit }.freeze

    # Fill available space, optionally clamped.
    def grow(min: 0, max: 0)
      min.zero? && max.zero? ? GROW : { type: :grow, size: { min_max: [min, max] } }.freeze
    end

    # Shrink-wrap the content (clay's default), optionally clamped.
    def fit(min: 0, max: 0)
      min.zero? && max.zero? ? FIT : { type: :fit, size: { min_max: [min, max] } }.freeze
    end

    # Exactly n units.
    def fixed(n) = { type: :fixed, size: { min_max: [n, n] } }.freeze

    # Fraction (0..1) of the parent's size.
    def percent(fraction) = { type: :percent, size: { percent: fraction } }.freeze

    # Coerces a DSL sizing value:
    #   :grow / :fit, Numeric (fixed), "50%" (percent), or a helper result.
    def coerce(value)
      case value
      when nil then nil
      when :grow then GROW
      when :fit then FIT
      when Numeric then fixed(value)
      when /\A(\d+(?:\.\d+)?)%\z/ then percent(Regexp.last_match(1).to_f / 100)
      when Hash then value
      else raise ArgumentError, "can't use #{value.inspect} as a size (try :grow, :fit, 12, \"50%\", grow(min: 4))"
      end
    end
  end
end

# frozen_string_literal: true

module Clayrb
  # Sizing helpers, mixed into the builder (and usable as Clayrb::Sizing.grow).
  # Each returns the Clayrb::Core hash for one Clay_SizingAxis.
  #
  # Every value is fully specified (type and size), because overrides are
  # applied field by field on top of a base declaration: a bare
  # `{ type: :grow }` would keep the base's `min_max` (e.g. a fixed 10 would
  # clamp the grow to 10). A max of 0 means unbounded to clay.
  module Sizing
    extend self

    UNBOUNDED = [0, 0].freeze
    GROW = { type: :grow, size: { min_max: UNBOUNDED }.freeze }.freeze
    FIT = { type: :fit, size: { min_max: UNBOUNDED }.freeze }.freeze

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

    # Fraction (0..1) of the parent's size. `percent` shares storage with
    # `min_max.min` in clay's union; min_max is reset too (the converter writes
    # it first, then percent) so no stale max from a base survives.
    def percent(fraction) = { type: :percent, size: { min_max: UNBOUNDED, percent: fraction } }.freeze

    # Coerces a DSL sizing value: `:grow` / `:fit`, a Numeric (fixed),
    # `"50%"` (percent), or a helper result.
    def coerce(value)
      case value
      when nil then nil
      when :grow then GROW
      when :fit then FIT
      when Numeric then fixed(value)
      when /\A(\d+(?:\.\d+)?)%\z/ then percent(Regexp.last_match(1).to_f / 100)
      when Hash then normalize(value)
      else raise ArgumentError, "can't use #{value.inspect} as a size (try :grow, :fit, 12, \"50%\", grow(min: 4))"
      end
    end

    # Completes a raw Clay_SizingAxis hash (e.g. `{ type: :grow }`) so it
    # replaces the whole axis like the helpers do. Missing type is :fit
    # (clay's default); a partial min_max gets the C defaults (0 = unbounded).
    def normalize(axis)
      return axis unless axis.keys.all? { |k| k == :type || k == :size }

      type = axis[:type] || :fit
      size = axis[:size] || {}
      return axis unless size.is_a?(Hash)

      if type == :percent
        percent(size.fetch(:percent, 0))
      else
        { type: type, size: { min_max: min_max(size.fetch(:min_max, UNBOUNDED)) } }.freeze
      end
    end

    private

    def min_max(value)
      case value
      when Array then value.length < 2 ? [value[0] || 0, 0] : value
      when Hash then { min: value.fetch(:min, 0), max: value.fetch(:max, 0) }.merge(value)
      else value # Numeric, precompiled struct: already fully specified
      end
    end
  end
end

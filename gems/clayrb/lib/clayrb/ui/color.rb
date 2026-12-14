# frozen_string_literal: true

module Clayrb
  # Color coercion. Clay colors are floats 0-255 per channel.
  #
  #     Color[255, 0, 0]          # alpha defaults to 255
  #     Color["#f80"], Color["#ff8800cc"]
  #     Color[:white]
  #     Color[{ r: 1, g: 2, b: 3, a: 4 }]
  module Color
    NAMED = {
      transparent: [0, 0, 0, 0].freeze,
      black: [0, 0, 0, 255].freeze,
      white: [255, 255, 255, 255].freeze,
      gray: [128, 128, 128, 255].freeze,
      grey: [128, 128, 128, 255].freeze,
      red: [220, 50, 47, 255].freeze,
      green: [64, 160, 43, 255].freeze,
      blue: [38, 139, 210, 255].freeze,
      yellow: [223, 142, 29, 255].freeze,
      cyan: [42, 161, 152, 255].freeze,
      magenta: [211, 54, 130, 255].freeze
    }.freeze

    # Parsed hex strings, so per-frame `bg: "#313244"` doesn't re-parse.
    HEX_CACHE = {} # rubocop:disable Style/MutableConstant
    HEX_CACHE_LIMIT = 1024

    module_function

    def [](*args) = coerce(args.length == 1 ? args.first : args)

    # @return [Array(Numeric, Numeric, Numeric, Numeric)] frozen [r, g, b, a]
    def coerce(value)
      case value
      when nil then nil
      when Symbol then NAMED.fetch(value) { raise ArgumentError, "unknown color #{value.inspect} (known: #{NAMED.keys.join(', ')})" }
      when String
        HEX_CACHE[value] || begin
          HEX_CACHE.clear if HEX_CACHE.size >= HEX_CACHE_LIMIT
          HEX_CACHE[value.frozen? ? value : value.dup.freeze] = parse_hex(value)
        end
      when Array
        raise ArgumentError, "color arrays need 3 or 4 components, got #{value.inspect}" unless [3, 4].include?(value.length)

        value.length == 3 ? [*value, 255].freeze : (value.frozen? ? value : value.dup.freeze)
      when Hash then [value.fetch(:r), value.fetch(:g), value.fetch(:b), value.fetch(:a, 255)].freeze
      else raise ArgumentError, "can't use #{value.inspect} as a color"
      end
    end

    def parse_hex(str)
      hex = str.delete_prefix("#")
      hex = hex.chars.map { |c| c * 2 }.join if [3, 4].include?(hex.length)
      raise ArgumentError, "bad hex color #{str.inspect}" unless hex.match?(/\A\h{6}(\h{2})?\z/)

      rgba = hex.scan(/../).map { |pair| pair.to_i(16) }
      rgba << 255 if rgba.length == 3
      rgba.freeze
    end
  end
end

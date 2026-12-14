# frozen_string_literal: true

module Clayrb
  # A reusable, pre-normalized bundle of element (or text) options.
  #
  #     CARD = Clayrb::Style.new(padding: 2, bg: "#222", radius: 4, direction: :column)
  #     c.box(:card, CARD, width: :grow) { ... }
  #
  # The DSL keywords are translated to a core declaration once, at definition
  # time; per-frame use is a hash merge.
  class Style
    attr_reader :options

    def self.text(**options) = TextStyle.new(**options)

    def initialize(**options)
      @options = options.freeze
      @declaration = Declaration.element(options).freeze
      @core = Core::Structs::ElementDeclaration.new(@declaration)
      freeze
    end

    # Layer another style or overrides on top of this one.
    def merge(other = nil, **overrides)
      other_opts = other.is_a?(Style) ? other.options : (other || {})
      self.class.new(**options, **other_opts, **overrides)
    end
    alias + merge

    # @return [Hash] the core declaration
    # (Declarations are never mutated - merges always build new hashes.)
    def to_declaration = @declaration

    # @return [Core::Structs::ElementDeclaration] the declaration converted to
    #   a C struct once; passing it to clay each frame is a memcpy.
    def to_core = @core
  end

  # Style for text elements: color:, size:, font:, spacing:, line_height:, wrap:, align:
  class TextStyle < Style
    def initialize(**options)
      @options = options.freeze
      @declaration = Declaration.text(options).freeze
      @core = Core::Structs::TextElementConfig.new(@declaration)
      freeze
    end
  end
end

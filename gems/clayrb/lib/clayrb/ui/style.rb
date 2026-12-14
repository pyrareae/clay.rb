# frozen_string_literal: true

module Clayrb
  # A reusable, pre-normalized bundle of element (or text) options.
  #
  #     CARD = Clayrb::Style.new(padding: 2, bg: "#222", radius: 4, direction: :column)
  #     c.box(:card, CARD, width: :grow) { ... }
  #
  # The DSL keywords are translated to a core declaration once, at definition
  # time; per-frame use is a hash merge.
  #
  # Merging (`CARD + { ... }`, `CARD + OTHER`) layers the other options on top
  # the same way box() overrides and hover: do:
  # - border:, floating: and clip: merge field by field, so
  #   `CARD + { border: { color: :red } }` keeps CARD's border width (and
  #   `between:`). A border width given as an Integer replaces every side; a
  #   width Hash only the sides it names.
  # - everything else is replaced whole: sizing (width:/height:), so a fixed
  #   width overridden by :grow grows; padding:, which is always a complete
  #   spec (a Hash's omitted sides are 0); colors, align:, image:, etc.
  # - an alias the other sets wins over this style's spelling of it
  #   (bg:/background:; align: drops this style's align_x:/align_y:).
  #
  # As a box's base style a Style is complete: a border without width:/color:
  # is 1 wide and white. As hover: it is layered like box() overrides: a border
  # without width:/color: keeps the element's own (see #to_override).
  class Style
    attr_reader :options

    def self.text(**options) = TextStyle.new(**options)

    def initialize(**options)
      @options = options.freeze
      @declaration = Declaration.element(options).freeze
      @override = Declaration.override(options).freeze
      @core = Core::Structs::ElementDeclaration.new(@declaration)
      freeze
    end

    # Layer another style or overrides on top of this one (see the class doc).
    def merge(other = nil, **overrides)
      other_opts = other.is_a?(Style) ? other.options : (other || {})
      merged = self.class.merge_options(options, other_opts)
      self.class.new(**self.class.merge_options(merged, overrides))
    end
    alias + merge

    # @return [Hash] the core declaration
    # (Declarations are never mutated - merges always build new hashes.)
    def to_declaration = @declaration

    # @return [Hash] the core declaration for layering on top of another
    #   element (as box()'s hover:): fields left out of the options (e.g. a
    #   border's width) stay unset rather than taking their defaults.
    def to_override = @override

    # @return [Core::Structs::ElementDeclaration] the declaration converted to
    #   a C struct once; passing it to clay each frame is a memcpy.
    def to_core = @core

    MERGED_KEYS = %i[border floating clip].freeze

    # DSL-level merge of option Hashes `a` and `b`, `b` winning.
    def self.merge_options(a, b)
      return a if b.empty?

      a = a.except(:bg, :background) if b.key?(:bg) || b.key?(:background)
      a = a.except(:align_x, :align_y) if b.key?(:align)
      a.merge(b) do |key, x, y|
        next y unless MERGED_KEYS.include?(key) && x && y

        case key
        when :border then merge_border(x, y)
        when :floating then x.is_a?(Hash) && y.is_a?(Hash) ? x.merge(y) : y
        when :clip then Declaration.clip(x).merge(Declaration.clip(y))
        end
      end
    end

    def self.merge_border(x, y)
      return y unless x.is_a?(Hash) && y.is_a?(Hash)

      x.merge(y) do |key, xv, yv|
        next yv unless key == :width && yv.is_a?(Hash) && (xv.is_a?(Hash) || xv.is_a?(Integer))

        xv = Declaration::BORDER_SIDES.to_h { |side| [side, xv] } if xv.is_a?(Integer)
        xv.merge(yv)
      end
    end
    private_class_method :merge_border
  end

  # Style for text elements: color:, size:, font:, spacing:, line_height:, wrap:, align:
  # Merging replaces each option whole.
  class TextStyle < Style
    def initialize(**options)
      @options = options.freeze
      @declaration = Declaration.text(options).freeze
      @core = Core::Structs::TextElementConfig.new(@declaration)
      freeze
    end

    def self.merge_options(a, b) = a.merge(b)
  end
end

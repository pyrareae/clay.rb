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
  # - border:, floating:, clip: and text: merge field by field, so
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
  #
  # Options may use Theme tokens (`bg: :surface`, `padding: :md`); the style
  # is compiled once per theme it is used with (see Clayrb::Theme). Styles
  # without tokens compile once, for every theme.
  #
  # `text:` (a TextStyle, text options Hash or a theme style name) is the
  # default text style for the element's descendants, layered on top of the
  # one inherited from its ancestors (see Builder#box).
  class Style
    attr_reader :options

    # @return [TextStyle, Symbol, nil] the `text:` default for descendants
    attr_reader :text

    def self.text(**options) = TextStyle.new(**options)

    def initialize(**options)
      @options = options.freeze
      @text = text_default(options[:text])
      @element_options = options.key?(:text) ? options.except(:text).freeze : options
      Declaration.check_keys!(@element_options, Declaration::ELEMENT_KEYS, "element")
      init_cache
      freeze
    end

    # Layer another style or overrides on top of this one (see the class doc).
    def merge(other = nil, **overrides)
      other_opts = other.is_a?(Style) ? other.options : (other || {})
      merged = self.class.merge_options(options, other_opts)
      self.class.new(**self.class.merge_options(merged, overrides))
    end
    alias + merge

    # @param theme [Theme] resolves the style's tokens
    # @return [Hash] the core declaration
    # (Declarations are never mutated - merges always build new hashes.)
    def to_declaration(theme = Theme::DEFAULT) = compiled(theme)[0]

    # @return [Hash] the core declaration for layering on top of another
    #   element (as box()'s hover:): fields left out of the options (e.g. a
    #   border's width) stay unset rather than taking their defaults.
    def to_override(theme = Theme::DEFAULT) = compiled(theme)[1]

    # @return [Core::Structs::ElementDeclaration] the declaration converted to
    #   a C struct once per theme; passing it to clay each frame is a memcpy.
    def to_core(theme = Theme::DEFAULT) = compiled(theme)[2]

    # Does this style use theme tokens (i.e. compile differently per theme)?
    def themed? = @static.nil?

    THEME_CACHE_LIMIT = 16

    private

    # Compiles eagerly for Theme::DEFAULT, which also validates the options
    # now rather than at first use. Styles with tokens DEFAULT lacks compile
    # at first use with a theme.
    def init_cache
      @compiled = {}.compare_by_identity
      resolved = resolve(Theme::DEFAULT)
      if resolved.equal?(@element_options)
        @static = compile(resolved).freeze
      else
        @static = nil
        @compiled[Theme::DEFAULT] = compile(resolved).freeze
      end
    rescue Theme::UnknownToken
      @static = nil
    end

    def compiled(theme)
      @static || @compiled[theme] || begin
        @compiled.clear if @compiled.size >= THEME_CACHE_LIMIT
        @compiled[theme] = compile(resolve(theme)).freeze
      end
    end

    def resolve(theme) = theme.resolve_element(@element_options)

    def compile(opts)
      declaration = Declaration.element(opts).freeze
      [declaration, Declaration.override(opts).freeze, Core::Structs::ElementDeclaration.new(declaration)]
    end

    def text_default(value)
      case value
      when nil, TextStyle, Symbol then value
      when Hash then TextStyle.new(**value)
      else raise ArgumentError, "text: expected a Clayrb::TextStyle, Hash or theme style name, got #{value.inspect}"
      end
    end

    public

    MERGED_KEYS = %i[border floating clip text].freeze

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
        when :text then merge_text(x, y)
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

    # `text:` defaults merge option by option when both are Hashes or
    # TextStyles; a theme style name replaces.
    def self.merge_text(x, y)
      x = x.options if x.is_a?(TextStyle)
      y = y.options if y.is_a?(TextStyle)
      x.is_a?(Hash) && y.is_a?(Hash) ? x.merge(y) : y
    end
    private_class_method :merge_text
  end

  # Style for text elements: color:, size:, font:, spacing:, line_height:, wrap:, align:
  # Merging replaces each option whole.
  class TextStyle < Style
    def initialize(**options)
      @options = options.freeze
      @text = nil
      @element_options = @options
      Declaration.check_keys!(@options, Declaration::TEXT_KEYS, "text")
      init_cache
      freeze
    end

    # @return [Core::Structs::TextElementConfig]
    def to_core(theme = Theme::DEFAULT) = compiled(theme)[2]

    # @return [Hash] the core text config
    def to_declaration(theme = Theme::DEFAULT) = compiled(theme)[0]

    def to_override(_theme = nil) = raise(NoMethodError, "a TextStyle can't be layered on an element")

    def self.merge_options(a, b) = a.merge(b)

    private

    def resolve(theme) = theme.resolve_text(@element_options)

    def compile(opts)
      declaration = Declaration.text(opts).freeze
      [declaration, nil, Core::Structs::TextElementConfig.new(declaration)]
    end
  end
end

# frozen_string_literal: true

module Clayrb
  # Named design tokens - colors, sizes, fonts - and named styles, resolved
  # when a declaration is built. clay itself has no notion of a theme: every
  # element carries concrete values. A Theme lets Styles and DSL options say
  # *what* a value is (`bg: :surface`, `padding: :md`, `font: :mono`) and
  # decides *which* value that is.
  #
  #     DARK = Clayrb::Theme.new(
  #       colors: { surface: "#313244", text: "#cdd6f4", accent: :blue },
  #       sizes: { sm: 1, md: 2, body: 16 },
  #       fonts: { mono: 1 },
  #       styles: { card: Clayrb::Style.new(bg: :surface, padding: :md),
  #                 muted: Clayrb::Style.text(color: :overlay) }
  #     )
  #     LIGHT = DARK.merge(colors: { surface: "#eff1f5", text: "#4c4f69" })
  #
  #     ui = Clayrb::UI.new(width:, height:, measure_text:, theme: DARK)
  #     ui.layout { |c| c.box(:card, :card) { c.text "hi", :muted } }
  #     ui.theme = LIGHT # next frame uses the light palette
  #
  # Where tokens are accepted (a Symbol in these places is looked up):
  # - colors: bg:/background:, border: { color: }, text color:
  # - sizes: padding: (also inside its Array/Hash forms), gap:, radius: (also
  #   per corner), width:/height: (a fixed size; :grow and :fit keep their
  #   meaning), border: { width:, between: }, text size:/spacing:/line_height:
  # - fonts: text font:
  # Sizing helpers (`grow(min: ...)`) and floating offsets take numbers only;
  # use `c.theme.size(:name)` there.
  #
  # A token's value may name another token of the same kind
  # (`accent: :blue`), so semantic names can alias palette entries. Lookups
  # fall back to the parent theme; every theme ends in DEFAULT, whose colors
  # are Color::NAMED - so `bg: :red` works with or without a theme, and a
  # theme may redefine it.
  #
  # Themes are frozen. Styles compile once per theme they are used with, so
  # switching themes costs one compile per Style, not one per frame.
  class Theme
    # Raised for a token no theme in the chain defines.
    class UnknownToken < ArgumentError; end

    KINDS = %i[colors sizes fonts styles].freeze
    MAX_ALIAS_DEPTH = 16

    attr_reader :name, :parent

    # @param colors [Hash{Symbol => color, Symbol}] anything Color.coerce takes,
    #   or another color token
    # @param sizes [Hash{Symbol => Numeric, Symbol}]
    # @param fonts [Hash{Symbol => Integer, Symbol}] clay font ids
    # @param styles [Hash{Symbol => Style, Hash}] a Hash is an element Style's
    #   options; use Style.text(...) for text styles
    # @param parent [Theme, nil] where missing tokens are looked up (DEFAULT
    #   when nil)
    def initialize(colors: {}, sizes: {}, fonts: {}, styles: {}, parent: nil, name: nil)
      @parent = parent || (DEFAULT if defined?(DEFAULT))
      @name = name
      @colors = colors.transform_values { |v| v.is_a?(Symbol) ? v : Color.coerce(v) }.freeze
      @sizes = sizes.each { |k, v| check_value(:sizes, k, v, Numeric) }.dup.freeze
      @fonts = fonts.each { |k, v| check_value(:fonts, k, v, Integer) }.dup.freeze
      @styles = styles.transform_values { |v| v.is_a?(Style) ? v : Style.new(**v) }.freeze
      freeze
    end

    # The theme UIs use when none is given: Color::NAMED and nothing else.
    def self.default = DEFAULT

    # A child theme: these tokens on top of this theme's.
    def merge(colors: {}, sizes: {}, fonts: {}, styles: {}, name: self.name)
      Theme.new(colors: colors, sizes: sizes, fonts: fonts, styles: styles, parent: self, name: name)
    end

    # @return [Array(Numeric, Numeric, Numeric, Numeric)] frozen [r, g, b, a]
    def color(token) = lookup(:colors, token)

    # @return [Numeric]
    def size(token) = lookup(:sizes, token)

    # @return [Integer] a clay font id
    def font(token) = lookup(:fonts, token)

    # @return [Style, TextStyle]
    def style(token) = lookup(:styles, token)

    # Does this theme (or a parent) define `token` of `kind`?
    def key?(kind, token) = !find(kind, token).nil?

    # Every token of `kind` this theme can resolve (own and inherited).
    # @return [Array<Symbol>]
    def tokens(kind)
      raise ArgumentError, "kind must be one of #{KINDS.join(', ')}" unless KINDS.include?(kind)

      own = table(kind).keys
      @parent ? (@parent.tokens(kind) | own) : own
    end

    def inspect = "#<#{self.class.name}#{" #{@name}" if @name}>"

    # --- resolution: DSL options with tokens -> DSL options with values ------
    #
    # Each returns `opts` itself when it holds no tokens, so per-frame calls
    # with plain values allocate nothing.

    ELEMENT_TOKEN_KEYS = Set.new(%i[bg background width height gap radius padding border]).freeze
    AXIS_KEYWORDS = %i[grow fit].freeze

    # @param opts [Hash] element options (as box() / Style.new take)
    # @return [Hash]
    def resolve_element(opts)
      out = opts
      opts.each_pair do |key, value|
        next if value.is_a?(Numeric) || value.is_a?(String) || !ELEMENT_TOKEN_KEYS.include?(key)

        resolved = case key
                   when :bg, :background then value.is_a?(Symbol) ? color(value) : value
                   when :width, :height
                     value.is_a?(Symbol) && !AXIS_KEYWORDS.include?(value) ? size(value) : value
                   when :border then value.is_a?(Hash) ? resolve_border(value) : value
                   else resolve_sizes(value) # gap, radius, padding
                   end
        next if resolved.equal?(value)

        out = out.dup if out.equal?(opts)
        out[key] = resolved
      end
      out
    end

    # @param opts [Hash] text options (as text() / Style.text take)
    # @return [Hash]
    def resolve_text(opts)
      out = opts
      opts.each_pair do |key, value|
        next unless value.is_a?(Symbol)

        resolved = case key
                   when :color then color(value)
                   when :font then font(value)
                   when :size, :spacing, :line_height then size(value)
                   else next
                   end
        out = out.dup if out.equal?(opts)
        out[key] = resolved
      end
      out
    end

    protected

    def table(kind)
      case kind
      when :colors then @colors
      when :sizes then @sizes
      when :fonts then @fonts
      when :styles then @styles
      end
    end

    private

    def check_value(kind, key, value, type)
      return if value.is_a?(Symbol) || value.is_a?(type)

      raise ArgumentError, "theme #{kind} #{key.inspect}: expected a #{type} or a token, got #{value.inspect}"
    end

    def find(kind, token)
      theme = self
      while theme
        value = theme.table(kind)[token]
        return value unless value.nil?

        theme = theme.parent
      end
      nil
    end

    # Follows aliases (a value that is itself a token) from this theme, so a
    # child theme's override of the aliased token wins. Styles don't alias.
    def lookup(kind, token)
      value = find(kind, token) or raise unknown(kind, token)
      return value if kind == :styles

      depth = 0
      while value.is_a?(Symbol)
        raise ArgumentError, "#{singular(kind)} token #{token.inspect} aliases too deeply (a cycle?)" if (depth += 1) > MAX_ALIAS_DEPTH

        target = value
        value = find(kind, target) or raise unknown(kind, target, via: token)
      end
      value
    end

    def unknown(kind, token, via: nil)
      UnknownToken.new("unknown #{singular(kind)} token #{token.inspect}#{" (aliased by #{via.inspect})" if via} " \
                       "in #{inspect} (known: #{tokens(kind).join(', ')})")
    end

    def singular(kind) = kind.to_s.chomp("s")

    # A size, or an Array / Hash of them (padding, per-corner radius).
    def resolve_sizes(value)
      case value
      when Symbol then size(value)
      when Array then value.any?(Symbol) ? value.map { |v| v.is_a?(Symbol) ? size(v) : v } : value
      when Hash then value.each_value.any?(Symbol) ? value.transform_values { |v| v.is_a?(Symbol) ? size(v) : v } : value
      else value
      end
    end

    def resolve_border(border)
      out = border
      color = border[:color]
      out = out.merge(color: color(color)) if color.is_a?(Symbol)
      width = border[:width]
      resolved = resolve_sizes(width)
      out = out.merge(width: resolved) unless resolved.equal?(width)
      between = border[:between]
      out = out.merge(between: size(between)) if between.is_a?(Symbol)
      out
    end

    DEFAULT = new(colors: Color::NAMED, name: :default)
  end
end

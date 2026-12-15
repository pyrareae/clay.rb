# frozen_string_literal: true

module Clayrb
  # The object you build layouts with. Obtained from UI#layout.
  #
  # The block given to UI#layout picks the style for the whole frame:
  #
  #     ui.layout { |c| c.box { ... } }  - yielded: `self` never changes
  #     ui.layout { box { ... } }        - instance_exec'd on the builder: terser,
  #                                        but your own methods/ivars aren't reachable
  #
  # Nested blocks follow the frame's style, whatever their own arity.
  #
  # Theme tokens (see Clayrb::Theme) are resolved against #theme: the UI's
  # theme, or the one given to #with_theme for part of the tree.
  class Builder
    include Sizing

    Raw = Core::Raw
    ID_CACHE_LIMIT = 10_000 # see UI#element_id

    def initialize(ui)
      @ui = ui
      @instance_mode = false
      @theme = ui.theme
      @text_default = nil
      @text_cache = {}
      @text_merges = {}.compare_by_identity
      # Lets Declaration resolve named `floating: { parent: }` ids.
      @resolve_id = ->(id) { element_id(id).to_h[:id] }
    end

    # Used by UI#layout: runs the frame's root block in the chosen style.
    def __frame(block)
      @instance_mode = block.arity.zero?
      @theme = @ui.theme
      @text_default = nil
      run(block)
    end

    attr_reader :ui

    # @return [Theme] the theme tokens are resolved against right now
    attr_reader :theme

    # Builds the block's elements with another theme, e.g. a dark panel in a
    # light UI. Text defaults inherited from outside still apply (their
    # tokens resolve against `theme`).
    def with_theme(theme, &block)
      raise ArgumentError, "with_theme expects a Clayrb::Theme, got #{theme.class}" unless theme.is_a?(Theme)
      raise ArgumentError, "with_theme needs a block" unless block

      saved = @theme
      @theme = theme
      begin
        run(block)
      ensure
        @theme = saved
      end
      nil
    end

    # Declares an element.
    #
    #     box                                 # anonymous
    #     box(:sidebar, width: 20)            # id from a Symbol/String
    #     box([:row, i], ...)                 # indexed id (CLAY_IDI)
    #     box(:card, CARD_STYLE, bg: :red)    # style + overrides
    #     box(:card, :card)                   # the theme's :card style
    #
    # See Clayrb::Declaration::ELEMENT_KEYS for options. Pass `scroll: true`
    # (or :vertical/:horizontal) for a scroll container wired to clay's
    # internal scroll offset.
    #
    # `hover:` (options Hash or Style) is applied on top while the pointer is
    # over this element, layered like the keyword overrides (so a Style's
    # partial border keeps the element's width/color; see Style#to_override) -
    # e.g. `box(:btn, BUTTON, hover: { bg: :blue })`. It needs an id, and like all clay hit testing it reflects the pointer
    # position fed by UI#pointer against the previous frame's layout.
    # (`hovered?` inside the block can only affect children.)
    #
    # `text:` (a TextStyle, text options Hash or theme style name) sets the
    # default text style of every text element inside, layered option by
    # option on the default inherited from outer boxes (and on the base
    # style's own `text:`). A style passed to #text is layered on top of it.
    def box(id = nil, style = nil, scroll: nil, hover: nil, text: nil, **opts, &block)
      id, style = nil, id if style.nil? && id.is_a?(Style)
      raise ArgumentError, "hover: needs an element id (hover is tracked per id)" if hover && id.nil?

      style = element_style(style) if style.is_a?(Symbol)
      saved_text = @text_default
      Raw.open_element
      begin
        overrides = opts.empty? ? nil : Declaration.override(@theme.resolve_element(opts), @resolve_id)
        if hover && Raw.pointer_over(element_id(id))
          hover = element_style(hover) if hover.is_a?(Symbol)
          extra = case hover
                  when TextStyle then raise ArgumentError, "hover: expected a Clayrb::Style or Hash, got #{hover.class}"
                  when Style then hover.to_override(@theme)
                  else Declaration.override(@theme.resolve_element(hover), @resolve_id)
                  end
          overrides = overrides ? Declaration.deep_merge(overrides, extra) : extra
        end
        if scroll
          clip = Declaration.clip(scroll).merge(child_offset: Raw.get_scroll_offset)
          overrides = overrides ? Declaration.deep_merge(overrides, clip: clip) : { clip: clip }
        end
        if id
          overrides = overrides ? overrides.merge(id: element_id(id)) : { id: element_id(id) }
        end
        configure(style, overrides)
        if block
          inherited = style.is_a?(Style) ? style.text : nil
          @text_default = layer_text(layer_text(saved_text, inherited), text) if inherited || text
          run(block)
        end
      ensure
        @text_default = saved_text
        Raw.close_element
      end
      nil
    end
    alias el box

    # Declares a text element. `style` may be a TextStyle, a Hash of text
    # options or a theme style name; it is layered on the default text style
    # set by enclosing boxes' `text:`, and keyword options on top of both.
    def text(string, style = nil, **opts)
      style = text_style(style) if style.is_a?(Symbol)
      case style
      when nil, TextStyle then nil
      when Hash then opts = opts.empty? ? style : style.merge(opts)
      else raise ArgumentError, "expected a Clayrb::TextStyle, Hash or theme style name, got #{style.class}"
      end
      base = style.is_a?(TextStyle) ? layer_text(@text_default, style) : @text_default
      overrides = opts.empty? ? nil : Declaration.text(@theme.resolve_text(opts))
      Raw.open_text_element(string.to_s, base&.to_core(@theme), overrides)
      nil
    end

    # The default text style here (from enclosing boxes' `text:`), or nil.
    # @return [TextStyle, nil]
    def text_default = @text_default

    # Is the pointer over the element currently being declared?
    # (Call inside the element's block.)
    def hovered? = Raw.hovered

    # Run `block.call(element_id, pointer_data)` when this element is hovered
    # at the next UI#pointer update. (Call inside the element's block.)
    def on_hover(&block) = Raw.on_hover(block)

    # Renders a component: a Clayrb::Component subclass (plus props), an
    # instance, or anything responding to #render(builder).
    def render(component, **props, &children)
      component = component.new(**props) if component.is_a?(Class)
      component.render(self, &children)
      nil
    end

    # Resolves an id the way box() does. Returns the core element-id hash.
    def element_id(id) = @ui.element_id(id)

    private

    # Style (precompiled C struct) as the base, DSL overrides applied on top
    # field by field in C - no per-frame Ruby hash merging.
    #
    # Overrides are built with Declaration.override, so a border override without
    # width:/color: keeps the base's. If the base has no border to keep, the
    # override introduces one and gets the standalone defaults (width 1, white)
    # - otherwise it would be 0 wide, i.e. invisible.
    def configure(style, overrides)
      base, base_decl = case style
                        when nil then nil
                        when TextStyle then raise ArgumentError, "expected a Clayrb::Style or Hash, got #{style.class}"
                        when Style then [style.to_core(@theme), style.to_declaration(@theme)]
                        when Hash then [d = Declaration.element(@theme.resolve_element(style), @resolve_id), d]
                        else raise ArgumentError, "expected a Clayrb::Style or Hash, got #{style.class}"
                        end
      if overrides && (border = overrides[:border]) && !base_decl&.key?(:border)
        overrides = overrides.merge(border: Declaration.border_defaults(border))
      end
      if base && overrides
        Raw.configure_open_element_with(base, overrides)
      else
        Raw.configure_open_element(base || overrides || EMPTY)
      end
    end

    EMPTY = {}.freeze
    TEXT_CACHE_LIMIT = 256

    def element_style(name)
      style = @theme.style(name)
      return style unless style.is_a?(TextStyle)

      raise ArgumentError, "theme style #{name.inspect} is a text style; boxes need an element style"
    end

    def text_style(name)
      style = @theme.style(name)
      return style if style.is_a?(TextStyle)

      raise ArgumentError, "theme style #{name.inspect} is an element style; text needs a text style"
    end

    # `top` (TextStyle, Hash or theme style name) layered option by option on
    # `base` (TextStyle or nil). Both caches hold TextStyles, which compile
    # per theme, so a theme switch needs no flush.
    def layer_text(base, top)
      top = case top
            when nil, TextStyle then top
            when Symbol then text_style(top)
            when Hash then cached(@text_cache, top) { TextStyle.new(**top) }
            else raise ArgumentError, "text: expected a Clayrb::TextStyle, Hash or theme style name, got #{top.class}"
            end
      return base unless top
      return top unless base

      merges = cached(@text_merges, base) { {}.compare_by_identity }
      cached(merges, top) { base.merge(top) }
    end

    def cached(cache, key)
      cache[key] || begin
        cache.clear if cache.size >= TEXT_CACHE_LIMIT
        cache[key.frozen? ? key : key.dup.freeze] = yield
      end
    end

    def run(block)
      @instance_mode ? instance_exec(self, &block) : block.call(self)
    end
  end
end

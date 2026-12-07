# frozen_string_literal: true

module Clayrb
  # The object you build layouts with. Obtained from UI#layout.
  #
  # The block given to UI#layout picks the style for the whole frame:
  #   ui.layout { |c| c.box { ... } }  - yielded: `self` never changes
  #   ui.layout { box { ... } }        - instance_exec'd on the builder: terser,
  #                                      but your own methods/ivars aren't reachable
  # Nested blocks follow the frame's style, whatever their own arity.
  class Builder
    include Sizing

    Raw = Core::Raw
    ID_CACHE_LIMIT = 10_000

    def initialize(ui)
      @ui = ui
      @id_cache = {}
      @instance_mode = false
    end

    # Used by UI#layout: runs the frame's root block in the chosen style.
    def __frame(block)
      @instance_mode = block.arity.zero?
      run(block)
    end

    attr_reader :ui

    # Declares an element.
    #
    #   box                                 # anonymous
    #   box(:sidebar, width: 20)            # id from a Symbol/String
    #   box([:row, i], ...)                 # indexed id (CLAY_IDI)
    #   box(:card, CARD_STYLE, bg: :red)    # style + overrides
    #
    # See Clayrb::Declaration::ELEMENT_KEYS for options. Pass `scroll: true`
    # (or :vertical/:horizontal) for a scroll container wired to clay's
    # internal scroll offset.
    def box(id = nil, style = nil, scroll: nil, **opts, &block)
      id, style = nil, id if style.nil? && id.is_a?(Style)
      Raw.open_element
      begin
        decl = declaration_for(style, opts)
        if scroll
          clip = Declaration.clip(scroll)
          decl = Declaration.deep_merge(decl, clip: clip.merge(child_offset: Raw.get_scroll_offset))
        end
        decl = decl.merge(id: element_id(id)) if id
        Raw.configure_open_element(decl)
        run(block) if block
      ensure
        Raw.close_element
      end
      nil
    end
    alias el box

    # Declares a text element. `style` may be a TextStyle.
    def text(string, style = nil, **opts)
      config = if style
                 base = style.to_declaration
                 opts.empty? ? base : base.merge(Declaration.text(opts))
               else
                 Declaration.text(opts)
               end
      Raw.open_text_element(string.to_s, config)
      nil
    end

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
    def element_id(id) = @ui.element_id(id, @id_cache)

    private

    def declaration_for(style, opts)
      if style
        base = style.is_a?(Style) ? style.to_declaration : Declaration.element(style)
        opts.empty? ? base : Declaration.deep_merge(base, Declaration.element(opts))
      else
        Declaration.element(opts)
      end
    end

    def run(block)
      @instance_mode ? instance_exec(self, &block) : block.call(self)
    end
  end
end

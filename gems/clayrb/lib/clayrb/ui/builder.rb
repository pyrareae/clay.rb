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
  class Builder
    include Sizing

    Raw = Core::Raw
    ID_CACHE_LIMIT = 10_000 # see UI#element_id

    def initialize(ui)
      @ui = ui
      @instance_mode = false
      # Lets Declaration resolve named `floating: { parent: }` ids.
      @resolve_id = ->(id) { element_id(id).to_h[:id] }
    end

    # Used by UI#layout: runs the frame's root block in the chosen style.
    def __frame(block)
      @instance_mode = block.arity.zero?
      run(block)
    end

    attr_reader :ui

    # Declares an element.
    #
    #     box                                 # anonymous
    #     box(:sidebar, width: 20)            # id from a Symbol/String
    #     box([:row, i], ...)                 # indexed id (CLAY_IDI)
    #     box(:card, CARD_STYLE, bg: :red)    # style + overrides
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
    def box(id = nil, style = nil, scroll: nil, hover: nil, **opts, &block)
      id, style = nil, id if style.nil? && id.is_a?(Style)
      raise ArgumentError, "hover: needs an element id (hover is tracked per id)" if hover && id.nil?

      Raw.open_element
      begin
        overrides = opts.empty? ? nil : Declaration.override(opts, @resolve_id)
        if hover && Raw.pointer_over(element_id(id))
          extra = case hover
                  when TextStyle then raise ArgumentError, "hover: expected a Clayrb::Style or Hash, got #{hover.class}"
                  when Style then hover.to_override
                  else Declaration.override(hover, @resolve_id)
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
        run(block) if block
      ensure
        Raw.close_element
      end
      nil
    end
    alias el box

    # Declares a text element. `style` may be a TextStyle or a Hash of text
    # options; keyword options are applied on top.
    def text(string, style = nil, **opts)
      config = case style
               when nil then nil
               when TextStyle then style.to_core
               when Hash then Declaration.text(style)
               else raise ArgumentError, "expected a Clayrb::TextStyle or Hash, got #{style.class}"
               end
      Raw.open_text_element(string.to_s, config, opts.empty? ? nil : Declaration.text(opts))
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
                        when Style then [style.to_core, style.to_declaration]
                        when Hash then [d = Declaration.element(style, @resolve_id), d]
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

    def run(block)
      @instance_mode ? instance_exec(self, &block) : block.call(self)
    end
  end
end
